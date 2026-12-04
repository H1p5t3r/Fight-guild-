"""Register Hearth's acting masters on the pitch, using the roster entrance matte pass."""
import importlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from hearth_polearm import fit
import hearth_acting_rack as rack

register = importlib.import_module("bake-character-entrances")
ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "art/characters/hearth-and-alloy/cinematics/masters"
OUTPUT = ROOT / "godot/assets/fighters/hearth"
# Each peg is the x position in the trimmed drawing of the named landmark.
# The second coordinate is that landmark's offset from the gameplay foot root
# in world units. Stacked Hands places the front boot at +38 and pommel at +18.
# Calibrate by the boot and face at guard scale, holding units across each sheet.
CLIPS = {
    # Track Alloy’s pelvis as his back hits the floor and he rises over the knee.
    "alloy-down": (2, 175, 3.22, [(x, 0) for x in (184, 276, 202, 182)]),
    # Hearth's weight-bearing boot moves through the stride.
    "stride": (3, 185, 3.38, [(185, 12), (153, 4), (177, 4), (231, 18), (158, 4), (170, 5)]),
    # Support, then the lead boot as Alloy passes behind Hearth.
    "handoff": (3, 185, 3.52, [(198,12), (324,38), (335,38), (330,38), (398,38), (420,38)]),
    # Supporting boot, grounded knee, then the planted near hand.
    "loss": (4, 234, 2.65, [(155,38), (143,38), (98,12), (213,52), (214,52), (201,52), (197,52), (225,52)]),
    # Register the planted pommel as Hearth folds and Alloy accepts her weight.
    "catch": (4, 215, 2.69, [(x,18) for x in (182,186,271,310,294,280,266,272)]),
    # Hearth pivots at the near boot. Alloy's kneel has its own root at the knee.
    "turn": (4, 234, 3.02, [(219,38), (192,38), (159,38), (157,38), (193,0), (94,0), (93,0), (99,0)]),
}


def bake(name, columns, matte, units, pegs, rack_art):
    with Image.open(SOURCES / f"{name}.png") as master:
        cells = register.grid(master.convert("RGBA"), columns, 2)
    keys = [register.trim(cell, matte) for cell in cells]
    pivots = [(round(peg-units*offset), cel.height-1) for cel,(peg,offset) in zip(keys,pegs,strict=True)]
    return pack(name, keys, pivots, columns, units, rack_art)


def bake_roll():
    # From supine to the near shoulder, over the back, palms down, knee and runner.
    # The bottom-right drawing crosses the regular cell boundary by four pixels.
    boxes = [(0, 0, 516, 512), (516, 0, 1002, 512), (1002, 0, 1536, 512),
             (0, 512, 502, 1024), (502, 512, 994, 1024), (994, 512, 1536, 1024)]
    roots = [283, 199, 176, 181, 196, 243]
    with Image.open(SOURCES / "alloy-roll.webp") as master:
        keys = []
        for box in boxes:
            drawing = master.crop(box)
            keys.append(drawing.crop(drawing.getchannel("A").getbbox()))
    pivots = [(x, cel.height - 2) for x, cel in zip(roots, keys, strict=True)]
    return pack("alloy-roll", keys, pivots, 3, 3.35, [])


def register_rack(original, rendered, offset, pivot, clip, index, rack_art):
    empty, weapons = rack.separate(original, clip, index)
    if not weapons:
        return rendered
    # The refitted polearm and fingers are in front of the rack. Preserve every
    # pixel the pole bake changed, even when a sheath crosses its silhouette.
    x,y = map(int, offset)
    box = (x,y,x+original.width,y+original.height)
    fitted = np.array(rendered.crop(box))
    same_ink = np.all(fitted == np.asarray(original), axis=2)
    fitted[same_ink] = np.asarray(empty)[same_ink]
    rendered.paste(Image.fromarray(fitted),(x,y))
    for weapon,layer in weapons.items():
        rgba = np.array(layer)
        rgba[~same_ink,3] = 0
        layer = Image.fromarray(rgba)
        bounds = layer.getchannel("A").getbbox()
        if bounds:
            rack_art.append((clip, index, weapon, layer.crop(bounds), bounds[0]-pivot[0], bounds[1]-pivot[1]))
    return rendered


def pack_rack(rack_art):
    rows = {}
    width = 1024
    x,y,row_height = 2,2,0
    placements = []
    for clip,index,weapon,layer,dx,dy in rack_art:
        if x + layer.width + 2 > width:
            x,y,row_height = 2,y+row_height+4,0
        rows.setdefault(clip+str(index), {})[weapon] = [x,y,layer.width,layer.height,dx,dy]
        placements.append((layer,(x,y)))
        x += layer.width+4
        row_height = max(row_height,layer.height)
    page = Image.new("RGBA", (width,y+row_height+2))
    for layer,at in placements:
        page.paste(layer,at)
    page.save(OUTPUT / "acting-rack.webp", lossless=True, exact=True, method=4)
    (ROOT / "godot/data/hearth_acting_rack.json").write_text(json.dumps(rows, indent=2) + "\n")


def pack(name, keys, pivots, columns, units, rack_art):
    poses = []
    for i,(cel,pivot) in enumerate(zip(keys,pivots,strict=True)):
        if name in ("turn", "catch"):
            cel = rack.clear_victory_matte(cel)
            if name == "turn" and i == 4:
                cel = rack.arrival_dust(keys[i],cel)
        if name in ("alloy-down", "alloy-roll") or (name == "turn" and i >= 4):
            poses.append((cel, pivot, []))
            continue
        original = cel
        cel, offset, butt, tip = fit(original, name, i, units, pivot[0])
        cel = register_rack(original, cel, offset, pivot, name, i, rack_art)
        marks = [np.round((point-pivot)/units,3).tolist() for point in (butt,tip)]
        poses.append((cel, (offset+pivot).tolist(), marks))
    if name == "handoff":
        # Closed lips from the adjacent settled drawing. Only this patch changes
        # during an utterance; the eyes, hood, rack, planted feet and hand stay put.
        closed = keys[4].copy()
        mouth = keys[5].crop((378,159,398,177))
        mask = Image.new("L", mouth.size)
        ImageDraw.Draw(mask).ellipse((0,3,19,17), fill=255)
        closed.paste(mouth,(351,162),mask.filter(ImageFilter.GaussianBlur(.8)))
        cel, offset, butt, tip = fit(closed, name, 4, units, pivots[4][0])
        poses.append((cel,(offset+pivots[4]).tolist(),poses[4][2]))

    width = max(c.width for c,_,_ in poses)+4
    height = max(c.height for c,_,_ in poses)+4
    page = Image.new("RGBA", (columns*width, ((len(poses)+columns-1)//columns)*height))
    regions = []
    for i,(cel,pivot,marks) in enumerate(poses):
        x,y = i%columns*width+2, i//columns*height+2
        page.paste(cel,(x,y))
        regions.append([x,y,cel.width,cel.height,*pivot,units,*marks])
    page.save(OUTPUT / f"{name if name != 'stacked' else 'stacked-polearm'}.webp",lossless=True,exact=True,method=4)
    return regions


if __name__ == "__main__":
    rack_art = []
    frames = {name: bake(name, *spec, rack_art) for name, spec in CLIPS.items()}
    pack_rack(rack_art)
    idle = SOURCES.parents[1] / "idle"
    keys = [Image.open(idle/name).convert("RGBA") for name in ("stacked-hands.png","stacked-empty.webp","stacked-call.webp")]
    frames["stacked-polearm"] = pack("stacked", keys, [(554,1435)]*3, 3, 8.855, rack_art)
    frames["alloy-roll"] = bake_roll()
    (ROOT / "godot/data/hearth_acting.json").write_text(json.dumps(frames, indent=2) + "\n")
