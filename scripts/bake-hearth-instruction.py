"""Register Instruction's throw, tumbling satchel, and six weight-bearing vault drawings."""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from hearth_personal_art import pack, bake_portrait
from hearth_slash_passes import UNITS, paper_matte, register

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/characters/hearth-and-alloy/instruction"
OUT = ROOT / "godot/assets/fighters/hearth"
# Coordinates in a 660 px proof, local to each 220 px cell. Keep the same
# head scale across poses. The heavy billhook is registered to the support hand.
THROW = [
    ("unclip", (106,204),(77,66),(158.2,118),(158,107),74,(103,53,147,92)),
    ("swing", (102,204),(72,66),(149.5,118),(149,107),74,(98,53,142,92)),
    ("release", (99,204),(74,64),(148,119),(147,108),74,(98,52,142,90)),
]
# Planted / virtual foot and weapon-hand sockets measured on each drawing.
VAULT = [
    ((112,192),(128,143)), ((103,196),(264-220,75)),
    ((112,177),(562-440,87)), ((111,190),(128,25)),
    ((102,171),(114,153)), ((101,201),(169,193)),
]

def components(page):
    rgba = paper_matte(page)
    alpha = np.asarray(rgba.getchannel("A"))
    labels, _ = ndimage.label(ndimage.binary_dilation(alpha > 40, iterations=2))
    parts = {}
    for i, box in enumerate(ndimage.find_objects(labels),1):
        if box is None: continue
        ys,xs = box
        if xs.stop-xs.start < 100 or ys.stop-ys.start < 100: continue
        cy,cx = ndimage.center_of_mass(alpha,labels,i)
        cell = (int(cx//(page.width/3)),int(cy//(page.height/2)))
        part = rgba.crop((xs.start,ys.start,xs.stop,ys.stop))
        part.putalpha(Image.fromarray(np.where(labels[box]==i,alpha[box],0).astype("uint8")))
        if cell in parts: raise ValueError(f"two full figures in {cell}")
        parts[cell] = (part,np.array([xs.start,ys.start]))
    if len(parts)!=6: raise ValueError(f"incomplete page {list(parts)}")
    return parts

def main():
    with Image.open(SOURCE/"satchel.png") as master:
        proof = master.width / 660
        tile = master.width//3
        poses = []
        for i,row in enumerate(THROW):
            cell = paper_matte(master.crop((i*tile,0,(i+1)*tile,master.height//2)))
            poses.append(register(cell,row,proof,proof/.86))
        throw = pack(poses,OUT/"instruction-throw.webp",UNITS)
        parts = components(master)
        bags = []
        for i in range(3):
            pic,_ = parts[i,1]
            size = tuple(round(n/proof*.34*UNITS) for n in pic.size)
            pic = pic.resize(size,Image.Resampling.LANCZOS)
            bags.append((str(i),pic,{"pivot":[size[0]*.5,size[1]*.56]}))
        bag = pack(bags,OUT/"instruction-bag.webp",UNITS)
    with Image.open(SOURCE/"vault.png") as master:
        proof = master.width/660
        parts = components(master)
        poses = []
        for i,(root,hand) in enumerate(VAULT):
            col,row = i%3,i//3
            body,origin = parts[col,row]
            tile = np.array([col*220,row*220])
            pivot = (np.array(root)+tile)*proof-origin
            wrist = (np.array(hand)-np.array(root))*.72
            poses.append((str(i),body,{"pivot":pivot.round(3).tolist(),"grip":wrist.round(3).tolist()}))
        vault = pack(poses,OUT/"instruction-vault.webp",round(proof/.72,6))
    bake_portrait(SOURCE,OUT,"instruction")
    path = ROOT/"godot/data/hearth_instruction_art.json"
    path.write_text(json.dumps({"throw":throw,"bag":bag,"vault":vault},indent=2)+"\n")

if __name__=="__main__":
    main()
