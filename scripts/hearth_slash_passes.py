"""Register Hearth's passing drawings to the shared combat polearm."""
import numpy as np
from PIL import Image, ImageDraw

from hearth_polearm import HEAD_SIDES, LENGTH, render_pole

# Landmarks in a 900-pixel-wide proof of each master. For each drawing the
# first fist is nearer the ferrule, the second nearer the blade. Grip station
# is the first fist's distance from the ferrule, in gameplay units.
# Foot root, upper pack socket, two fists, grip station, head bounds.
PASSES = [
    ("tip_back", (146,278),(84,57),(206,176),(177,127),58,(154,77,199,123)),
    ("draw_in", (161,278),(73,58),(165,165),(116,166),45,(137,78,189,124)),
    ("rear_shoulder", (161,278),(79,57),(150,118),(116,76),64,(144,77,194,128)),
    ("over_brow", (128,273),(79,48),(158,71),(205,42),44,(169,66,209,112)),
    ("brake", (121,272),(84,53),(202,167),(248,169),47,(162,85,208,133)),
    ("draw_up", (144,272),(80,50),(139,166),(201,140),48,(146,78,195,127)),
]
TURN = [
    ("coil", (149,282),(91,46),(188,171),(129,154),49,(155,76,203,125)),
    ("crown", (134,282),(89,46),(195,59),(188,34),96,(146,74,190,122)),
    ("brace", (143,282),(90,47),(160,158),(224,68),43,(153,76,200,126)),
]
CATCHES = [
    ("forward_shoulder", (146,282),(94,47),(193,67),(213,42),76,(168,69,212,124)),
    ("drive", (136,282),(91,46),(156,155),(206,137),46,(160,72,203,122)),
    ("settle", (136,282),(72,47),(147,157),(184,96),76,(141,73,180,122)),
]
UNITS = 3.0


def paper_matte(cell):
    """Lift the white paper and its antialias fringe off the dark ink."""
    rgb = np.asarray(cell.convert("RGB"),dtype=float)
    alpha = np.clip((252-rgb.min(axis=2))/30,0,1)
    straight = 255+(rgb-255)/np.maximum(alpha[:,:,None],1/255)
    return Image.fromarray(np.dstack((np.clip(straight,0,255),alpha*255)).astype(np.uint8))


def register(cell, spec, proof_scale, pixels_per_unit):
    name,foot,socket,near,far,station,head = spec
    resize = UNITS/pixels_per_unit
    cell = cell.resize(tuple(round(n*resize) for n in cell.size),Image.Resampling.LANCZOS)
    unit = proof_scale * resize
    foot,socket,near,far = (np.asarray(p)*unit for p in (foot,socket,near,far))
    direction = (far-near)/np.linalg.norm(far-near)
    side = np.array([-direction[1],direction[0]])
    butt = near-direction*station*UNITS
    tip = butt+direction*LENGTH*UNITS

    # Include the full steel and cap on both sides of the axis, even on
    # steep keys where they project above the source sheet.
    points = np.array([p+side*w*UNITS for p in (butt,tip) for w in HEAD_SIDES])
    low = np.floor(np.minimum([0,0],points.min(axis=0)-2)).astype(int)
    high = np.ceil(np.maximum(cell.size,points.max(axis=0)+2)).astype(int)
    size = tuple(high-low)
    pole = render_pole(size,low,tip,direction,UNITS)
    page = Image.new("RGBA",size)
    page.alpha_composite(cell,tuple(-low))
    page.alpha_composite(pole)
    # Lift the two inked fists and their wrapped grip over the rigid shaft.
    hold = Image.new("L",cell.size)
    ink = ImageDraw.Draw(hold)
    ink.line([tuple(near),tuple(far)], fill=255,width=round(12*unit))
    for hand in (near,far):
        extent = np.array([10.2,9.5])*unit
        ink.ellipse([tuple(hand-extent),tuple(hand+extent)],fill=255)
    hands = cell.copy()
    hands.putalpha(Image.fromarray(np.minimum(np.array(hold),np.array(cell.getchannel("A")))))
    page.alpha_composite(hands,tuple(-low))
    bounds = page.getbbox()
    # Retain a transparent pixel at the mathematical bill point.
    point_min = np.floor(np.minimum(tip,butt)-low).astype(int)
    point_max = np.ceil(np.maximum(tip,butt)-low).astype(int)+1
    bounds = (*np.minimum(bounds[:2],point_min),*np.maximum(bounds[2:],point_max))
    pivot = foot-low-bounds[:2]
    def world(point):
        return np.round((point-foot)/UNITS,3).tolist()
    # Leg and torso boxes follow this drawing; the two centerlines share
    # the same ankle and hip landmarks. No weapon pixels enter the head box.
    left,top,right,bottom = (np.array(head)*unit).reshape(4)
    hx,hy = world(np.array([left,top]))
    x2,y2 = world(np.array([right,bottom]))
    grip_x,grip_y = world(near)
    forward_x,forward_y = world(far)
    hurt = [[-41,-47,42,0],[-34,min(-88,grip_y,forward_y),max(23,grip_x,forward_x),-42],[hx,hy,x2,y2]]
    return name,page.crop(bounds),{"pivot":pivot.round(3).tolist(),"rack":world(socket),
        "polearm":[world(butt),world(tip)],"hurt":hurt}


def bake(source, output):
    sheets = [("slash-passes.png",2,3.0,PASSES),("slash-turn.png",1,4.4,TURN),
              ("slash-catches.png",1,4.4,CATCHES)]
    poses = []
    for filename,rows,pixels_per_unit,specs in sheets:
        with Image.open(source/filename) as sheet:
            w,h = sheet.width//3,sheet.height//rows
            for i,spec in enumerate(specs):
                x,y = i%3*w,i//3*h
                body = paper_matte(sheet.crop((x,y,x+w,y+h)))
                poses.append(register(body,spec,sheet.width/900,pixels_per_unit))
    w = max(c.width for _,c,_ in poses)+4
    h = max(c.height for _,c,_ in poses)+4
    atlas = Image.new("RGBA",(w*3,h*((len(poses)+2)//3)))
    frames = []
    names = {}
    for i,(name,cel,frame) in enumerate(poses):
        x,y = i%3*w+2,i//3*h+2
        atlas.paste(cel,(x,y))
        frame["region"] = [x,y,cel.width,cel.height]
        frames.append(frame)
        names[name] = i
    atlas.save(output/"ground-swing.webp", lossless=True,exact=True,method=4)
    return {"units":UNITS,"frames":frames,"names":names}
