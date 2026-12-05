"""Bake the grounded DLC sprites, their foot/rack registration and contact geometry."""
import importlib
import json

import numpy as np
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw

from hearth_polearm import EDGES, fit, strike_box, sweep_bands
import hearth_slash_passes
import hearth_personal_art

roster = importlib.import_module("bake-character-entrances")
ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/characters/hearth-and-alloy/ground"
OUTPUT = ROOT / "godot/assets/fighters/hearth"

# Trimmed source pixels. Root stays between the boots. The brass eyelet on
# the upper left of the pack registers the separately stocked implements.
# Keep a fixed anatomical scale throughout each master, including the low K.
CLIPS = {
    "neutral": (2.86, [163, 161, 168, 170, 170, 164],
                [(52, 135), (50, 135), (56, 142), (58, 145), (59, 146), (53, 143)]),
    "walk": (2.84, [151, 143, 126, 129, 143, 137],
             [(76, 127), (81, 126), (65, 122), (68, 125), (78, 126), (68, 127)]),
    "retreat": (2.84, [165, 152, 134, 131, 142, 134],
                [(101, 115), (91, 113), (76, 108), (79, 113), (94, 111), (83, 110)]),
    "slash": (3.17, [428, 156, 145, 165],
              [(348, 45), (68, 18), (63, 15), (70, 18)]),
    "heavy": (3.0, [424, 148, 144, 145],
              [(320, 142), (75, 18), (48, 21), (73, 19)]),
    "kick": (3.32, [244, 253, 242, 242, 252, 254],
             [(111, 17), (121, 18), (133, 16), (150, 8), (143, 11), (153, 9)]),
}

# Collision landmarks in each kick drawing. Exactly three body regions,
# legs, torso/arms and head. The capped butt alone owns strike geometry.
HURT = [
    [(84,246,381,417), (133,91,321,251), (227,40,300,117)],
    [(91,221,396,391), (136,85,419,228), (248,42,322,121)],
    [(83,231,373,405), (121,86,359,236), (234,43,306,121)],
    [(87,205,378,357), (123,89,320,216), (244,58,317,136)],
    [(97,198,387,350), (143,98,425,249), (266,85,338,163)],
    [(99,214,387,362), (141,94,339,224), (254,61,326,141)],
]
BLADE_HURT = {
    "slash": [[(290,218,590,345),(285,87,520,221),(433,37,496,110)],
              [(20,201,322,363),(79,55,342,210),(160,42,224,109)],
              [(11,205,331,364),(75,56,286,218),(169,43,232,119)],
              [(23,201,325,367),(76,53,277,210),(176,41,234,112)]],
    "heavy": [[(292,292,585,436),(309,89,531,283),(411,146,482,215)],
              [(23,202,313,347),(86,58,330,202),(172,37,234,110)],
              [(19,213,313,363),(66,81,292,229),(157,68,223,139)],
              [(18,205,310,353),(74,59,242,213),(176,47,242,121)]]}


def contact_smear(cel, clip, contact, poses, feet, scale):
    """Sweep the materials from the registered load to the solid contact cel."""
    pommel = clip == "kick"
    load = contact - 1
    if pommel:
        wrists = ([(252,191),(282,180),(306,167)], [(321,160),(365,173),(414,181)]) if contact == 1 else (
                  [(239,176),(269,183),(306,201)], [(331,200),(375,221),(417,240)])
    else:
        before = [(226,182),(204,115),(305,160)] if clip == "heavy" else [(311,163),(320,127),(172,73)]
        after = [(105,134),(146,165),(320,177)] if clip == "heavy" else [(153,155),(229,195),(334,191)]
        wrists = np.asarray(before)*1.62, after

    def path(i, hand):
        _, _, butt, tip = poses[i]
        axis = (tip-butt)/np.linalg.norm(tip-butt)
        if pommel:
            return np.array([*hand, butt + axis*8*scale, butt])
        return np.array([*hand, tip-axis*44*scale, tip-axis*24*scale, tip])

    end = path(contact, wrists[1])
    previous = path(load, wrists[0]) + feet[contact] - feet[load]
    trail = end + (.72 if pommel else .17) * (previous-end)
    if not pommel:
        trail[:,1] -= np.arange(1, len(end)+1)*scale*1.4
    colors = [(181,88,33,150),(179,135,92,146),(100,65,44,160),(166,153,139,176)]
    if not pommel:
        colors[-1:] = [(159,118,75,128),(172,166,168,161)]
    origin = poses[contact][1]
    ink = Image.new("RGBA", cel.size)
    pen = ImageDraw.Draw(ink)
    for i,color in enumerate(colors):
        corners = (trail[i], trail[i+1], end[i+1], end[i])
        pen.polygon([tuple(np.rint(point+origin).astype(int)) for point in corners], fill=color)
    if not pommel:
        def edge_points(i, points):
            _,_,butt,tip = poses[i]
            axis = (tip-butt)/np.linalg.norm(tip-butt)
            across = np.array([-axis[1],axis[0]])
            return np.array([tip+scale*(-back*axis+side*across) for back,side in points])

        for edge in EDGES:
            points = [segment[0] for segment in edge] + [edge[-1][1]]
            solid = edge_points(contact,points)
            sweep = solid+.17*(edge_points(load,points)+feet[contact]-feet[load]-solid)
            for i,(_,_,color) in enumerate(edge):
                quad = [sweep[i],sweep[i+1],solid[i+1],solid[i]]
                pen.polygon([tuple(np.rint(p+origin).astype(int)) for p in quad],
                            fill=(*ImageColor.getrgb(color),150))
    return Image.alpha_composite(cel, ink)


def bake(clip, scale, roots, sockets):
    blade = clip in BLADE_HURT
    columns = 2 if blade else 3
    with Image.open(SOURCE / f"{clip}.png") as master:
        bodies = [roster.trim(c, 180) for c in roster.grid(master.convert("RGBA"), columns, 2)]
    if blade:
        with Image.open(SOURCE / "slash-loads.png") as loads:
            raw = roster.trim(roster.grid(loads.convert("RGBA"),1,2)[int(clip == "heavy")],180)
            bodies[0] = raw.resize((round(raw.width*.81),round(raw.height*.81)),Image.Resampling.LANCZOS)
    feet = [np.array([root,cel.height-1]) for root,cel in zip(roots,bodies,strict=True)]
    poses = [fit(cel,clip,i,scale) for i,cel in enumerate(bodies)]
    drawings = [(pose[0],i) for i,pose in enumerate(poses)]
    contacts = [1] if blade else ([1,4] if clip == "kick" else [])
    for i in contacts:
        drawings.append((contact_smear(poses[i][0],clip,i,poses,feet,scale),i))
    w = max(c.width for c,_ in drawings)+4
    h = max(c.height for c,_ in drawings)+4
    atlas = Image.new("RGBA", (w*columns, h*((len(drawings)+columns-1)//columns)))
    frames = []
    for index, (cel, source) in enumerate(drawings):
        x, y = index % columns*w+2, index//columns*h+2
        atlas.paste(cel, (x, y))
        _, offset, butt, tip = poses[source]
        foot = feet[source]

        def world(xy):
            return np.round((xy-foot)/scale,3).tolist()

        frame = {"region": [x,y,cel.width,cel.height], "pivot": (foot+offset).tolist(),
                 "rack": world(sockets[source]), "polearm": [world(butt),world(tip)]}
        if blade or clip == "kick":
            hurt = BLADE_HURT[clip][source] if blade else HURT[source]
            frame["hurt"] = [world(r[:2])+world(r[2:]) for r in hurt]
            if source in contacts or (clip == "heavy" and source == 2):
                edges = strike_box(butt,tip,scale,not blade)
                frame["strike"] = world(edges[:2])+world(edges[2:])
        frames.append(frame)
    atlas.save(OUTPUT / f"ground-{clip}.webp", lossless=True, exact=True, method=4)
    return {"units": scale, "frames": frames}


if __name__ == "__main__":
    import hearth_air_art
    import hearth_defense_art
    import hearth_throw_art
    data = {name: bake(name, *spec) for name, spec in CLIPS.items()}
    data["swing"] = hearth_slash_passes.bake(SOURCE,OUTPUT)
    data["swing"]["smear_bands"] = sweep_bands()
    data.update(hearth_personal_art.bake_ground(SOURCE,OUTPUT))
    data.update(hearth_air_art.bake())
    data.update(hearth_defense_art.defense_clips())
    data.update(hearth_throw_art.bake())
    hearth_personal_art.bake_portrait(SOURCE,OUTPUT)
    izuna = hearth_personal_art.bake_drop(SOURCE,OUTPUT)
    (ROOT / "godot/data/hearth_izuna.json").write_text(json.dumps(izuna, indent=2)+"\n")
    (ROOT / "godot/data/hearth_ground.json").write_text(json.dumps(data, indent=2)+"\n")
