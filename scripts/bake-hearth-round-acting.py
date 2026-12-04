"""Register Hearth's acting masters on the pitch, using the roster entrance matte pass."""
import importlib
import json
from pathlib import Path

import numpy as np
from PIL import Image

from hearth_polearm import fit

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


def bake(name, columns, matte, units, pegs):
    with Image.open(SOURCES / f"{name}.png") as master:
        cells = register.grid(master.convert("RGBA"), columns, 2)
    keys = [register.trim(cell, matte) for cell in cells]
    pivots = [(round(peg-units*offset), cel.height-1) for cel,(peg,offset) in zip(keys,pegs,strict=True)]
    return pack(name, keys, pivots, columns, units)


def pack(name, keys, pivots, columns, units):
    poses = []
    for i,(cel,pivot) in enumerate(zip(keys,pivots,strict=True)):
        if name == "alloy-down" or (name == "turn" and i >= 4):
            poses.append((cel, pivot, []))
            continue
        cel, offset, butt, tip = fit(cel, name, i, units, pivot[0])
        marks = [np.round((point-pivot)/units,3).tolist() for point in (butt,tip)]
        poses.append((cel, (offset+pivot).tolist(), marks))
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
    frames = {name: bake(name, *spec) for name, spec in CLIPS.items()}
    idle = SOURCES.parents[1] / "idle"
    keys = [Image.open(idle/name).convert("RGBA") for name in ("stacked-hands.png","stacked-empty.webp","stacked-call.webp")]
    frames["stacked-polearm"] = pack("stacked", keys, [(554,1435)]*3, 3, 8.855)
    (ROOT / "godot/data/hearth_acting.json").write_text(json.dumps(frames, indent=2) + "\n")
