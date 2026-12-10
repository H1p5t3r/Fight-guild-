"""Register the six hit drawings against the planted rear boot and the empty rack."""
import json
import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "godot/assets/fighters/hearth"
DATA = ROOT / "godot/data"
SOURCE = ROOT / "art/characters/hearth-and-alloy/ground/hit-reactions.webp"
UNITS = 2.86
# Common pixels-per-drawing scale, including the low poses. Never fit by cel height.
SCALE = 0.80
# Rear boot outside edge, sole Y, fist, upper pack buckle, shaft tilt in degrees.
POSES = [
    (86,508,(376,165),(113,94),13),
    (593,506,(855,220),(556,137),21),
    (1080,506,(1382,220),(1181,86),6),
    (96,1011,(374,798),(158,653),6),
    (576,1011,(882,813),(659,666),13),
    (1098,1011,(1386,805),(1185,653),4),
]
# The guard has an unobscured head and a long straight grip above the gloves.
# Sample these at their game scale and keep the pole rigid from tip to ferrule.
def billhook():
    neutral = json.loads((DATA / "hearth_ground.json").read_text())["neutral"]["frames"][0]
    x,y,w,h = neutral["region"]
    src = Image.open(ART / "ground-neutral.webp").crop((x,y,x+w,y+h))
    weapon = Image.new("RGBA",(151,round(222*UNITS)))
    weapon.paste(src.crop((161,0,312,159)),(0,0))
    shaft = src.crop((209,161,224,256))
    for top in range(155,weapon.height-4,shaft.height):
        weapon.paste(shaft.crop((0,0,shaft.width,min(shaft.height,weapon.height-top))), (49,top))
    weapon.paste(src.crop((206,623,222,636)),(49,weapon.height-13))
    return weapon

def bake():
    master = Image.open(SOURCE).convert("RGBA")
    pole = billhook()
    clips = {}
    for row,name in enumerate(["hit-standing","hit-low"]):
        cells = []
        for col in range(3):
            rear,sole,fist,buckle,angle = POSES[row*3+col]
            # Frame the head, feet, fist and pack in the same floor coordinates as guard.
            left,top = col*512,row*540
            body = master.crop((left,top,left+512,540 if row==0 else 1024))
            body = body.resize((round(body.width*SCALE),round(body.height*SCALE)),Image.Resampling.LANCZOS)
            foot = (270,710)
            def point(x,y):
                return (round(foot[0]-148+(x-rear)*SCALE),round(foot[1]+(y-sole)*SCALE))
            cel = Image.new("RGBA",(700,740))
            hand = point(*fist)
            rad = math.radians(angle)
            # The fist is the hinge. The crutch lifts during standing recoil.
            grip = min(81*UNITS,(foot[1]-hand[1]-2)/math.cos(rad))
            tip = (hand[0]+(pole.height-grip)*math.sin(rad),hand[1]-(pole.height-grip)*math.cos(rad))
            cs,sn = math.cos(rad),math.sin(rad)
            inv=(cs,sn,57-cs*tip[0]-sn*tip[1],-sn,cs,sn*tip[0]-cs*tip[1])
            cel.alpha_composite(pole.transform(cel.size,Image.Transform.AFFINE,inv,Image.Resampling.BICUBIC))
            cel.alpha_composite(body,point(left,top))
            bounds = cel.getbbox()
            rack = point(*buckle)
            cells.append((cel.crop(bounds),{"pivot":[foot[0]-bounds[0],foot[1]-bounds[1]],
                        "rack":[round((rack[i]-foot[i])/UNITS,3) for i in range(2)]}))
        page=Image.new("RGBA",(sum(im.width+4 for im,_ in cells),max(im.height for im,_ in cells)+4))
        frames=[]
        x=2
        for im,frame in cells:
            page.paste(im,(x,2))
            frame["region"]=[x,2,im.width,im.height]
            frames.append(frame)
            x+=im.width+4
        page.save(ART / f"ground-{name}.webp",lossless=True,method=5)
        clips[name]={"units":UNITS,"frames":frames}
    (DATA/"hearth_reactions.json").write_text(json.dumps(clips,indent=2)+"\n")

if __name__=="__main__":
    bake()
