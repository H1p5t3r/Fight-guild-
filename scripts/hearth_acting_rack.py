"""Separate the painted implements in Hearth's round-end drawings at their rack sockets.

The source backing is her approved empty leather rack. Only the implement
silhouettes change with stock. The shared forged weapon drawing supplies the exposed steel and grips.
All registration is in the trimmed source drawing, before the rigid pole is fitted.
"""
import json
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

SOURCE = Path(__file__).resolve().parents[1] / "art/characters/hearth-and-alloy/idle/stacked-empty.webp"
# Left point and crest of the scythe, its lower neck, the sword pommel and
# socket, then upper-left, upper-right and lower-left hardware on the leather.
MARKS = {
    "loss0": [(55, 91), (125, 60), (96, 104), (136, 57), (110, 107), (76, 105), (115, 113), (43, 184)],
    "loss1": [(68, 91), (134, 66), (105, 108), (150, 65), (122, 113), (86, 109), (127, 118), (52, 186)],
    "loss2": [(124, 20), (193, 12), (151, 52), (208, 23), (172, 55), (143, 44), (174, 64), (71, 115)],
    "catch0": [(32, 92), (93, 54), (73, 94), (109, 50), (91, 107), (54, 99), (96, 110), (19, 176)],
    "catch1": [(40, 108), (99, 76), (81, 119), (115, 68), (97, 133), (62, 129), (103, 141), (23, 203)],
    "catch2": [(130, 128), (202, 102), (173, 145), (215, 98), (188, 157), (157, 141), (202, 161), (107, 210)],
    "catch3": [(189, 104), (254, 79), (223, 114), (265, 82), (240, 124), (210, 113), (264, 126), (166, 189)],
    "catch4": [(161, 100), (222, 73), (197, 115), (235, 73), (213, 121), (175, 113), (225, 124), (143, 190)],
    "catch5": [(140, 81), (204, 60), (176, 100), (217, 60), (192, 105), (163, 101), (209, 110), (125, 187)],
    "catch6": [(122, 76), (181, 49), (154, 91), (192, 55), (168, 100), (142, 91), (186, 101), (104, 173)],
    "catch7": [(114, 77), (169, 45), (144, 88), (184, 48), (162, 97), (131, 87), (177, 100), (96, 173)],
    "turn0": [(71, 123), (147, 86), (115, 146), (164, 88), (137, 141), (104, 126), (151, 153), (62, 205)],
    "turn1": [(32, 125), (102, 75), (83, 122), (115, 63), (103, 121), (67, 122), (113, 133), (29, 209)],
    "turn2": [(26, 127), (85, 71), (73, 119), (97, 59), (85, 119), (62, 120), (114, 123), (30, 206)],
    "turn3": [(40, 134), (80, 73), (58, 121), (83, 65), (83, 119), (57, 130), (115, 130), (54, 211)],
}
REFERENCE = MARKS["catch0"]
# Positions around each exposed implement in the straight supported catch.
OUTLINES = {
    "scythe": [(29, 95), (34, 76), (48, 60), (62, 53), (80, 48), (89, 49), (96, 54), (96, 58), (86, 67), (82, 80), (80, 96), (72, 98), (63, 95), (64, 74), (53, 77), (43, 84), (34, 94)],
    "broadsword": [(80, 107), (84, 91), (91, 81), (96, 68), (98, 57), (99, 48), (105, 43), (113, 43), (119, 49), (119, 54), (114, 63), (107, 85), (110, 87), (104, 97), (102, 110), (93, 109)],
    "hatchet": [(21, 138), (22, 120), (26, 110), (31, 102), (35, 101), (41, 109), (51, 113), (61, 114), (64, 132), (53, 131), (45, 127), (40, 133), (33, 132), (31, 129), (25, 139)],
    "dagger_a": [(11, 191), (15, 173), (18, 167), (22, 150), (29, 147), (33, 149), (34, 155), (30, 161), (26, 171), (23, 183), (21, 189), (16, 198), (12, 204)],
    "dagger_b": [(30, 201), (31, 182), (36, 172), (39, 155), (44, 150), (51, 151), (53, 156), (52, 161), (47, 167), (44, 178), (42, 184), (38, 194)],
}
# The apprentice stands in front of the rack in the four middle catch poses.
# Keep his hood and gauntlets when a weapon behind him has been issued.
APPRENTICE = {
    "catch3": [(0, 0), (184, 0), (188, 80), (206, 101), (204, 130), (198, 143), (157, 158), (159, 188), (205, 197), (217, 209), (214, 270), (0, 270)],
    "catch4": [(0, 0), (140, 0), (148, 79), (171, 106), (163, 134), (140, 161), (113, 165), (117, 181), (162, 198), (166, 239), (0, 245)],
    "catch5": [(0, 0), (125, 0), (125, 73), (150, 93), (149, 119), (134, 147), (110, 159), (110, 174), (159, 192), (171, 215), (154, 235), (0, 240)],
    "catch6": [(0, 0), (109, 0), (111, 64), (131, 85), (125, 107), (109, 139), (93, 150), (91, 173), (141, 190), (147, 212), (130, 236), (0, 238)],
    "catch7": [(0, 0), (91, 0), (105, 63), (115, 81), (109, 105), (97, 134), (81, 149), (81, 179), (115, 197), (122, 213), (110, 238), (0, 239)],
}
BACK_VIEW = {
    "hatchet": [(67,160),(69,140),(78,133),(89,139),(108,141),(111,157),(91,154),(75,161)],
    "dagger_a": [(77,181),(88,180),(90,192),(88,216),(83,226),(77,214)],
    "dagger_b": [(100,183),(111,182),(112,195),(111,216),(106,226),(99,216)],
}


def affine(source, target):
    basis = np.column_stack([np.asarray(source), np.ones(3)])
    return np.linalg.solve(basis, np.asarray(target)).T


def sword_marks(points):
    pommel, socket = np.array(points[3:5])
    dx, dy = socket - pommel
    return [pommel, socket, pommel + (-dy, dx)]


@lru_cache(maxsize=1)
def empty_rack():
    with Image.open(SOURCE) as image:
        return image.convert("RGBA")


def clear_victory_matte(cel):
    """Remove paper connected to a silhouette or a hole between inked shapes."""
    pixels = np.array(cel)
    rgb = pixels[:, :, :3].astype(float)
    alpha = pixels[:, :, 3]
    inside = alpha > 8
    distance = ndimage.distance_transform_edt(np.pad(inside, 1))[1:-1, 1:-1]
    shade = rgb.min(axis=2)
    chroma = np.ptp(rgb, axis=2)
    paper = inside & (shade > 184) & (chroma < 26)
    seeds = paper & (distance <= 3.1) & (shade > 208)
    # A white paper pocket between the rack and shaft can be surrounded by ink.
    labels, count = ndimage.label(paper)
    cores = np.bincount(labels.ravel(), weights=(shade > 247).ravel(), minlength=count+1)
    holes = cores > 14
    holes[0] = False
    removed = ndimage.binary_propagation(seeds | holes[labels], mask=paper)
    pixels[removed, 3] = 0
    if removed.any():
        # Recover the subpixel ink on the inner side of the paper edge. Use
        # the adjacent drawing for its color and the white mix for coverage.
        halo = ndimage.binary_dilation(removed, iterations=2) & inside & ~removed
        halo &= (chroma < 38) & (shade > 115)
        solid = inside & ~removed & ~halo
        dist, nearest = ndimage.distance_transform_edt(~solid, return_indices=True)
        halo &= dist < 3.5
        ink = rgb[tuple(nearest)]
        coverage = np.clip((255-rgb.mean(axis=2)) / np.maximum(255-ink.mean(axis=2), 1), 0, 1)
        pixels[halo, :3] = ink[halo]
        pixels[halo, 3] = np.rint(alpha[halo] * coverage[halo])
    return Image.fromarray(pixels)


def arrival_dust(original, cleaned):
    """Keep the two painted dust puffs when Alloy lands beside the downed rival."""
    image = np.asarray(original)
    rgb = image[:, :, :3].astype(float)
    tone = rgb.mean(axis=2)
    lobes = Image.new("L",original.size)
    pen = ImageDraw.Draw(lobes)
    pen.polygon([(0,108),(59,112),(65,176),(130,198),(143,232),(0,232)],fill=255)
    pen.polygon([(318,72),(401,70),(401,232),(332,232),(321,202),(301,186),
                 (308,168),(294,163),(302,144),(317,132)],fill=255)
    cloud = (np.asarray(lobes)>0) & (np.ptp(rgb,axis=2)<31) & (tone>152) & (tone<239)
    # Cool the paper-lit puff to the stage's smoke palette. Below full alpha
    # the painted dust still reveals the planks around his planted gauntlet.
    ash = np.clip((tone-166)/64,0,1)[:,:,None]
    value = (1-ash)*np.array([87,78,86]) + ash*np.array([177,159,150])
    result = np.array(cleaned)
    result[cloud,:3] = np.rint(value[cloud])
    result[cloud,3] = np.rint(image[cloud,3] * .78)
    return Image.fromarray(result)


@lru_cache(maxsize=1)
def stocked_art():
    root=Path(__file__).resolve().parents[1]/"godot"
    slots=json.loads((root/"data/hearth_pair.json").read_text())["idle"]["slots"]
    with Image.open(root/"assets/fighters/hearth/rack-slots.webp") as atlas:
        frames={}
        for name,k in slots.items():
            x,y,w,h=k["region"]
            frames[name]=atlas.crop((x,y,x+w,y+h))
    return frames

def mounted(cel, weapon, projection, key):
    points=OUTLINES[weapon]
    matrix=projection
    if key=="turn3" and weapon in BACK_VIEW:
        points=BACK_VIEW[weapon]
        matrix=np.array([[1.,0.,0.],[0.,1.,0.]])
    low=np.floor(np.min(points,axis=0)).astype(int)
    high=np.ceil(np.max(points,axis=0)).astype(int)+1
    block=stocked_art()[weapon].resize(tuple(high-low),Image.Resampling.LANCZOS)
    inv=np.linalg.inv(matrix[:,:2])
    sample=np.column_stack([inv,-low-inv@matrix[:,2]])
    image=block.transform(cel.size,Image.Transform.AFFINE,sample.flatten(),Image.Resampling.BICUBIC)
    if key in APPRENTICE:
        alpha=image.getchannel("A")
        ImageDraw.Draw(alpha).polygon(APPRENTICE[key],fill=0)
        image.putalpha(alpha)
    return image

def separate(cel, name, index):
    key = f"{name}{index}"
    if key not in MARKS:
        return cel, {}
    marks = MARKS[key]
    leather = affine(REFERENCE[5:], marks[5:])
    # Three brass studs locate the real empty backing under the exposed gear.
    inverse = affine(marks[5:], [(250,433),(407,479),(114,747)])
    backing = empty_rack().transform(cel.size, Image.Transform.AFFINE,
                                      inverse.flatten(), Image.Resampling.BICUBIC)
    source = cel
    original = np.asarray(source)
    base = np.array(source)
    owner = np.zeros(base.shape[:2], dtype=np.uint8)
    transforms = {}
    for number, (weapon, polygon) in enumerate(OUTLINES.items(), 1):
        if key in ("catch3", "catch4", "catch5", "catch6") and weapon in ("dagger_a", "dagger_b", "hatchet"):
            continue
        transform = leather
        if weapon == "scythe":
            transform = affine(REFERENCE[:3], marks[:3])
        elif weapon == "broadsword":
            transform = affine(sword_marks(REFERENCE), sword_marks(marks))
        transforms[weapon] = transform
        vertices = np.asarray(polygon) @ transform[:, :2].T + transform[:, 2]
        mask = Image.new("L", cel.size)
        ImageDraw.Draw(mask).polygon([tuple(point) for point in vertices], fill=255)
        mask = mask.filter(ImageFilter.MaxFilter(15 if number <= 2 else 7))
        if key in APPRENTICE:
            ImageDraw.Draw(mask).polygon(APPRENTICE[key], fill=0)
        if key == "turn3" and weapon in BACK_VIEW:
            mask = Image.new("L", cel.size)
            ImageDraw.Draw(mask).polygon(BACK_VIEW[weapon], fill=255)
        area = (np.asarray(mask) > 0) & (original[:,:,3] > 0)
        owner[area] = number
    amended = np.asarray(backing)
    # Preserve the original coverage at a partially transparent ink edge. Keep
    # original paper and colored remnants out of the newly mounted silhouettes.
    base[owner != 0] = amended[owner != 0]
    base[(owner != 0) & (original[:,:,3] < 255), 3] = 0
    # Tiny detached slivers at the edges of a curved blade belong to that blade.
    labels, count = ndimage.label(base[:,:,3] > 16, structure=np.ones((3,3), bool))
    areas = np.bincount(labels.ravel(), minlength=count + 1)
    remnants = (areas < 105)[labels] & (labels != 0) & (owner == 0)
    if remnants.any():
        distance, nearest = ndimage.distance_transform_edt(owner == 0, return_indices=True)
        remnants &= distance < 13
        owner[remnants] = owner[nearest[0][remnants], nearest[1][remnants]]
        base[remnants, 3] = 0
    layers = {}
    for number, weapon in enumerate(OUTLINES, 1):
        if not (owner == number).any():
            continue
        layers[weapon] = mounted(cel,weapon,transforms[weapon],key)
    return Image.fromarray(base), layers
