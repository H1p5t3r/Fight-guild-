"""Offline Project G foley mix. Requires Python 3, NumPy, SciPy and ffmpeg."""
import argparse
import hashlib
import json
import subprocess
import wave
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[1]
RATE = 48000
AUDIO = ROOT / "godot/assets/audio"
UI = ROOT / "godot/assets/ui/main-event"
SOURCES = ROOT / "art/audio/foley"
CREDIT = "Project G foley mix using credited CC0 recordings and original acoustic synthesis. See art/audio/foley/README.md."
GENERATOR = "scripts/project_sfx.py"

# Each acoustic layer has its own filtering and useful time window. Multiple
# takes of the same material are selected by the cue's reproducible seed.
# stem, maximum seconds, high pass, low pass, playback speed
MATERIAL = {
    "hide": ("default_dig_choppy", .20, 50, 1450, .78),
    "wood": ("default_dig_choppy", .24, 130, 6100, 1.04),
    "knock": ("default_dig_choppy", .12, 350, 7600, 1.48),
    "plate": ("default_dug_metal", .36, 140, 6600, .89),
    "iron": ("default_metal_footstep", .25, 100, 5600, .79),
    "brass": ("default_place_node_metal", .22, 710, 9200, 1.43),
    "gravel": ("default_gravel_dug", .30, 80, 6000, .77),
    "grit": ("default_gravel_dig", .21, 440, 8700, 1.34),
    "sand": ("default_sand_footstep", .28, 80, 4500, .92),
    "cloth": ("default_snow_footstep", .20, 300, 8400, 1.38),
    "rope": ("doors_fencegate_open", .28, 230, 4600, 1.05),
    "snap": ("default_dig_snappy", .11, 740, 9000, 1.37),
    "glass": ("doors_glass_door_open", .28, 830, 8500, 1.75),
    "vent": ("default_item_smoke", .50, 220, 8400, 1.06),
    "flame": ("tnt_gunpowder_burning", .54, 95, 6200, .94),
    "spark": ("tnt_ignite", .27, 1300, 9800, 1.44),
    "blast": ("tnt_explode", .67, 45, 2600, 1.20),
}

# Inharmonic partials, relative amplitude and decay model the struck object.
BODIES = {
    "punch": (74, (.99, 1.77, 3.45), (.74, .28, .14), .074),
    "drum": (52, (1., 1.55, 2.35, 4.26), (.72, .36, .20, .09), .16),
    "shaft": (237, (1., 2.71, 5.09), (.60, .33, .13), .067),
    "bell": (840, (1., 2.24, 3.89, 6.12), (.54, .25, .16, .09), .18),
    "edge": (1190, (1., 1.54, 2.88, 4.70), (.44, .30, .19, .08), .103),
    "vial": (1540, (1., 2.64, 4.48), (.51, .25, .09), .114),
    "shell": (191, (1., 1.52, 2.17, 3.79, 5.62), (.51, .31, .19, .13, .09), .185),
    "slab": (122, (1., 1.94, 3.37, 5.81), (.68, .28, .16, .10), .082),
    "wire": (410, (1., 2.07, 3.18, 5.58), (.56, .28, .19, .09), .16),
}
# seconds, starting and ending center frequencies of the noise band, envelope
AIR = {
    "swish": (.16, 470, 5800, .60), "whip": (.13, 810, 7600, .73),
    "sweep": (.29, 260, 4700, .61), "wake": (.26, 3800, 420, .16),
    "inlet": (.121, 320, 5200, .87), "wave": (.48, 4400, 180, .07),
    "wash": (.43, 820, 2900, .34), "paper": (.20, 4500, 2200, .31),
}
# Durations include the natural tail. A layer is (offset seconds, source,
# relative level [, speed]). Gains within each cue are set before mastering.
CONTACT = {
    "body": (.215, [(0,"hide",1.0),(.002,"punch",.76),(.009,"cloth",.24),(.033,"drum",.14)]),
    "cut": (.225, [(0,"snap",.85),(0,"hide",.62),(.006,"edge",.44),(.013,"whip",.40),(.026,"cloth",.26)]),
    "spear": (.27, [(0,"shaft",.82),(0,"snap",.77),(.004,"punch",.48),(.012,"wire",.34),(.023,"wood",.43)]),
    "staff": (.29, [(0,"wood",1.0),(.004,"shaft",.70),(.010,"brass",.40),(.026,"hide",.54),(.073,"brass",.12,.88)]),
    "hammer": (.39, [(0,"hide",.78),(0,"slab",.78),(.007,"gravel",1.0),(.017,"drum",.84),(.052,"grit",.47),(.11,"knock",.14)]),
    "shield": (.34, [(0,"plate",1.),(.002,"shell",.82),(.009,"hide",.57),(.035,"iron",.37),(.060,"brass",.17)]),
    "gas": (.34, [(0,"glass",.60),(.002,"punch",.47),(.014,"vent",.80),(.022,"wash",.68),(.077,"vial",.19)]),
    "fire": (.39, [(0,"snap",.70),(.002,"flame",.87),(.007,"punch",.59),(.017,"spark",.67),(.04,"blast",.38)]),
    "stone": (.33, [(0,"slab",.75),(0,"gravel",.96),(.008,"knock",.61),(.035,"grit",.61),(.090,"grit",.29,.79)]),
}
SWING = {
    "body": (.16, [(0,"cloth",.69),(.003,"swish",.90)]),
    "cut": (.19, [(0,"whip",.95),(.020,"cloth",.40),(.069,"edge",.25,1.35)]),
    "spear": (.22, [(0,"rope",.32),(.002,"swish",.80),(.068,"wire",.37)]),
    "staff": (.27, [(0,"sweep",.88),(.016,"wood",.24,.72),(.087,"brass",.38)]),
    "hammer": (.30, [(0,"cloth",.37,.80),(.002,"sweep",1.,.90),(.085,"grit",.34)]),
    "shield": (.25, [(0,"iron",.45,.86),(.008,"sweep",.88),(.062,"shell",.28,.65)]),
    "gas": (.32, [(0,"vial",.20),(.006,"vent",.90),(.035,"wash",.57)]),
    "fire": (.31, [(0,"spark",.57),(.012,"flame",.55),(.014,"swish",.62)]),
    "stone": (.24, [(0,"grit",.63),(.014,"sweep",.79),(.063,"gravel",.32)]),
}
SYSTEM = {
    "block": (.20, [(0,"knock",1.),(.002,"shell",.54,1.5),(.010,"cloth",.44)]),
    "faultless": (.37, [(0,"vial",.73,.77),(.003,"glass",.56),(.015,"wake",.67),(.058,"vial",.32,1.42)]),
    "guard_break": (.48, [(0,"plate",.83),(0,"punch",.64),(.028,"snap",.87),(.058,"glass",.70),(.128,"grit",.37),(.208,"brass",.18)]),
    "armor": (.30, [(0,"iron",1.),(.004,"shell",.88,.82),(.021,"brass",.35),(.046,"knock",.30)]),
    "counter": (.32, [(0,"snap",.74),(.003,"drum",.89),(.021,"wire",.62,.72),(.048,"plate",.36)]),
    "punish": (.18, [(0,"knock",.75,1.48),(.021,"shaft",.69,1.29)]),
    "heavy": (.36, [(0,"drum",.97,.91),(.003,"hide",.71,.76),(.035,"slab",.45,.67),(.065,"blast",.21)]),
    "land": (.23, [(0,"sand",.95),(.008,"hide",.56),(.024,"cloth",.45)]),
    "wall": (.35, [(0,"wood",.86,.91),(.004,"slab",.70),(.022,"knock",.42),(.064,"rope",.33)]),
    "wall_break": (.83, [(0,"wood",.91,.80),(0,"drum",.77),(.021,"snap",.75),(.047,"blast",.68),(.083,"gravel",.82),(.152,"knock",.55),(.232,"grit",.54),(.374,"grit",.30),(.481,"wood",.19,1.32)]),
    "clash": (.34, [(0,"plate",.88),(0,"edge",.72,.81),(.009,"iron",.45),(.023,"wire",.46,1.38)]),
    "burst_intake": (.13, [(0,"cloth",.42,1.3),(0,"inlet",1.),(.014,"rope",.31,1.7)]),
    "burst_blue": (.52, [(0,"drum",.87),(0,"snap",.69),(.008,"wave",1.),(.018,"shell",.58,.73),(.059,"vent",.43),(.12,"wake",.33)]),
    "burst_gold": (.57, [(0,"drum",.84),(0,"brass",.78),(.007,"wave",.94),(.022,"bell",.60,.76),(.065,"brass",.37),(.112,"bell",.27,1.36)]),
    "run_start": (.25, [(0,"sand",1.),(.013,"hide",.45),(.043,"grit",.54)]),
    "air_dash": (.28, [(0,"snap",.40,1.44),(.002,"inlet",.68,1.3),(.041,"whip",.77),(.089,"wake",.52)]),
}

# The corresponding super animation owns the launch time of each word.
# Only local events inside that beat are mixed here.
SUPERS = {
    "sky_foundry": {
        "clamp": (.27, [(0,"plate",1.),(.006,"shell",.81),(.045,"iron",.64),(.078,"brass",.33)]),
        "lift": (.48, [(0,"rope",.74),(.04,"sweep",.72,.75),(.14,"iron",.41),(.22,"wire",.61,.61)]),
        "fall": (.55, [(0,"wash",.5,.72),(.09,"sweep",.71,.80),(.185,"whip",.90,.66),(.30,"iron",.49)]),
        "slam": (.84, [(0,"plate",.98),(0,"drum",.94,.80),(.017,"blast",.88),(.050,"shell",.83,.81),(.11,"gravel",.70),(.20,"iron",.43),(.32,"grit",.29)]),
    },
    "iron_dominion": {
        "ram": (.34, [(0,"iron",.99),(.003,"punch",.65),(.041,"plate",.65)]),
        "press": (.37, [(0,"rope",.78,.77),(.026,"shell",.64,.73),(.095,"iron",.77)]),
        "crush": (.44, [(0,"plate",.81,.77),(.009,"drum",.82),(.031,"snap",1.),(.09,"gravel",.62)]),
        "finish": (.69, [(0,"shell",.86,.68),(0,"hide",.80),(.018,"iron",.94),(.053,"blast",.59),(.14,"plate",.39,.72),(.26,"brass",.23)]),
    },
    "freemason": {
        "ram": (.29, [(0,"slab",.90),(.002,"wood",.67),(.018,"gravel",.88)]),
        "rise": (.37, [(0,"grit",.73),(.017,"sweep",.91),(.061,"knock",.62),(.11,"slab",.48,1.34)]),
        "crush": (.42, [(0,"gravel",1.),(0,"drum",.75),(.021,"snap",.71),(.083,"grit",.59)]),
        "finish": (.76, [(0,"slab",.97,.72),(.003,"blast",.82),(.019,"gravel",.93),(.084,"wood",.48),(.157,"grit",.60),(.285,"grit",.31,.83)]),
    },
    "grand_design": {
        "plant": (.43, [(0,"wood",.75),(0,"slab",.91),(.014,"sand",.61),(.063,"gravel",.54)]),
        "wave": (.67, [(0,"gravel",.8),(.011,"drum",.73,.84),(.071,"grit",.88),(.124,"slab",.64),(.199,"gravel",.58,.85),(.28,"grit",.42)]),
    },
    "flashpoint": {
        "compress": (.34, [(0,"glass",.56),(.004,"inlet",.77,.65),(.13,"vent",.77,.85)]),
        "ignite": (.45, [(0,"snap",.83),(0,"spark",.92),(.023,"blast",.62),(.059,"flame",.77)]),
        "lift": (.41, [(0,"flame",.81),(.024,"sweep",.76),(.082,"spark",.56),(.158,"wash",.39)]),
        "backhand": (.65, [(0,"hide",.91),(.003,"punch",.75),(.016,"blast",.84),(.051,"spark",.78),(.115,"flame",.56)]),
    },
    "air_is_mine": {
        "release": (.48, [(0,"glass",.71),(.012,"vial",.46,.83),(.035,"vent",.91),(.11,"wash",.61)]),
        "bloom": (.85, [(0,"vent",.83,.76),(.04,"wash",.84,.70),(.24,"vial",.34,.73),(.36,"wake",.49,.79)]),
        "pulse": (.37, [(0,"punch",.64),(.007,"vent",.81),(.034,"vial",.47,1.27),(.078,"wash",.40)]),
    },
    "last_orders": {
        "headbutt": (.31, [(0,"hide",1.),(0,"punch",.91,.86),(.016,"wood",.57),(.036,"cloth",.32)]),
        "lift": (.38, [(0,"cloth",.78,.77),(.030,"rope",.71),(.078,"sweep",.79)]),
        "uppercut": (.36, [(0,"punch",.89),(0,"hide",.92),(.018,"knock",.55),(.04,"whip",.56)]),
        "finish": (.68, [(0,"drum",.97,.81),(.002,"hide",.99,.87),(.028,"wood",.65),(.083,"brass",.49),(.154,"sand",.43)]),
    },
    "whiskey_chaser": {
        "body": (.23, [(0,"hide",.95),(0,"punch",.80),(.014,"cloth",.53)]),
        "hook": (.26, [(0,"knock",.79),(.003,"punch",.88,.81),(.012,"swish",.69)]),
        "cross": (.30, [(0,"hide",.94,1.12),(.004,"snap",.67),(.018,"drum",.68),(.033,"cloth",.40)]),
        "finish": (.58, [(0,"wood",.91,.85),(.004,"punch",.90),(.014,"drum",.88),(.059,"brass",.43),(.093,"cloth",.41)]),
    },
    "no_safe_harbour": {
        "cast": (.37, [(0,"rope",.76),(.011,"whip",.88),(.075,"wire",.67),(.14,"brass",.36)]),
        "reel": (.43, [(0,"rope",.89,.87),(.034,"wire",.64,.83),(.115,"rope",.67,1.24),(.192,"shaft",.39)]),
        "drive": (.37, [(0,"wood",.74),(.001,"snap",.71),(.012,"shaft",.83),(.049,"sand",.53)]),
        "finish": (.65, [(0,"plate",.76),(0,"punch",.85),(.009,"wire",.78,.71),(.030,"rope",.83),(.112,"gravel",.51),(.19,"wake",.31)]),
    },
    "undertow": {
        "sweep": (.34, [(0,"sweep",.88),(.024,"rope",.72),(.089,"shaft",.51)]),
        "lift": (.36, [(0,"shaft",.75),(.011,"swish",.76),(.044,"wire",.66,1.17),(.091,"cloth",.40)]),
        "turn": (.37, [(0,"wood",.72),(.021,"whip",.84),(.073,"rope",.70),(.143,"brass",.38)]),
        "finish": (.61, [(0,"snap",.89),(.002,"shaft",.83,.78),(.020,"drum",.82),(.053,"wire",.66),(.109,"sand",.57)]),
    },
    "bloodletting": {
        "cross": (.28, [(0,"snap",.84),(.002,"edge",.68),(.025,"whip",.68),(.060,"snap",.47,1.26)]),
        "down": (.30, [(0,"hide",.81),(0,"knock",.67),(.016,"edge",.76,.87),(.063,"cloth",.46)]),
        "rise": (.34, [(0,"whip",.78),(.022,"snap",.71),(.043,"edge",.82,1.18)]),
        "finish": (.57, [(0,"hide",.80),(.003,"edge",.81,.83),(.027,"snap",.91),(.054,"punch",.73),(.112,"wire",.44)]),
    },
    "exsanguinate": {
        "open": (.36, [(0,"edge",.77),(.005,"snap",.72),(.085,"whip",.73)]),
        "cross": (.30, [(0,"whip",.70),(.014,"snap",.86),(.054,"edge",.79,1.13),(.081,"cloth",.42)]),
        "close": (.34, [(0,"hide",.77),(.004,"edge",.68,.79),(.028,"knock",.76),(.059,"whip",.57)]),
        "finish": (.62, [(0,"snap",.90),(0,"drum",.78),(.014,"edge",.89),(.062,"edge",.54,.78),(.11,"cloth",.52),(.18,"wire",.29,1.17)]),
    },
}

@lru_cache(maxsize=None)
def recorded(path):
    raw = subprocess.check_output(["ffmpeg", "-nostdin", "-v", "error", "-i", str(path),
                                   "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"])
    data = np.frombuffer(raw, dtype="<f4").astype(float)
    onset = np.flatnonzero(np.abs(data) > np.max(np.abs(data)) * .023)[0]
    return data[max(0, onset - 48):]


def filtered(data, low, high):
    filt = signal.butter(2, [low, high], btype="bandpass", fs=RATE, output="sos")
    return signal.sosfilt(filt, data)


def peak_unit(data):
    return data / max(.001, np.max(np.abs(data)))


def layer(name, speed, rng):
    speed *= rng.uniform(.967, 1.035)
    if name in MATERIAL:
        stem, length, low, high, natural = MATERIAL[name]
        files = sorted(SOURCES.glob(stem + "*.ogg"))
        data = recorded(files[rng.integers(len(files))])
        speed *= natural
        t = np.arange(min(int(length * RATE), int(len(data) / speed)))
        sample = filtered(np.interp(t * speed, np.arange(len(data)), data), low, high)
        sample = peak_unit(sample)
    elif name in BODIES:
        root, ratios, volumes, decay = BODIES[name]
        t = np.arange(round(RATE * decay * 4 / speed)) / RATE
        sample = np.zeros_like(t)
        for i, (ratio, volume) in enumerate(zip(ratios, volumes)):
            frequency = root * ratio * speed * rng.uniform(.985, 1.015)
            phase = 2 * np.pi * frequency * (t + .0024 * (1 - np.exp(-t * 180)))
            sample += volume * np.sin(phase) * np.exp(-t * speed * (1 + .44*i) / decay)
        sample *= 1 - np.exp(-t * 1050)
    else:
        duration, start, end, peak = AIR[name]
        size = round(RATE * duration / speed)
        u = np.linspace(0, 1, size)
        white = rng.normal(size=size)
        # A bank of overlapping fixed filters gives a genuinely moving noise band.
        sample = np.zeros(size)
        for pos in np.linspace(0, 1, 8):
            center = start * (end / start) ** pos
            weight = np.maximum(0, 1 - np.abs(pos-u)*7)
            sample += filtered(white, center * .52, min(18000, center * 1.82)) * weight
        rise = np.minimum(u / peak, 1) ** 1.35
        fall = np.minimum((1-u) / (1-peak), 1) ** 1.88
        sample = peak_unit(sample * rise * fall)
    fade = min(len(sample)//3, round(.009 * RATE))
    if fade:
        sample[-fade:] *= np.linspace(1, 0, fade)
    return sample


def put(track, sound, offset, gain):
    start = round(offset * RATE)
    count = min(len(track)-start, len(sound))
    if count > 0:
        track[start:start+count] += sound[:count] * gain


def render(recipe, identity, peak_db, room=.08):
    seconds, events = recipe
    seed = int.from_bytes(hashlib.sha256(identity.encode()).digest()[:8], "little")
    rng = np.random.default_rng(seed)
    dry = np.zeros(round(seconds*RATE))
    for offset, source, gain, *speed in events:
        put(dry, layer(source, speed[0] if speed else 1., rng), offset, gain)
    # Two short, non-periodic early reflections. Close hits stay in front.
    mixed = dry.copy()
    for delay, gain in [(.021,room),(.038,room*.64)]:
        put(mixed, dry, delay, gain)
    mixed = signal.sosfilt(signal.butter(2, 34, btype="highpass", fs=RATE, output="sos"), mixed)
    mixed = np.tanh(mixed * 1.13)
    mixed[:38] *= np.linspace(0,1,38)
    fade = min(round(.027 * RATE),len(mixed)//5)
    mixed[-fade:] *= np.linspace(1,0,fade)
    return peak_unit(mixed) * 10**(peak_db/20)


def write_wav(path, data):
    with wave.open(str(path), "wb") as stream:
        stream.setparams((1 if data.ndim==1 else data.shape[1], 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(np.rint(np.clip(data,-1,1)*32767).astype("<i2").tobytes())
    return {"file":path.name, "seconds":round(len(data)/RATE,5),
            "peakDb":round(20*np.log10(np.max(np.abs(data))),2),
            "rmsDb":round(10*np.log10(np.mean(data**2)),2),
            "sha256":hashlib.sha256(path.read_bytes()).hexdigest()}


def manifest(path, sounds):
    path.write_text(json.dumps({"format":3, "author":"Project G", "source":CREDIT,
                                "generator":GENERATOR, "rate":RATE, "sounds":sounds},indent=2)+"\n")


def combat(legacy=False):
    folder = AUDIO / ("combat" if legacy else "combat-v2")
    classic = {s["file"] for s in json.loads((AUDIO/"combat/manifest.json").read_text())["sounds"]}
    sounds = []
    for prefix, group in (("hit_",CONTACT),("swing_",SWING),("",SYSTEM)):
        for name, recipe in group.items():
            key = prefix+name
            count = 1 if legacy or name.startswith("burst_") else (3 if prefix=="hit_" else 2)
            for i in range(count):
                filename = key + ("_"+str(i+1) if i else "") + ".wav"
                if legacy and filename not in classic:
                    continue
                db = -2.1 if name in ("wall_break","burst_gold","burst_blue") else -3.5
                if prefix=="swing_" or name in ("land","run_start","air_dash","burst_intake"):
                    db = -5.7
                elif name=="punish":
                    db = -5.0
                data = render(recipe, filename, db-.34*i, .14 if name in ("wall","wall_break") else .06)
                sounds.append(write_wav(folder/filename, data))
    manifest(folder/"manifest.json", sounds)


def super_bank(name):
    folder = AUDIO/"supers-v2"
    sounds = []
    for beat,recipe in SUPERS[name].items():
        key = name+"_"+beat
        data = render(recipe, key, -1.9 if beat in ("slam","finish") else -3.4, .115)
        sounds.append(write_wav(folder/(key+".wav"), data))
    stem = name.replace("_","-") if name in ("sky_foundry","iron_dominion") else name
    manifest(folder/(stem+".json"), sounds)


def menus():
    move = (.103, [(0,"knock",.64,2.07),(.003,"paper",.39,2.5),(.012,"shaft",.33,2.2)])
    confirm = (.237, [(0,"wood",.67,1.22),(0,"shell",.49,1.66),(.015,"paper",.47),(.063,"brass",.38,1.6)])
    for key,recipe,db in [("move",move,-7.5),("confirm",confirm,-4.7)]:
        write_wav(UI/(key+".wav"),render(recipe,key,db,.04))
    # These positions follow BoutOpening's wrist flick, reverse cut, coin contact
    # and ticket push. Individual passes pan from the hand to the table.
    film = np.zeros((round(4.37*RATE),2))
    beats = [(0.14,"cloth",.15,.76,-.5),(.60,"cloth",.18,1.07,-.41),
             (.84,"snap",.51,1.63,-.40),(.848,"bell",.52,1.7,-.39),(.875,"whip",.42,.87,-.30),
             (1.02,"brass",.23,1.42,-.18),(1.20,"bell",.11,1.64,.03),(1.46,"swish",.18,.72,.18),
             (1.78,"whip",.24,.68,.33),(2.05,"paper",.20,.73,.37),(2.45,"wood",.83,1.26,.30),
             (2.451,"brass",.64,1.56,.30),(2.462,"bell",.55,1.24,.31),(2.553,"brass",.31,1.68,.33),
             (2.622,"brass",.20,1.76,.35),(2.675,"brass",.12,1.82,.36),
             (2.93,"paper",.42,.71,.22),(3.16,"cloth",.18,.72,.10),(3.57,"paper",.20,.72,0)]
    rng = np.random.default_rng(74912)
    for offset, source, gain, speed, pan in beats:
        sound = layer(source,speed,rng)
        for ch, factor in enumerate((np.sqrt((1-pan)/2),np.sqrt((1+pan)/2))):
            put(film[:,ch],sound,offset,gain*factor)
    write_wav(UI/"coin-toss/opening.wav",peak_unit(film)*.77)


def build(group="all"):
    if group in ("all","combat-v2"):
        combat()
    if group in ("all","combat"):
        combat(legacy=True)
    for name in SUPERS:
        if group in ("all","supers",name):
            super_bank(name)
    if group in ("all","menu"):
        menus()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("group",nargs="?",default="all",choices=["all","combat-v2","combat","supers","menu",*SUPERS])
    build(parser.parse_args().group)
