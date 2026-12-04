"""Bake the grounded DLC sprites, their foot/rack registration and contact geometry."""
import importlib
import json

import numpy as np
from pathlib import Path

from PIL import Image, ImageDraw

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
CAP = {1: (499, 173, 535, 197), 4: (507, 263, 541, 289)}

# Material intervals along the attacking hand/shaft, measured from each
# registered load and endpoint. Narrow swept strips leave the leading cap clear.
TRACES = [
    ([(252,191),(282,180),(306,167),(383,135),(404,125)],
     [(321,160),(365,173),(414,181),(496,182),(527,181)]),
    ([(239,176),(269,183),(306,201),(377,225),(398,236)],
     [(331,200),(375,221),(417,240),(498,266),(533,278)]),
]
INK = [(181,88,33,150), (179,135,92,146), (100,65,44,160), (166,153,139,176)]


def smear(cel, attack, roots, heights):
    previous, end = TRACES[attack]
    load, contact = attack * 3, attack * 3 + 1
    ox, oy = roots[contact] - roots[load], heights[contact] - heights[load]
    # Only the last part of the travel has dense ink, behind the solid leading edge.
    trail = [(round(x + (px + ox - x)*.72), round(y + (py + oy - y)*.72))
             for (px, py), (x, y) in zip(previous, end)]
    ink = Image.new("RGBA", cel.size)
    pen = ImageDraw.Draw(ink)
    for i, color in enumerate(INK):
        pen.polygon([trail[i], trail[i+1], end[i+1], end[i]], fill=color)
    return Image.alpha_composite(cel, ink)


# The contact masters foreshorten the heavy shaft. Extend a clear band of
# bare wood along its own slope, preserving the hand, steel and anatomy scale.
def extend_shaft(cel):
    cut, length = 440, 150
    alpha = np.asarray(cel.getchannel("A"))
    def center(x):
        return np.flatnonzero(alpha[:,x] > 200).mean()
    slope = (center(cut+15)-center(cut-15))/30
    offset = round(length*slope)
    page = Image.new("RGBA", (cel.width+length, cel.height))
    page.paste(cel.crop((0,0,cut,cel.height)), (0,0))
    strip = cel.crop((cut,0,cut+1,cel.height))
    for x in range(length):
        page.paste(strip, (cut+x,round(slope*x)))
    page.paste(cel.crop((cut,0,cel.width,cel.height)), (cut+length,offset))
    return page, offset


# Blade steel only, in trimmed clean source pixels. Heavy's second active
# exposure drops its rectangle together with its crescent.
BLADES = {"slash": {1:(713,167,837,206)},
          "heavy": {1:(632,180,751,214), 2:(570,262,692,298)}}
BLADE_HURT = {
    "slash": [[(290,218,590,345),(285,87,520,221),(433,37,496,110)],
              [(20,201,322,363),(79,55,342,210),(160,42,224,109)],
              [(11,205,331,364),(75,56,286,218),(169,43,232,119)],
              [(23,201,325,367),(76,53,277,210),(176,41,234,112)]],
    "heavy": [[(292,292,585,436),(309,89,531,283),(411,146,482,215)],
              [(23,202,313,347),(86,58,330,202),(172,37,234,110)],
              [(19,213,313,363),(66,81,292,229),(157,68,223,139)],
              [(18,205,310,353),(74,59,242,213),(176,47,242,121)]]}


def blade_smear(cel, clip, root, scale, load_root, load_height, dy):
    heavy = clip == "heavy"
    # Rear elbow, wrist, forward grip, shaft collar, steel toe, spear tip.
    before = ([(226,182),(204,115),(305,160),(73,46),(57,75),(2,25)] if heavy
              else [(311,163),(320,127),(172,73),(72,40),(61,73),(2,23)])
    before = [(x*2*.81-load_root+root,y*2*.81-load_height+cel.height) for x,y in before]
    after = ([(105,134),(146,165),(320,177),(762,197+dy),(828,156+dy),(902,213+dy)] if heavy
             else [(153,155),(229,195),(334,191),(701,191),(752,140),(837,188)])
    # Ink the last part of the circular path. The trail lies above the solid
    # edge as the axe comes down, with a lighter and wider band at the blade.
    trail = []
    for i, ((px,py),(x,y)) in enumerate(zip(before,after)):
        trail.append((round(x+.17*(px-x)), round(y+.17*(py-y)-(i+1)*scale*1.4)))
    ink = Image.new("RGBA", cel.size)
    pen = ImageDraw.Draw(ink)
    colors = INK[:3]+[(159,118,75,128),(172,166,168,161)]
    for i,color in enumerate(colors):
        pen.polygon([trail[i],trail[i+1],after[i+1],after[i]],fill=color)
    return Image.alpha_composite(cel,ink)


def bake(clip, scale, roots, sockets):
    blade = clip in BLADES
    columns = 2 if blade else 3
    offsets = {}
    with Image.open(SOURCE / f"{clip}.png") as master:
        cels = [roster.trim(c, 180) for c in roster.grid(master.convert("RGBA"), columns, 2)]
    ids = list(range(len(cels)))
    if blade:
        with Image.open(SOURCE / "slash-loads.png") as loads:
            raw = roster.trim(roster.grid(loads.convert("RGBA"),1,2)[int(clip == "heavy")],180)
            cels[0] = raw.resize((round(raw.width*.81),round(raw.height*.81)),Image.Resampling.LANCZOS)
        if clip == "heavy":
            for i in range(1,4):
                cels[i], offsets[i] = extend_shaft(cels[i])
        cels.append(blade_smear(cels[1],clip,roots[1],scale,roots[0],cels[0].height,offsets.get(1,0)))
        ids.append(1)
    if clip == "kick":
        heights = [c.height for c in cels]
        for attack, index in enumerate((1, 4)):
            cels.append(smear(cels[index], attack, roots, heights))
            ids.append(index)
    w, h = max(c.width for c in cels)+4, max(c.height for c in cels)+4
    atlas = Image.new("RGBA", (w*columns, h*((len(cels)+columns-1)//columns)))
    frames = []
    for index, (cel, source) in enumerate(zip(cels, ids)):
        x, y = index % columns*w+2, index//columns*h+2
        atlas.paste(cel, (x, y))
        foot = roots[source], cel.height-1

        def world(px, py):
            return [round((px-foot[0])/scale, 3), round((py-foot[1])/scale, 3)]

        frame = {"region": [x, y, cel.width, cel.height], "pivot": foot,
                 "rack": world(*sockets[source])}
        if clip == "kick":
            frame["hurt"] = [world(*r[:2])+world(*r[2:]) for r in HURT[source]]
            if source in CAP:
                cap = CAP[source]
                frame["strike"] = world(*cap[:2])+world(*cap[2:])
        if blade:
            frame["hurt"] = [world(*r[:2])+world(*r[2:]) for r in BLADE_HURT[clip][source]]
            if source in BLADES[clip]:
                a,b,c,d = BLADES[clip][source]
                dx,dy = (150,offsets[source]) if clip == "heavy" else (0,0)
                frame["strike"] = world(a+dx,b+dy)+world(c+dx,d+dy)
        frames.append(frame)
    atlas.save(OUTPUT / f"ground-{clip}.webp", lossless=True, exact=True, method=4)
    return {"units": scale, "frames": frames}


if __name__ == "__main__":
    data = {name: bake(name, *spec) for name, spec in CLIPS.items()}
    (ROOT / "godot/data/hearth_ground.json").write_text(json.dumps(data, indent=2)+"\n")
