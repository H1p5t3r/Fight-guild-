"""Offline Project G foley mix. Requires Python 3, NumPy, SciPy and ffmpeg."""
import argparse
import hashlib
import json
import subprocess
import wave
from dataclasses import dataclass
from fractions import Fraction
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[1]
RATE = 48000
AUDIO = ROOT / "godot/assets/audio"
UI = ROOT / "godot/assets/ui/main-event"
SOURCES = ROOT / "art/audio/foley"
CREDIT = "Edited library foley. Credits and licenses in licenses/Audio-Foley.txt."
GENERATOR = "scripts/project_sfx.py"


@dataclass(frozen=True)
class Material:
    files: str | tuple[str, ...]
    length: float
    highpass: int = 45
    lowpass: int = 16500
    speed: float = 1.0
    lead_ms: int = 4  # Preserve this much of the rise before the first strong transient.


IMPACT = "library/kenney-impact/"
RPG = "library/kenney-rpg/"
ITEM = "library/artisticdude/"
PUNCH = "library/independent/"
CARDS = "library/kenney-casino/"
MATERIAL = {
    "punch": Material(tuple(PUNCH + f"hit{i:02}.mp3.flac" for i in (9, 15, 23)), .27, 65, 13800),
    "hide": Material(IMPACT + "impactSoft_medium_*.ogg", .16, 45, 3200),
    "drum": Material(IMPACT + "impactPunch_heavy_*.ogg", .28, 33, 2200, .93),
    "snap": Material(tuple(PUNCH + f"hit{i:02}.mp3.flac" for i in (12, 19, 21)), .115, 360, 15500),
    "wood": Material(IMPACT + "impactPlank_medium_*.ogg", .20, 55, 9800),
    "shaft": Material(IMPACT + "impactWood_medium_*.ogg", .18, 110, 14500),
    "knock": Material(IMPACT + "impactWood_light_*.ogg", .115, 160, 13500),
    "plate": Material(IMPACT + "impactPlate_heavy_*.ogg", .36, 65, 16200),
    "shell": Material(IMPACT + "impactPlate_medium_*.ogg", .29, 95, 12500),
    "iron": Material(IMPACT + "impactMetal_heavy_*.ogg", .23, 140, 15400),
    "brass": Material((RPG + "metalLatch.ogg", RPG + "metalClick.ogg"), .14, 510, 13500),
    "bell": Material(IMPACT + "impactBell_heavy_*.ogg", .74, 250, 12000),
    "wire": Material(ITEM + "metal-ringing.wav", .36, 550, 13500),
    "edge": Material((RPG + "knifeSlice*.ogg", ITEM + "sword-unsheathe3.wav"), .155, 920, 15800),
    "draw": Material(RPG + "drawKnife*.ogg", .31, 380, 15800, lead_ms=22),
    "sheath": Material(RPG + "drawKnife1.ogg", .17, 550, 9800, 1.23, lead_ms=10),
    "slab": Material(IMPACT + "impactMining_*.ogg", .38, 33, 6700),
    "stone": Material(IMPACT + "impactWood_heavy_*.ogg", .16, 42, 6900, .91),
    "gravel": Material("default_gravel_dug*.ogg", .29, 95, 12000),
    "grit": Material("default_gravel_dig*.ogg", .22, 390, 14200),
    "sand": Material("default_sand_footstep*.ogg", .24, 65, 7900),
    "sole": Material(IMPACT + "footstep_grass_*.ogg", .165, 90, 10500),
    "cloth": Material(RPG + "cloth[123].ogg", .24, 190, 11500, lead_ms=22),
    "rope": Material(RPG + "clothBelt*.ogg", .29, 270, 10500, lead_ms=16),
    "strain": Material(RPG + "creak*.ogg", .40, 140, 5200, lead_ms=25),
    "chain": Material(ITEM + "chainmail*.wav", .23, 580, 12500),
    "vial": Material(ITEM + "bottle.wav", .30, 180, 12500),
    "glass": Material(IMPACT + "impactGlass_light_*.ogg", .19, 720, 15800),
    "vent": Material("default_item_smoke.ogg", .63, 250, 15000, lead_ms=22),
    "flame": Material("tnt_gunpowder_burning.ogg", .56, 90, 14300, lead_ms=12),
    "spark": Material("tnt_ignite.ogg", .18, 800, 15700),
    "blast": Material("tnt_explode.ogg", .62, 38, 6000),
    "swish": Material(ITEM + "swing*.wav", .18, 180, 15600, lead_ms=32),
    "whip": Material(ITEM + "swing*.wav", .15, 390, 16200, 1.20, lead_ms=24),
    "sweep": Material(ITEM + "cloth-heavy.wav", .32, 70, 11900, .80, lead_ms=45),
    "wake": Material(ITEM + "swing*.wav", .34, 145, 13800, .61, lead_ms=46),
    "inlet": Material(RPG + "cloth[123].ogg", .15, 340, 13100, 1.18, lead_ms=36),
    "wave": Material("default_item_smoke.ogg", .50, 110, 11500, .73, lead_ms=10),
    "wash": Material(ITEM + "bubble*.wav", .35, 125, 10800, lead_ms=16),
    "water": Material("library/agfx/default_water_footstep.*.ogg", .47, 180, 14800, lead_ms=10),
    "paper": Material(CARDS + "card-slide-*.ogg", .16, 280, 13400, lead_ms=12),
    "coin": Material((ITEM + "coin.wav", ITEM + "coin3.wav"), .22, 1050, 18400),
    "chip": Material(CARDS + "chip-lay-1.ogg", .09, 620, 13300),
}

# Seconds, followed by (offset in seconds, material, relative gain, optional playback speed).
CONTACT = {
    "body": (.205, [(0,"punch",1.0), (.001,"hide",.56), (.018,"cloth",.11)]),
    "cut": (.205, [(0,"edge",.92), (.001,"snap",.76), (.003,"hide",.45)]),
    "spear": (.245, [(0,"iron",.90), (.001,"punch",.63), (.015,"chain",.39)]),
    "staff": (.235, [(0,"shaft",.90), (.002,"wood",.97), (.018,"brass",.28)]),
    "hammer": (.395, [(0,"slab",1.0), (.001,"stone",.64), (.005,"iron",.44), (.029,"gravel",.46)]),
    "shield": (.31, [(0,"plate",1.0), (.002,"iron",.68), (.016,"chain",.27)]),
    "gas": (.34, [(0,"glass",.67), (.003,"hide",.44), (.008,"vent",.88), (.046,"wash",.27)]),
    "fire": (.39, [(0,"snap",.73), (.002,"blast",.70), (.014,"flame",.90), (.035,"spark",.28)]),
    "stone": (.295, [(0,"stone",.92), (.003,"gravel",1.0), (.030,"grit",.37)]),
    "water": (.39, [(0,"water",1.0), (.001,"hide",.55), (.017,"wash",.20)]),
}
SWING = {
    "body": (.15, [(0,"swish",.81), (.007,"cloth",.37)]),
    "cut": (.17, [(0,"whip",.89), (.014,"draw",.37,1.34)]),
    "spear": (.215, [(0,"swish",.85), (.009,"rope",.43), (.033,"chain",.22)]),
    "staff": (.23, [(0,"swish",1.0,.76), (.006,"sweep",.49), (.058,"brass",.15)]),
    "hammer": (.275, [(0,"sweep",.95), (.013,"wake",.69), (.039,"grit",.17)]),
    "shield": (.205, [(0,"sweep",.58), (.012,"chain",.74)]),
    "gas": (.31, [(0,"vent",.99), (.025,"glass",.16)]),
    "fire": (.30, [(0,"spark",.70), (.007,"flame",.77), (.025,"swish",.33)]),
    "stone": (.23, [(0,"sweep",.84), (.016,"grit",.65)]),
    "water": (.275, [(0,"swish",.57,.77), (.004,"water",.85,1.14)]),
}
SYSTEM = {
    "block": (.155, [(0,"knock",1.0), (.001,"wood",.60), (.005,"chip",.29)]),
    "faultless": (.39, [(0,"glass",.90), (.001,"knock",.44), (.009,"wire",.67,1.19)]),
    "guard_break": (.48, [(0,"plate",.86), (.002,"snap",.74), (.034,"glass",.86), (.096,"gravel",.63), (.182,"grit",.35)]),
    "armor": (.295, [(0,"iron",.90), (.002,"shell",.70), (.021,"chain",.38)]),
    "counter": (.31, [(0,"snap",1.0), (.002,"drum",.86), (.018,"iron",.49,.77)]),
    "punish": (.16, [(0,"knock",.87,1.25), (.031,"shaft",.77,1.36)]),
    "heavy": (.34, [(0,"drum",1.0,.86), (.003,"stone",.50), (.042,"gravel",.18)]),
    "land": (.22, [(0,"sole",.91), (.002,"hide",.64), (.019,"sand",.42)]),
    "wall": (.35, [(0,"wood",.99,.84), (.003,"stone",.70), (.028,"strain",.54)]),
    "wall_break": (.84, [(0,"wood",1.0,.83), (.002,"blast",.75), (.019,"snap",.72), (.051,"gravel",.82), (.112,"shaft",.57), (.208,"grit",.46), (.345,"wood",.27,1.25), (.527,"grit",.22,1.21)]),
    "clash": (.30, [(0,"iron",.92), (.002,"plate",.70), (.012,"wire",.46,1.14)]),
    "burst_intake": (.13, [(0,"inlet",.82), (.005,"rope",.51), (.023,"swish",.52,.86)]),
    "burst_blue": (.52, [(0,"drum",.98), (.001,"snap",.79), (.009,"wave",.89), (.025,"sweep",.56,.86)]),
    "burst_gold": (.59, [(0,"drum",.92), (.001,"snap",.63), (.006,"bell",.85,1.23), (.014,"wave",.53), (.061,"chain",.25)]),
    "run_start": (.235, [(0,"sole",1.0), (.007,"hide",.48), (.032,"sand",.56), (.061,"cloth",.19)]),
    "air_dash": (.24, [(0,"swish",.78,.74), (.004,"sweep",.83), (.029,"whip",.43)]),
}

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
def takes(material):
    patterns = (material.files,) if isinstance(material.files, str) else material.files
    files = []
    for pattern in patterns:
        matches = sorted(SOURCES.glob(pattern))
        if not matches:
            raise FileNotFoundError(f"Missing foley source: {pattern}")
        files.extend(matches)
    return files


@lru_cache(maxsize=None)
def recorded(path):
    raw = subprocess.check_output(["ffmpeg", "-nostdin", "-v", "error", "-i", str(path),
                                   "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"])
    return np.frombuffer(raw, dtype="<f4").astype(float)


def peak_unit(data):
    return data / max(.001, np.max(np.abs(data)))


@lru_cache(maxsize=None)
def edit_take(material, path):
    data = recorded(path)
    eq = signal.butter(2, (material.highpass, material.lowpass), btype="bandpass", fs=RATE, output="sos")
    data = signal.sosfilt(eq, data)
    # The early rustle of a glove or a stream of water can precede the useful
    # transient by half a second. Cut relative to the first substantial attack.
    window = 72
    energy = np.convolve(data * data, np.ones(window) / window, mode="same")
    contact = np.flatnonzero(energy >= energy.max() * .12)[0]
    quiet = np.flatnonzero(energy >= energy.max() * .0005)[0]
    start = max(quiet - 36, contact - round(RATE * material.lead_ms / 1000), 0)
    sample = data[start:start + round(material.length * RATE)].copy()
    fade_in = min(30, len(sample))
    sample[:fade_in] *= np.linspace(0, 1, fade_in)
    fade_out = min(round(.015 * RATE), len(sample) // 4)
    if fade_out:
        sample[-fade_out:] *= np.linspace(1, 0, fade_out)
    return peak_unit(sample)


def layer(name, speed, rng, take=None):
    material = MATERIAL[name]
    files = takes(material)
    index = int(rng.integers(len(files))) if take is None else take % len(files)
    sample = edit_take(material, files[index])
    speed *= material.speed * rng.uniform(.987, 1.013)
    ratio = Fraction(1 / speed).limit_denominator(128)
    return signal.resample_poly(sample, ratio.numerator, ratio.denominator)


def put(track, sound, offset, gain):
    start = round(offset * RATE)
    count = min(len(track) - start, len(sound))
    if count > 0:
        track[start:start + count] += sound[:count] * gain


def render(recipe, identity, peak_db, room=.04, take=None, front_db=None):
    seconds, events = recipe
    seed = int.from_bytes(hashlib.sha256(identity.encode()).digest()[:8], "little")
    rng = np.random.default_rng(seed)
    dry = np.zeros(round(seconds * RATE))
    for index, (offset, source, gain, *speed) in enumerate(events):
        # Give each numbered variant its own original take, including the lead
        # layer. This also works when all three hits land at identical spacing.
        pick = None if take is None else take + index
        put(dry, layer(source, speed[0] if speed else 1., rng, pick), offset, gain)
    mixed = dry.copy()
    for delay, gain in ((.024, room), (.041, room * .46)):
        put(mixed, dry, delay, gain)
    mixed = signal.sosfilt(signal.butter(2, 32, btype="highpass", fs=RATE, output="sos"), mixed)
    # Keep the initial crack. The window just feathers the edit at the tail.
    fade = min(round(.018 * RATE), len(mixed) // 5)
    mixed[-fade:] *= np.linspace(1, 0, fade)
    mixed = peak_unit(mixed)
    if front_db is not None:
        # Narrow metal spikes use very little of the headroom. Lift the first
        # 80 ms toward the contact mix level with a soft knee on peaks only.
        front_rms = np.sqrt(np.mean(mixed[:round(.080 * RATE)] ** 2))
        drive = np.clip(10 ** ((front_db - peak_db) / 20) / max(front_rms, .001), 1, 2.25)
        if drive > 1:
            hot = np.abs(mixed) * drive
            knee = .74
            limited = np.minimum(hot, knee) + (1-knee) * np.tanh(np.maximum(hot-knee, 0) / (1-knee))
            mixed = peak_unit(np.copysign(limited, mixed))
    return mixed * 10 ** (peak_db / 20)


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
    contact_levels = {"body":-12.8, "cut":-14.0, "spear":-13.2, "staff":-13.5, "hammer":-11.3,
                      "shield":-12.8, "gas":-13.5, "fire":-12.7, "stone":-12.2, "water":-14.5}
    event_levels = {"block":-15.0, "faultless":-14.3, "wall_break":-10.8, "guard_break":-12.0,
                    "counter":-11.9, "heavy":-10.4, "burst_blue":-10.5, "burst_gold":-10.8}
    workshop_families = {"body", "cut", "spear", "hammer", "stone", "gas", "fire", "water"}
    workshop_events = {"armor", "block", "clash", "counter", "faultless", "guard_break", "land", "wall", "wall_break"}
    sounds = []
    for prefix, group in (("hit_",CONTACT),("swing_",SWING),("",SYSTEM)):
        for name, recipe in group.items():
            key = prefix+name
            count = 1 if legacy or name.startswith("burst_") else (3 if prefix=="hit_" else 2)
            for i in range(count):
                filename = key + ("_"+str(i+1) if i else "") + ".wav"
                if legacy and name not in (workshop_families if prefix else workshop_events):
                    continue
                db = -2.1 if name in ("wall_break","burst_gold","burst_blue") else -3.5
                if prefix=="swing_" or name in ("land","run_start","air_dash","burst_intake"):
                    db = -5.7
                elif name=="punish":
                    db = -5.0
                front = contact_levels.get(name) if prefix == "hit_" else event_levels.get(name)
                data = render(recipe, filename, db-.25*i, .085 if name in ("wall","wall_break") else .035,
                              take=i, front_db=front)
                sounds.append(write_wav(folder/filename, data))
    manifest(folder/"manifest.json", sounds)


def super_bank(name):
    folder = AUDIO/"supers-v2"
    sounds = []
    for beat,recipe in SUPERS[name].items():
        key = name+"_"+beat
        finisher = beat in ("slam", "finish")
        data = render(recipe, key, -1.9 if finisher else -3.4, .075, front_db=-11.6 if finisher else None)
        sounds.append(write_wav(folder/(key+".wav"), data))
    stem = name.replace("_","-") if name in ("sky_foundry","iron_dominion") else name
    manifest(folder/(stem+".json"), sounds)


def menus():
    move = (.095, [(0,"chip",.75), (.005,"paper",.58)])
    confirm = (.235, [(0,"shaft",.81), (.003,"chip",.56), (.039,"paper",.59), (.067,"coin",.22)])
    for key, recipe, db in [("move", move, -7.5), ("confirm", confirm, -4.7)]:
        write_wav(UI / (key + ".wav"), render(recipe, key, db, .025))
    # Coin leaves the wrist at .84 s, meets the table at 2.45 s, then the ticket slides.
    film = np.zeros((round(4.37 * RATE), 2))
    beats = [(.14,"cloth",.11,.91,-.52), (.60,"cloth",.15,1.08,-.42),
             (.84,"coin",.54,1.09,-.40), (.849,"swish",.21,1.07,-.35), (1.18,"cloth",.07,.83,-.10),
             (1.77,"swish",.12,.91,.27), (2.45,"wood",.61,1.10,.30), (2.451,"coin",.82,1.01,.31),
             (2.55,"coin",.29,1.18,.33), (2.62,"chip",.14,1.21,.35), (2.69,"chip",.08,1.3,.36),
             (2.93,"paper",.56,.70,.22), (3.15,"cloth",.12,1.05,.12), (3.57,"paper",.18,.91,0)]
    rng = np.random.default_rng(74912)
    for offset, source, gain, speed, pan in beats:
        sound = layer(source, speed, rng)
        for ch, factor in enumerate((np.sqrt((1-pan)/2), np.sqrt((1+pan)/2))):
            put(film[:,ch], sound, offset, gain * factor)
    write_wav(UI / "coin-toss/opening.wav", peak_unit(film) * .77)


def victories():
    recipes = {
        "rim": (.48, [(0,"iron",.75), (.004,"bell",.70,1.26), (.008,"shell",.31), (.035,"bell",.14,.89)]),
        "vial": (.32, [(0,"glass",.65), (.006,"vial",.74), (.058,"wash",.22)]),
        "tap": (.20, [(0,"knock",.82), (.004,"sole",.61)]),
        "slide": (.29, [(0,"sand",.85), (.016,"cloth",.62), (.067,"grit",.21)]),
    }
    for key, recipe in recipes.items():
        write_wav(AUDIO / "victories" / (key + ".wav"), render(recipe, "victory-" + key, -5.0, take=0))


def intro_audio(fighter, option):
    rng = np.random.default_rng(1273 + sum(ord(c) for c in fighter["name"] + option["name"]))
    track = np.zeros((round(3.5 * RATE), 2))
    for i, (time, source, gain, speed) in enumerate(option["foley"]):
        sample = layer(source, speed, rng)
        pan = .12 * np.sin(i * 1.3)
        for ch, weight in enumerate((np.sqrt((1-pan)/2), np.sqrt((1+pan)/2))):
            put(track[:,ch], sample, time, gain * weight)
            put(track[:,ch], sample, time+.032, gain * weight * .056)
    return np.tanh(track * .96) * .89


def entrance_sketches():
    out = ROOT / "godot/assets/entrances"
    roster = json.loads((ROOT / "art/character-intros/options.json").read_text())
    approved = {"Anvil":"C", "Hammer":"A", "Smoke":"B", "Tapper":"A", "Shark":"B", "Fillet":"C"}
    for fighter in roster:
        selected = next(option for option in fighter["options"] if option["letter"] == approved[fighter["name"]])
        write_wav(out / (fighter["name"].lower() + ".wav"), intro_audio(fighter, selected))


def entrances():
    from guild_captain_entrances import captain_foley
    from pitch_ball_and_shield import ball_and_shield_foley
    from storyboard_entrances import storyboard_foley

    out = ROOT / "godot/assets/entrances/pitch"
    for name in ("fillet", "smoke"):
        storyboard_foley(name, out)
    for name in ("hammer", "tapper"):
        captain_foley(name, out)
    for name in ("anvil", "shark"):
        ball_and_shield_foley(name, out)
    entrance_sketches()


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
    if group in ("all", "victories"):
        victories()
    if group in ("all", "entrances"):
        entrances()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("group",nargs="?",default="all",choices=["all","combat-v2","combat","supers","menu","entrances","victories",*SUPERS])
    build(parser.parse_args().group)
