"""Fit Hearth's one rigid polearm to registered body drawings, in source pixel space."""
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[1]
LENGTH = 222.0  # pitch units from ferrule to bill point
MODEL_SCALE = 4
AXIS = 88
HEAD_HEIGHT = 54  # pitch units from the bill point to the bottom of its socket
HEAD_SIDES = (-22, 32)  # rear bill and forward axe, relative to the shaft
MODEL_WIDTH = AXIS + HEAD_SIDES[1]*MODEL_SCALE
MODEL_HEIGHT = round(LENGTH * MODEL_SCALE)

# Points are (distance back from the tip, breadth toward the opponent in guard).
# Draw the two edges separately so their open throats survive the active smear.
EDGES = (
    [((12,-2),(17,-14),"#9d9291"),((17,-14),(26,-19),"#cec1ae"),
     ((26,-19),(31.5,-18.4),"#e1d8c8")],
    [((12,24.9),(22.5,29.3),"#c8b9a9"),((22.5,29.3),(34.0,26.0),"#e3d9c8"),
     ((34.0,26.0),(42.6,17.7),"#c8bcad")],
)


def sweep_bands():
    # The game uses the same model-space edge coordinates as the baked contacts.
    bands = [[0,0,8,0,"#b5a59b"],[8,0,36,0,"#78513e"],
             [36,0,76,0,"#654934"],[76,0,168,0,"#815438"],
             [168,0,176,0,"#655d60"],[176,0,177.5,0,"#bd9861"],
             [177.5,0,204,0,"#777376"],[204,0,222,0,"#d5c8ba"]]
    for edge in EDGES:
        for (a,side_a),(b,side_b),color in edge:
            bands.append([LENGTH-a,side_a,LENGTH-b,side_b,color])
    return bands


@lru_cache
def model():
    """Fit the painted billhook to the wood and ferrule from Stacked Hands."""
    src = Image.open(ROOT / "art/characters/hearth-and-alloy/idle/stacked-empty.webp").convert("RGBA")
    # Straighten the slight tilt before sampling. Every pose rotates this same image.
    factor = 8.855 / MODEL_SCALE
    def band(height, top, sy, half_width=None):
        shear = -34 / 1420
        patch = src.transform((116,height), Image.Transform.AFFINE,
            (factor, shear*sy, 752 - AXIS*factor + (top-17)*shear, 0,sy,top),
            Image.Resampling.BICUBIC)
        if half_width:
            alpha = np.array(patch.getchannel("A"))
            alpha[:,:AXIS-half_width] = alpha[:,AXIS+half_width+1:] = 0
            patch.putalpha(Image.fromarray(alpha))
        return patch
    result = Image.new("RGBA", (MODEL_WIDTH,MODEL_HEIGHT+1))
    head_h, cap_h = HEAD_HEIGHT*MODEL_SCALE, 36
    head = Image.open(ROOT / "art/characters/hearth-and-alloy/ground/billhook.webp").convert("RGBA")
    head = head.resize((result.width,head_h),Image.Resampling.LANCZOS)
    # The shaft seats a little way inside the open end of the metal socket.
    wood_top = head_h-4
    shaft_h = MODEL_HEIGHT+1-wood_top-cap_h
    result.paste(band(shaft_h,955,(1329-955)/shaft_h,13),(0,wood_top))
    result.alpha_composite(head)
    result.paste(band(cap_h,1359,(1437-1359)/cap_h,18), (0,MODEL_HEIGHT+1-cap_h))
    return result


@lru_cache
def resting_axis():
    """Angle the fallen pole so the visible axe edge rests on the pitch."""
    yy,xx = np.nonzero(np.asarray(model().getchannel("A"))[:HEAD_HEIGHT*MODEL_SCALE] > 128)
    station = LENGTH-yy/MODEL_SCALE
    breadth = (xx-AXIS)/MODEL_SCALE
    # The ferrule is already five units above the floor in the loss drawings.
    lean = max(0.0, float(np.max(np.arctan2(breadth,station)
               - np.arcsin(5.0/np.hypot(station,breadth)))))
    return np.array([np.cos(lean), -np.sin(lean)])


def render_pole(size, origin, tip, direction, scale):
    """Draw the registered model at uniform scale in a source-pixel viewport."""
    side = np.array([-direction[1],direction[0]])
    k = MODEL_SCALE/scale
    offset = origin-tip
    inverse = (k*side[0], k*side[1], AXIS+k*offset.dot(side),
               -k*direction[0], -k*direction[1], -k*offset.dot(direction))
    return model().transform(size,Image.Transform.AFFINE,inverse,Image.Resampling.BICUBIC)


# The planted ferrule fixes the world location. Tip x on the upright masters
# is the apex of the rightmost spear, the only ink on the first occupied row.
# Walk keys with a lifted ferrule also record its height above the baseline.
UPRIGHT = {
    "neutral": [(214,0),(212,0),(220,0),(223,0),(224,0),(216,0)],
    "walk": [(264,68),(257,0),(230,0),(231,0),(263,49),(248,0)],
    "retreat": [(296,4),(261,2),(215,1),(189,2),(167,0),(182,0)],
    "catch": [(180,0),(187,0),(271,0),(310,0),(294,0),(280,0),(266,0),(272,0)],
    "turn": [(191,2),(200,0),(172,0),(165,2)],
    "loss": [(184,0),(191,0)],
}

# Top pieces clipped to the pack are partly occluded. Fix the shaft at its
# mounting point, 104 units from the butt. The rest passes behind the pair.
MOUNTS = {
    "stride": [(145,104),(145,104),(161,105),(174,106),(160,107),(157,106)],
    "handoff": [(151,105),(261,106)],
}

# Pommel, spear tip, distance (pixels) back from the old tip to the shaft seam.
# Coordinates refer to the alpha-trimmed original; attack loads are already
# registered at their anatomical scale by the ground bake.
ATTACKS = {
    "slash": [((558,225),(1,30),215),((97,191),(838,188),440),
              ((55,199),(798,231),400),((56,202),(822,126),430)],
    "heavy": [((539,135),(1,34),230),((68,155),(755,213),366),
              ((32,162),(696,295),323),((30,207),(714,139),340)],
    "kick": [((415,126),(1,292),145),((535,183),(1,192),145),
             ((388,181),(1,214),143),((409,241),(1,67),152),
             ((544,285),(1,66),154),((399,243),(1,124),142)],
}
# The exposed blade at the back of each Kick crosses the pack. These polygons
# trace the old steel in trimmed drawing pixels; the leather underneath is
# restored only inside its silhouette.
KICK_HEAD = [
    [(0,294),(23,266),(28,239),(20,256),(26,226),(45,204),(72,193),(95,192),(78,208),(85,230),(111,225),(149,213),(154,231),(113,250),(69,268)],
    [(0,195),(30,185),(43,165),(63,153),(95,149),(79,162),(82,179),(123,179),(147,180),(147,201),(104,204),(81,205),(87,230),(111,251),(86,252),(58,244),(38,226),(34,205)],
    [(0,216),(31,201),(40,182),(55,166),(93,156),(83,170),(81,187),(124,188),(151,187),(152,204),(94,213),(87,222),(94,246),(110,258),(82,258),(56,243),(35,219)],
    [(0,66),(36,78),(51,69),(42,64),(30,64),(42,52),(72,43),(107,50),(122,64),(100,67),(86,85),(126,105),(150,116),(143,138),(99,122),(64,104),(53,117),(58,144),(73,165),(48,154),(34,135),(31,101)],
    [(0,66),(42,83),(50,73),(36,68),(26,67),(47,55),(78,49),(104,53),(121,67),(96,72),(84,89),(131,109),(157,119),(149,141),(95,117),(65,104),(52,127),(62,157),(72,170),(46,153),(29,131),(25,103)],
    [(0,123),(34,133),(48,122),(38,115),(26,113),(42,103),(64,96),(99,96),(115,109),(94,113),(82,133),(140,150),(151,153),(145,172),(90,155),(65,148),(54,164),(60,184),(72,202),(44,189),(29,165),(30,143)],
]
PACK_BACK = [[(55,185),(142,105),(157,226),(93,277)],[(68,150),(123,60),(160,220),(120,244)],
             [(75,151),(133,64),(155,214),(119,248)],[(84,60),(157,0),(163,134),(76,155),(60,135)],
             [(86,61),(146,4),(170,129),(79,166),(60,147)],[(93,92),(150,30),(165,150),(83,180),(65,161)]]


def apex(im):
    y,x = np.where(np.asarray(im.getchannel("A")) > 155)
    return np.array([np.median(x[y <= y.min()+2]), y.min()], dtype=float)


def remove_pole_offcuts(alpha, scale, corridor):
    """Discard isolated ink left by the old blade matte, before fitting the new pole.

    Work in world area so a fragment in a high-resolution guard receives the
    same treatment as one in the entrance. The separate apprentice and the
    original body silhouette each form their own large connected island.
    """
    labels, _ = ndimage.label(alpha > 16, structure=np.ones((3, 3), dtype=bool))
    areas = np.bincount(labels.ravel())
    remnants = (areas < 70 * scale**2)
    remnants &= np.isin(np.arange(len(areas)), np.unique(labels[corridor]))
    remnants[0] = False
    offcuts = remnants[labels]
    if offcuts.any():
        fringe = ndimage.binary_dilation(offcuts, iterations=2) & (alpha <= 16)
        alpha[offcuts | fringe] = 0
    return alpha


def fit(im, clip, index, scale, root=None):
    """Return registered image, original-origin offset, butt and tip in original pixels."""
    h,w = im.height,im.width
    dropped = clip == "loss" and index >= 2
    mounted = index < len(MOUNTS.get(clip, []))
    if dropped:
        # Shared stage mark through the body check, even after the master
        # occludes the pole or omits the prop entirely.
        butt = np.array([root-35*scale,h-1-5*scale])
        u = resting_axis()
        tip = butt + u*LENGTH*scale
        old_tip = None
    elif clip in ATTACKS:
        a,b,seam = ATTACKS[clip][index]
        butt,old_tip = np.array(a,dtype=float),np.array(b,dtype=float)
    else:
        old_tip = apex(im)
        if mounted:
            mount = np.array(MOUNTS[clip][index])
            u = old_tip - mount
            butt = mount - u/np.linalg.norm(u)*104*scale
        elif clip == "handoff":
            butt = np.array([(99,323),(216,489),(299,492),(367,451)][index-2], dtype=float)
        elif clip == "stacked":
            old_tip = np.array([752.,17.])
            butt = np.array([718.,1436.])
        else:
            x,lift = UPRIGHT[clip][index]
            butt = np.array([x,h-1-lift],dtype=float)
        seam = {"stride":100, "handoff":100, "stacked":432,
                "catch":100, "turn":98, "loss":90}.get(clip,135)
    if not dropped:
        u = old_tip-butt
        u /= np.linalg.norm(u)
        tip = butt + u * LENGTH * scale
    side = np.array([-u[1],u[0]])
    # The fallen pole faces along the floor with its hook turned upward.
    yy,xx = np.ogrid[:h,:w]
    alpha = np.array(im.getchannel("A"))
    corridor = np.zeros(alpha.shape, dtype=bool)
    if dropped:
        # Isolate the floor prop, preserving fingers and the apprentice in
        # front. Old pommel / shaft band / old blade polygon per drawing.
        ends = [(99,390,228),(115,412,181),(108,377,305),(69,270,305),(71,275,235)]
        if index < 7:
            lo,hi,y = ends[index-2]
            mask = (xx>=lo)&(xx<=hi)&(yy>=y-8)&(yy<=y+10)
            if index < 5:
                mask |= (xx>=hi-86)&(xx<=hi)&(yy>=y-39)&(yy<=y+1)
            # The floor shaft sits under the fingers. Retain skin above it.
            rgb = np.asarray(im).astype(float)
            skin = (rgb[:,:,0]>147)&(rgb[:,:,0]>rgb[:,:,1]*1.18)&(rgb[:,:,1]>rgb[:,:,2]*1.15)
            alpha[mask & ~skin] = 0
            corridor = ndimage.binary_dilation(mask, iterations=6)
    else:
        dist = (old_tip[0]-xx)*u[0]+(old_tip[1]-yy)*u[1]
        across = (xx-old_tip[0])*side[0]+(yy-old_tip[1])*side[1]
        corridor = (dist > -4*scale) & (dist < seam+18*scale) & (np.abs(across) < seam*.95)
        if clip == "kick":
            poly = Image.new("L",im.size)
            ImageDraw.Draw(poly).polygon(KICK_HEAD[index],fill=255)
            # Enclose the original head, including its fine antialiased ink.
            mask = ndimage.binary_dilation(np.asarray(poly)>0, iterations=3)
            mask |= (dist>=0)&(dist<seam)&(np.abs(across)<10)
            body = Image.new("L", im.size)
            ImageDraw.Draw(body).polygon(PACK_BACK[index],fill=255)
            interior = np.asarray(body)>0
            source = (alpha>160)&~mask&interior
            nearest = ndimage.distance_transform_edt(~source,return_distances=False,return_indices=True)
            pixels = np.array(im)
            patch = mask & interior
            pixels[patch] = pixels[nearest[0][patch],nearest[1][patch]]
            im = Image.fromarray(pixels)
            alpha[mask & ~interior] = 0
        elif clip in ATTACKS:
            mask = (dist < seam)&(np.abs(across)<85)
            alpha[mask] = 0
        else:
            # Follow only the connected spear and crescent above the seam.
            # Near the pack the hardware corridor narrows to the bare shaft.
            head = (dist < seam*.86)&(across > -seam*.70)&(across < seam*.19)
            neck = (dist<seam)&(np.abs(across)<seam*.123)
            mask = (alpha>0)&(head|neck)
            labels,_ = ndimage.label(mask)
            top = (dist<5)&(np.abs(across)<6)&(labels>0)
            alpha[np.isin(labels,np.unique(labels[top]))] = 0
    if clip == "handoff" and index == 4:
        original_head = [(325,0),(338,0),(337,51),(328,87),(326,106),(303,106),
                         (303,87),(289,88),(283,102),(264,102),(270,85),
                         (265,78),(252,78),(223,100),(225,70),(239,43),(294,40)]
        old_steel = Image.new("L", im.size)
        ImageDraw.Draw(old_steel).polygon(original_head, fill=255)
        alpha[np.asarray(old_steel) > 0] = 0
    body = im.copy()
    body.putalpha(Image.fromarray(remove_pole_offcuts(alpha, scale, corridor)))
    corners = [butt,tip]
    for station in (0,HEAD_HEIGHT):
        for breadth in HEAD_SIDES:
            corners.append(tip-u*station*scale+side*breadth*scale)
    low = np.floor(np.minimum([0,0],np.min(corners,axis=0)-2)).astype(int)
    high = np.ceil(np.maximum([w,h],np.max(corners,axis=0)+2)).astype(int)
    size = tuple(high-low)
    weapon = render_pole(size,low,tip,u,scale)
    weapon.alpha_composite(body,tuple(-low))
    return weapon, -low, butt, tip


def strike_box(butt, tip, scale, pommel):
    u = (tip-butt)/(LENGTH*scale)
    n = np.array([-u[1],u[0]])
    if pommel:
        vertices = [p+n*side*scale*3.3 for p in (butt,butt+u*8*scale) for side in (-1,1)]
    else:
        # Extend the existing steel envelope to the forward axe and the rear bill.
        # The shaft still has no strike box.
        landmarks = [(0,0),(23,5.25),(33,-18.25),(45.5,-13.75)]
        for edge in EDGES:
            landmarks.extend(segment[0] for segment in edge)
            landmarks.append(edge[-1][1])
        vertices = [tip+scale*(-u*length+n*width) for length,width in landmarks]
    return [*np.min(vertices,axis=0),*np.max(vertices,axis=0)]
