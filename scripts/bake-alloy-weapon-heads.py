"""Publish Alloy's illustrated blades in their worn, thrown and planted orientations.

Landmarks below are percentages of each original cropped drawing (catch to land).
The metal starts at the neck. The grip, hands, shaft, actor scale and pivot
stay registered; only the steel gets a broader silhouette at match distance.
"""
import json
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art/characters/hearth-and-alloy/acrobatics"
OUT = ROOT / "godot/assets/fighters/hearth"
PAIR = ROOT / "godot/data/hearth_pair.json"
# Neck and end of the steel. For the two curved tools, trace the outside
# of the head as well, preserving nearby boots, tabard and gauntlets.
EDGES = {
    "daggers": [
        (59.2,73.0,72.5,81.4), (54,60.8,67.2,69.8), (72.9,58,86.5,65.6),
        (39.3,65,50.0,71.8), (87,42.2,97.3,40.9), (86.4,46.5,97.5,54.1),
        (90.3,62.7,97.6,71.2)],
    "broadsword": [
        (34.4,39.3,2.5,13.3), (48.1,39.1,1.5,24.2), (39,25,2.3,9.2),
        (43.3,35.8,2.4,30.0), (67.1,39.8,99.2,39.3), (67.2,43.6,97.4,50.2),
        (64.8,48.1,98.4,46.5)],
    "scythe": [
        (84.1,82.4,84.2,58.0), (84.2,19.4,74.1,3.4), (84.7,62.1,84.5,44.2),
        (83.0,44.3,75.5,29.8), (87.2,10.9,77.2,3.2), (85.0,15.0,75.2,4.8),
        (86.1,23.3,77.8,9.4)],
    "hatchet": [
        (57,10.9,64.8,9.1), (59.7,9.7,71.3,7.9), (87.3,12.3,96.4,15.6),
        (69.3,69.8,75.6,82.3), (89.8,60.8,94.0,68.8), (89.9,68.5,96.3,80.9),
        (71.9,78.3,78.7,93.7)],
}
MASKS = {
    "scythe": [
        [(81,82),(84,77),(83,55),(90,60),(100,69),(100,99),(90,99),(81,90)],
        [(81,18),(83,10),(71,1),(88,0),(99,1),(100,26),(97,29),(91,21),(84,23)],
        [(80,59),(87,57),(82,40),(94,45),(100,48),(100,74),(86,76),(83,66),(79,63)],
        [(79,42),(83,37),(73,29),(79,24),(97,24),(100,50),(95,49),(89,44),(82,47)],
        [(84,10),(83,7),(74,3),(79,0),(98,0),(100,13),(95,13),(92,11),(86,14)],
        [(82,15),(84,10),(73,5),(77,0),(95,0),(100,10),(100,21),(91,18),(84,18)],
        [(84,23),(88,19),(75,8),(80,4),(94,6),(100,16),(100,28),(92,24),(84,27)]],
    "hatchet": [
        [(55,10),(58,8),(49,1),(58,0),(67,4),(68,11),(65,15),(61,11),(57,14)],
        [(57,9),(61,7),(54,1),(60,0),(73,3),(74,12),(68,13),(64,10),(59,13)],
        [(86,12),(88,9),(83,2),(92,1),(98,4),(100,19),(93,21),(90,16),(85,16)],
        [(67,69),(70,70),(79,65),(83,69),(82,80),(76,85),(63,79),(62,74)],
        [(88,59),(90,59),(92,53),(99,56),(98,62),(96,71),(85,68),(86,65),(89,63)],
        [(88,66),(91,67),(92,61),(99,64),(99,75),(97,84),(86,81),(84,77),(90,73)],
        [(70,76),(73,77),(79,73),(79,83),(79,95),(73,96),(66,91),(67,88),(72,85)]],
}
# Longitudinal / transverse scale at the ferrule or guard.
PROFILE = {"daggers": (1.43, 2.65), "broadsword": (1.20, 2.05),
           "scythe": (1.67, 1.67), "hatchet": (2.12, 2.12)}
LOOSE = {
    "daggers": ((50,44),(50,97),[(20,44),(80,44),(80,100),(20,100)]),
    "broadsword": ((50,29),(50,98),[(25,29),(76,29),(76,100),(25,100)]),
    "scythe": ((18,75),(44,95),[(15,72),(23,75),(19,80),(35,91),(48,93),(49,100),(0,100),(0,71),(10,71)]),
    "hatchet": ((34,66),(50,97.6),[(28,65),(42,68),(51,70),(86,75),(88,100),(0,100),(0,68),(24,62)]),
}
# Half width of the steel on each straight-bladed drawing, relative to its length.
WIDTH = {"daggers": .105, "broadsword": .113}

@lru_cache(maxsize=24)
def sheet(name):
    return Image.open(ART / name).convert("RGBA")

def crop(key):
    x,y,w,h = key["region"]
    return sheet(key["file"]).crop((x,y,x+w,y+h))

def pixels(value):
    return np.asarray(value, dtype=float)

def int_pair(v):
    return np.rint(v).astype(int).tolist()

def enlarge(cel, name, neck, tip, polygon):
    dims = pixels(cel.size)
    neck,tip = pixels(neck)*dims/100, pixels(tip)*dims/100
    axis = (tip-neck)/np.linalg.norm(tip-neck)
    across = np.array([-axis[1],axis[0]])
    along,wide = PROFILE[name]
    matrix = along*np.outer(axis,axis) + wide*np.outer(across,across)
    if polygon is None:
        width = np.linalg.norm(tip-neck)*WIDTH[name]+2
        a,b = neck-axis*1.6,tip+4*axis
        hull = [a+width*across,b+width*.72*across,b-width*.72*across,a-width*across]
    else:
        hull = pixels(polygon)*dims/100
    matte = Image.new("L",cel.size)
    ImageDraw.Draw(matte).polygon([tuple(v) for v in hull], fill=255)
    rgba = np.array(cel)
    mask = np.asarray(matte)>0
    steel = rgba.copy()
    steel[~mask,3] = 0
    # A broader lit plane separates steel from the quay's ironwork. Keep
    # the outer ink dark and leave the orange cloth and wood untouched.
    cast = steel[:, :, :3].astype(float)
    value = cast.mean(axis=2)
    lit = (np.clip((value-42)/95,0,1)*np.clip((251-value)/78,0,1))[:,:,None]
    steel[:, :, :3] = np.minimum(255, cast+lit*np.array([22,23,23])).astype(np.uint8)
    if polygon is not None:
        rgba[mask,3] = 0
    # All observed ink is kept, including steel that now extends past the old cel.
    transformed = (hull-neck) @ matrix.T + neck
    low = np.minimum(np.floor(transformed.min(axis=0)-2),[0,0]).astype(int)
    high = np.maximum(np.ceil(transformed.max(axis=0)+2),dims).astype(int)
    inverse = np.linalg.inv(matrix)
    affine = np.column_stack([inverse, neck+inverse@(low-neck)])
    size = tuple(high-low)
    layer = Image.fromarray(steel).transform(size, Image.Transform.AFFINE, affine.flatten(), Image.Resampling.BICUBIC)
    result = Image.new("RGBA",size)
    result.paste(Image.fromarray(rgba),tuple(-low))
    result.alpha_composite(layer)
    return result,-low,lambda point: neck+matrix@(pixels(point)-neck)

def pack(name, frames, columns):
    w = max(im.width for im,k in frames)+4
    h = max(im.height for im,k in frames)+4
    page = Image.new("RGBA",(w*columns,h*((len(frames)+columns-1)//columns)))
    for i,(im,k) in enumerate(frames):
        x,y = i%columns*w+2, i//columns*h+2
        page.paste(im,(x,y))
        k["region"] = [x,y,im.width,im.height]
        k["file"] = name+".webp"
    page.save(OUT/(name+".webp"), lossless=True, exact=True, method=4)

# Last loaded wrist and the two ends of the broad cutting surface, in the
# original turn/contact cels. The middle positions are projected passing
# landmarks (world units) for a cartwheel, rise, downstroke and horizontal cut.
TURN_WRIST = {"daggers": (35.5,61), "scythe": (65,65), "hatchet": (75,60), "broadsword": (58,39)}
CUFF = {"daggers": [(41,53),(73,45.5)], "scythe": [(57,67),(54,31.7)],
        "hatchet": [(67.6,62.8),(73,45.8)], "broadsword": [(65.5,40.8),(52.5,48.6)]}
HEEL = {"daggers": [(40,65),(88,40)], "scythe": [(97,45),(98,11)],
        "hatchet": [(65,77),(97,58)], "broadsword": [(7,37),(94,43)]}
# Wrist, ferrule, far corner of the head, sharp point and forearm cuff.
PASS = {
    "daggers": [(19,-49),(29,-49),(31,-42),(54,-39),(8,-44)],
    "scythe": [(37,-122),(63,-124),(90,-131),(87,-151),(26,-116)],
    "hatchet": [(34,-158),(45,-167),(54,-177),(69,-167),(23,-151)],
    "broadsword": [(4,-57),(12,-57),(17,-43),(24,-43),(-4,-55)],
}
# Landmark indices are in PASS order. Each strip carries its own material
# across the projected path and tapers in opacity toward the forearm.
SEGMENTS = {"cuff": (4,0,.58), "grip": (0,1,.82), "blade": (1,3,1), "bevel": (3,2,1)}
MATERIALS = [
    ("cuff",.0,.24,(141,127,118)), ("cuff",.24,.70,(91,67,53)), ("cuff",.70,1.0,(70,54,46)),
    ("grip",.0,.16,(92,62,50)), ("grip",.16,.58,(122,84,57)), ("grip",.58,.86,(102,70,52)),
    ("grip",.86,1.0,(180,140,94)), ("blade",.0,.23,(86,81,87)), ("blade",.23,.71,(160,148,144)),
    ("blade",.71,1.0,(213,199,181)), ("bevel",.0,.15,(235,218,193)),
]

def sweep(name, last, end, key, clean):
    """Draw the last trail over the body, leaving the leading hand and steel solid."""
    last,end,mid = map(pixels,(last,end,PASS[name]))
    # Two quadratic spans meet at the chosen passing rig with a common tangent.
    tangent = (end-last)*.16
    def position(t):
        if t < .5:
            u = t*2
            return (1-u)**2*last + 2*u*(1-u)*(mid-tangent) + u*u*mid
        u = (t-.5)*2
        return (1-u)**2*mid + 2*u*(1-u)*(mid+tangent) + u*u*end
    paths = [position(t) for t in np.linspace(.27,.99,19)]
    ppu = key["pixels_per_world_unit"]
    start = np.floor(np.vstack(paths).min(axis=0)*ppu-13)
    stop = np.ceil(np.vstack(paths).max(axis=0)*ppu+13)
    layer = Image.new("RGBA", tuple((stop-start).astype(int)))
    # Each short quadrilateral is actual swept material. The narrow edge on
    # the inside of the sickle and the boxy hatchet cheek get distinct traces.
    pen = ImageDraw.Draw(layer)
    for material,inner,outer,color in MATERIALS:
        near_index, far_index, opacity_scale = SEGMENTS[material]
        for j in range(1,len(paths)):
            points = []
            for rig,k in [(paths[j-1],inner),(paths[j-1],outer),(paths[j],outer),(paths[j],inner)]:
                a, b = rig[near_index], rig[far_index]
                points.append(tuple((a+(b-a)*k)*ppu-start))
            v = j/(len(paths)-1)
            opacity = round((29+150*v**.70) * opacity_scale)
            pen.polygon(points, (*color,opacity))
    # Preserve the drawn near glove, wrapped grip, mounted blade, and their ink.
    wrist,neck,heel,tip,cuff = end*ppu-start
    keep = Image.new("L",layer.size)
    pen = ImageDraw.Draw(keep)
    pen.line([tuple(cuff),tuple(wrist)],fill=255,width=round(ppu*7))
    pen.line([tuple(wrist),tuple(neck)],fill=255,width=max(4,round(ppu*4)))
    pen.ellipse((*tuple(wrist-ppu*5),*tuple(wrist+ppu*5)),fill=255)
    pen.polygon([tuple(neck),tuple(heel),tuple(tip)],fill=255)
    pen.line([tuple(neck),tuple(tip)],fill=255,width=round(ppu*3.2))
    solid = Image.new("L",layer.size)
    solid.paste(clean.getchannel("A"), tuple(np.rint(-pixels(key["pivot"])-start).astype(int)))
    rgba = np.array(layer)
    rgba[:,:,3] = np.rint(rgba[:,:,3]*(1-np.asarray(keep)/255*np.asarray(solid)/255))
    return Image.fromarray(rgba),{"pivot":int_pair(-start),"pixels_per_world_unit":ppu}

def main():
    original = json.loads((ART/"motion.json").read_text())
    pair = json.loads(PAIR.read_text())
    live = pair["motion"]
    live["clock"] = original["clock"]
    loose = []
    trails = []
    for name,edges in EDGES.items():
        weapon = live["weapons"][name]
        src = original["weapons"][name]
        cel = crop(src)
        neck,tip,polygon = LOOSE[name]
        im,shift,move_tip = enlarge(cel,name,neck,tip,polygon)
        weapon["grip"] = int_pair(pixels(src["grip"])+shift)
        weapon["tip"] = int_pair(move_tip(src["tip"])+shift)
        loose.append((im,weapon))
        frames = []
        landmarks = []
        for i,(x,y,u,v) in enumerate(edges):
            key = live["actions"][name]["keys"][i]
            master = original["actions"][name]["keys"][i]
            cel = crop(master)
            im,shift,move_tip = enlarge(cel,name,(x,y),(u,v),MASKS[name][i] if name in MASKS else None)
            key["pivot"] = int_pair(pixels(master["pivot"])+shift)
            key["preview_ticks"] = master["preview_ticks"]
            if i == 4: key["travel_up"] = 0
            if name == "hatchet" and i in (2,3):
                key["pivot"][1] += round((8 if i == 2 else 28)*key["pixels_per_world_unit"])
            if i in (3,4):
                dims = pixels(cel.size)/100
                wrist = pixels(TURN_WRIST[name])*dims if i == 3 else pixels(src["contact_grip"])
                tip_source = pixels((u,v))*dims if i == 3 else pixels(src["contact_tip"])
                marks = [wrist,pixels((x,y))*dims,move_tip(pixels(HEEL[name][i-3])*dims),move_tip(tip_source),
                         pixels(CUFF[name][i-3])*dims]
                stage = (pixels(marks) + shift - pixels(key["pivot"])) / key["pixels_per_world_unit"]
                if i == 3 and key["preview_ticks"] > 1: stage[:,1] -= key.get("travel_up",0)
                landmarks.append(stage)
            if i == 4:
                trail, trail_key = sweep(name,*landmarks,key,im)
                live["actions"][name]["smear"] = trail_key
                trails.append((trail,trail_key))
            if i in (0,4):
                beat = "catch" if i == 0 else "contact"
                weapon[beat+"_grip"] = int_pair(pixels(src[beat+"_grip"])+shift)
                weapon[beat+"_tip"] = int_pair(move_tip(src[beat+"_tip"])+shift)
            frames.append((im,key))
        pack(name,frames,3)
    pack("implements",loose,2)
    pack("edge-trails",trails,2)
    PAIR.write_text(json.dumps(pair,indent=2,ensure_ascii=False)+"\n")

if __name__ == "__main__":
    main()
