"""Bake the two paired throws from their 3-by-2 hand-drawn character sheets."""
import json

import numpy as np
from PIL import Image
from scipy import ndimage

from hearth_air_art import OUTPUT, ROOT
from hearth_personal_art import pack
from hearth_slash_passes import UNITS, paper_matte, register
from hearth_throw_breakdowns import LOADS, SETTLES, RECEIVER, RECEIVER_CHESTS, RECEIVER_SLIDE, RISES, FALLS, TURN

SOURCE = ROOT / "art/characters/hearth-and-alloy/throws"
ALLOY_ATLAS_SCALE = 1536 / 900
ALLOY_WORLD_SCALE = .51
# Each row pins the floor, the eyelet on the pack, both sides of the grip,
# the distance from the ferrule to the first fist, and the head rectangle.
HEARTH = {
    "forward": [
        ((145,268),(113,19),(121,155),(125,137),60,(186,58,215,97)),
        ((140,268),(116,20),(113,156),(117,139),60,(187,74,220,109)),
        ((139,268),(106,45),(132,184),(225,161),69,(179,88,205,126)),
        ((144,284),(102,10),(131,124),(233,72),69,(177,36,205,73)),
        ((133,271),(85,29),(121,138),(251,124),69,(161,65,194,99)),
        ((136,271),(106,30),(118,136),(120,112),76,(167,62,198,102)),
    ],
    "back": [
        ((143,269),(106,30),(176,166),(180,142),58,(193,76,224,114)),
        ((138,269),(106,35),(158,181),(154,129),48,(185,85,219,122)),
        ((140,269),(118,30),(125,128),(162,105),58,(187,75,219,111)),
        ((146,273),(114,39),(219,99),(224,77),85,(177,47,203,77)),
        ((145,273),(175,28),(168,151),(150,151),64,(80,72,115,105)),
        ((145,273),(174,31),(70,165),(65,124),61,(72,66,108,105)),
    ],
}
# Pelvis, knee or shin, leading contact point, lowest planted boot.
# Positive X always faces the direction in which the opponent will travel.
ALLOY = {
    "forward": [
        ((175,142),(204,171),(234,145),(82,265)),
        ((154,143),(183,168),(221,141),(92,272)),
        ((151,127),(155,172),(222,112),(151,213)),
        ((145,130),(159,164),(211,126),(127,250)),
        ((119,132),(192,124),(268,113),(87,207)),
        ((156,167),(217,190),(236,242),(30,248)),
    ],
    "back": [
        ((144,147),(97,156),(43,230),(26,209)),
        ((150,141),(211,97),(271,82),(48,35)),
        ((124,153),(207,125),(279,103),(91,57)),
        ((132,138),(163,177),(113,211),(105,212)),
        ((119,141),(197,196),(273,229),(267,248)),
        ((163,171),(222,190),(244,237),(27,250)),
    ],
}


def drawings(path):
    # A few extended hands and boots cross a tile edge. Isolate the complete
    # ink silhouette before cropping and retain its position in proof space.
    with Image.open(path) as source:
        matte = paper_matte(source)
    proof = matte.width / 900
    alpha = np.asarray(matte.getchannel("A"))
    labels, _ = ndimage.label(ndimage.binary_dilation(alpha > 35, iterations=3))
    figures = {}
    for label, box in enumerate(ndimage.find_objects(labels), 1):
        if box is None:
            continue
        y, x = box
        if min(y.stop-y.start, x.stop-x.start) < 70*proof:
            continue
        col = int((x.start+x.stop)/2/(300*proof))
        row = int((y.start+y.stop)/2/(300*proof))
        index = row*3+col
        if index in figures:
            raise ValueError(f"Two figures in {path.name} tile {index}")
        cel = matte.crop((x.start,y.start,x.stop,y.stop))
        cel.putalpha(Image.fromarray(np.where(labels[box] == label,alpha[box],0).astype(np.uint8)))
        offset = np.array([x.start/proof-col*300,y.start/proof-row*300])
        figures[index] = cel, offset
    if set(figures) != set(range(6)):
        raise ValueError(f"Expected six figures in {path.name}")
    return figures, proof


def register_hearth(master, rows, prefix, base=0):
    figures, proof = drawings(SOURCE / f"{master}.png")
    poses = []
    registrations = list(enumerate(rows))
    if master == "hearth-receiver":
        pivot, rack, near, far, _, head = rows[-1]
        registrations.extend((len(rows)-1, (pivot,rack,near,far,station,head)) for station in RECEIVER_SLIDE)
    for index, (drawing, (pivot,rack,near,far,station,head)) in enumerate(registrations,base):
        body, offset = figures[drawing]
        name = prefix + str(index)
        pins = [np.asarray(pin)-offset for pin in (pivot,rack,near,far)]
        spec = (name,*pins,station,np.asarray(head)-np.tile(offset,2))
        name, cel, frame = register(body,spec,proof,proof/.57)
        if master == "hearth-receiver":
            frame["chest"] = ((np.asarray(RECEIVER_CHESTS[drawing])-pivot)*.57).round(3).tolist()
        if prefix == "reverse" and (index in (4,5) or index >= 13):
            frame["rack_face"] = -1
        poses.append((name,cel,frame))
    return poses


def register_alloy(master, rows, base):
    figures, proof = drawings(SOURCE / f"{master}.png")
    poses = []
    # Normalize the drawings to the original Alloy sheet's atlas scale.
    scale = ALLOY_ATLAS_SCALE
    for i, (pivot, joint, tip, foot) in enumerate(rows):
        body, offset = figures[i]
        if not np.isclose(proof,scale):
            body = body.resize(tuple(round(n*scale/proof) for n in body.size),Image.Resampling.LANCZOS)
        frame = {"pivot": ((np.asarray(pivot)-offset)*scale).round(3).tolist(),
                 "sole": round((foot[1]-pivot[1])*ALLOY_WORLD_SCALE,3)}
        for key, point in (("joint",joint),("tip",tip)):
            frame[key] = ((np.asarray(point)-pivot)*ALLOY_WORLD_SCALE).round(3).tolist()
        poses.append((str(base+i),body,frame))
    return poses


def bake():
    ground = {}
    partner = {}
    for direction in ("forward", "back"):
        prefix = "drive" if direction=="forward" else "reverse"
        master = f"hearth-{direction}"
        poses = register_hearth(master,HEARTH[direction],prefix)
        poses += register_hearth(master+"-load",LOADS[direction],prefix,6)
        poses += register_hearth(master+"-settle",SETTLES[direction],prefix,12)
        ground[f"throw-{direction}"] = pack(poses,OUTPUT/f"ground-throw-{direction}.webp",UNITS,5)

        master = f"alloy-{direction}"
        poses = register_alloy(master,ALLOY[direction],0)
        poses += register_alloy(master+"-rise",RISES[direction],6)
        poses += register_alloy(master+"-fall",FALLS[direction],12)
        if direction == "back":
            poses += register_alloy(master+"-turn",TURN,18)
        partner[direction] = pack(poses,OUTPUT/f"throw-alloy-{direction}.webp",ALLOY_ATLAS_SCALE/ALLOY_WORLD_SCALE,5)
    ground["throw-receiver"] = pack(register_hearth("hearth-receiver",RECEIVER,"caught"),
                                    OUTPUT/"ground-throw-receiver.webp",UNITS)
    roster = json.loads((OUTPUT.parent/"manifest.json").read_text())
    reel = roster["fighters"][0]["wall_reel"]
    partner["anvil_chests"] = {}
    for key, point in [(0,(169,151)),(1,(210,171)),(2,(170,177)),(3,(184,192)),(4,(181,173)),(5,(201,218))]:
        frame = reel["frames"][key]
        scale = 150/frame.get("render_body_height",frame["body_height"])
        partner["anvil_chests"][str(key)] = ((np.asarray(point)-frame["pivot"])*scale).round(3).tolist()
    (ROOT/"godot/data/hearth_throw.json").write_text(json.dumps(partner,indent=2)+"\n")
    return ground


if __name__ == "__main__":
    ground_file = ROOT / "godot/data/hearth_ground.json"
    ground = json.loads(ground_file.read_text())
    ground.update(bake())
    ground_file.write_text(json.dumps(ground,indent=2)+"\n")
