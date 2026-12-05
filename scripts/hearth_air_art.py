"""Register Hearth's air drawings, wrists and anatomical collision to the gameplay pivot."""
import json
from pathlib import Path

import numpy as np
from PIL import Image

from hearth_personal_art import pack
from hearth_polearm import strike_box
from hearth_slash_passes import UNITS, paper_matte, register

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/characters/hearth-and-alloy/air"
OUTPUT = ROOT / "godot/assets/fighters/hearth"
WORLD_PER_PIXEL = .57
# Coordinates are local to one 300 x 300 proof cell. Ground poses pin the
# soles. Flight poses pin the pelvis over a virtual foot so the legs can tuck.
# name, master, tile, pivot, rack eyelet, ferrule-side grip, blade-side grip,
# grip station along the billhook, and head / chest / extremity hurt rectangles.
HOP = [
    ("compress","hop",0,(145,280),(165,103),(169,201),(171,180),45,[(177,113,205,146),(110,131,189,194),(68,192,155,278),(159,194,229,278)]),
    ("spring","hop",1,(137,278),(156,75),(156,156),(198,132),63,[(168,86,199,125),(113,98,170,165),(48,168,133,277),(145,166,209,268)]),
    ("tuck","hop",2,(131,284),(157,56),(157,138),(198,113),65,[(166,69,198,108),(113,78,168,151),(93,149,137,243),(132,151,202,239)]),
    ("descend","hop",3,(148,268),(170,72),(169,175),(171,150),54,[(179,84,209,124),(112,100,189,163),(75,169,152,263),(164,168,239,267)]),
    ("step_in","hop",4,(147,306),(181,69),(165,148),(220,126),65,[(191,78,221,116),(119,89,191,157),(26,169,127,225),(62,164,147,244)]),
    ("step_out","hop",5,(126,314),(111,68),(160,134),(202,115),66,[(128,78,156,112),(74,84,153,155),(123,160,180,251),(156,150,237,232)]),
    ("land","air-passing",5,(142,264),(156,72),(175,173),(180,146),50,[(173,85,200,119),(116,102,184,162),(59,169,136,262),(155,171,220,262)]),
]
CHECKS = [
    ("jab_load","air-passing",0,(132,283),(158,53),(127,157),(129,139),73,[(171,69,203,107),(108,81,196,150),(78,146,147,262),(149,142,210,241)]),
    ("jab","air-checks",1,(130,282),(150,55),(129,139),(135,115),73,[(165,66,194,108),(95,81,165,149),(165,84,263,111),(69,144,201,254)]),
    ("jab_brake","air-passing",1,(120,283),(140,53),(110,157),(112,139),73,[(155,72,184,106),(87,85,172,151),(163,92,238,118),(59,146,194,259)]),
    ("heel_load","air-checks",3,(126,280),(153,48),(161,127),(174,105),94,[(161,69,195,104),(111,80,182,142),(80,150,145,266),(148,149,205,221)]),
    ("heel","air-checks",4,(121,280),(130,49),(142,131),(156,110),94,[(143,65,173,101),(94,79,155,142),(56,143,127,248),(141,143,258,225)]),
    ("heel_brake","air-checks",5,(125,278),(149,50),(156,129),(171,108),94,[(159,64,190,102),(110,79,182,145),(81,151,139,259),(144,145,202,226)]),
]
BILLHOOK = [
    ("slash_load","air-billhook",0,(132,281),(155,54),(160,132),(204,97),56,[(162,63,195,103),(108,76,185,147),(102,146,154,255),(150,139,210,226)]),
    ("slash","air-billhook",1,(131,278),(144,52),(176,130),(244,124),48,[(157,63,185,104),(95,73,179,144),(51,147,124,249),(149,149,247,229)]),
    ("slash_brake","air-billhook",2,(128,279),(155,64),(143,148),(212,154),48,[(168,76,196,116),(99,84,169,157),(80,156,144,261),(149,156,200,253)]),
    ("heavy_load","air-billhook",3,(132,269),(153,39),(180,17),(216,41),66,[(159,64,188,94),(102,53,180,125),(111,128,160,223),(153,126,205,212)]),
    ("heavy","air-billhook",4,(126,278),(156,52),(169,130),(224,161),48,[(165,69,196,105),(106,83,176,146),(48,134,132,219),(144,145,229,250)]),
    ("heavy_brake","air-billhook",5,(122,279),(154,69),(165,163),(214,200),113,[(163,85,193,121),(106,97,175,160),(65,161,129,237),(111,164,177,257)]),
]

AIR_CALL = [
    ("gather","air-call",0,(138,278),(146,46),(136,137),(144,115),72,[(169,61,200,105),(94,77,168,157),(75,150,203,254)]),
    ("pass","air-call",1,(135,278),(145,46),(132,137),(141,115),72,[(168,60,197,105),(87,76,167,158),(172,74,233,125),(66,148,197,254)]),
    ("release","air-call",2,(144,278),(147,46),(135,137),(144,115),72,[(170,60,200,104),(90,76,174,157),(171,74,264,125),(75,148,209,254)]),
]
THROW_GRIP = {"gather":(127,66), "pass":(232,83), "release":(256,83)}

def bake(source=SOURCE, output=OUTPUT, groups=None, centers=None):
    clips = {}
    if groups is None:
        groups = [("hop", HOP), ("air-checks", CHECKS), ("air-billhook", BILLHOOK), ("air-call", AIR_CALL)]
    for clip, poses in groups:
        frames = []
        for name, master, tile, pivot, socket, rear, front, station, boxes in poses:
            with Image.open(source / (master + ".png")) as page:
                w, h = page.width // 3, page.height // 2
                x, y = tile % 3 * w, tile // 3 * h
                cell = paper_matte(page.crop((x, y, x+w, y+h)))
                proof = page.width / 900
            spec = (name, pivot, socket, rear, front, station, boxes[0])
            _, cel, frame = register(cell, spec, proof, proof / WORLD_PER_PIXEL)
            def point(coords):
                return np.round((np.asarray(coords) - pivot) * WORLD_PER_PIXEL, 3).tolist()
            frame["hurt"] = [point(rect[:2]) + point(rect[2:]) for rect in boxes]
            if name in THROW_GRIP:
                frame["throw_grip"] = point(THROW_GRIP[name])
            if centers and name in centers:
                frame["chest"] = point(centers[name])
            if name in ["slash", "heavy"]:
                frame["strike"] = np.round(strike_box(*np.asarray(frame["polearm"]), 1, False), 3).tolist()
            if name in ["jab", "heel"]:
                start, end, hit = ((243, 99), (264, 98), (240, 87, 265, 112)) if name == "jab" else (
                    (194, 179), (251, 196), (199, 177, 259, 228))
                frame["glove" if name == "jab" else "boot"] = [point(start), point(end)]
                frame["strike"] = point(hit[:2]) + point(hit[2:])
            frames.append((name, cel, frame))
        clips[clip] = pack(frames, output / ("ground-" + clip + ".webp"), UNITS)
    return clips

if __name__ == "__main__":
    path = ROOT / "godot/data/hearth_ground.json"
    data = json.loads(path.read_text())
    data.update(bake())
    path.write_text(json.dumps(data, indent=2) + "\n")
