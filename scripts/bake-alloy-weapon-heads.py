"""Build Alloy's matched in-hand, flying and grounded implements from painted masters.

Coordinates for the four implements are on a 375 x 410 guide to forged-implements.
Actor sockets use percentages of the original, tightly cropped drawing. Work in
pitch units before packing so a new body drawing never changes the prop's size.
"""
import json
import math
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import label

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art/characters/hearth-and-alloy/acrobatics"
OUT = ROOT / "godot/assets/fighters/hearth"
PAIR = ROOT / "godot/data/hearth_pair.json"
UNIT = 4
NAMES = ["daggers", "scythe", "hatchet", "broadsword"]
# Full quadrant, grip, edge biting the floor, ferrule, outside corner of blade,
# grip-to-tip length and horizontal component of the seated pickup.
LIVERY = {
    "daggers": ((0,0,540,610),(93.5,147),(93.5,44),(93.5,130),(81,100),31.22,7.420),
    "scythe": ((600,0,1180,617),(294,150),(206.0,90),(294,22),(251,14),55.5,-15.80),
    "hatchet": ((0,660,586,1295),(107,352),(53.5,247),(107,263),(54,303),41.5,-10.07),
    "broadsword": ((622,620,1188,1311),(280,361),(280,201),(280,331),(270,224),64.95,-12.16),
}
# Weapon hand nearest the pommel, ferrule at the old guard, outer hand (when
# present) and outside extent of the removed original head. All cels face right.
SOCKETS = {
 "daggers":[(52.4,68.7,59.2,73),(47.7,56.4,54,60.8),(66,53,72.9,58),
            (35.6,61,39.5,65),(82.55,42.9,87,42.2),(82,43,86.4,46.5),(87,59,90.3,62.7)],
 "broadsword":[(38.4,45.4,34.4,39.3),(54,45,48.1,39.1),(45.4,31,39,25),
               (51,39,43.3,35.8),(59.3,43.1,67.1,39.8),(59.8,40.2,67.2,43.6),(57.6,49.5,64.8,48.1)],
 "hatchet":[(48.5,14.6,57,10.9),(53,13,59.7,9.7),(91.5,33.4,87.3,12.3),
            (72.4,59.2,69.3,69.8),(81.28,53.36,89.8,60.8),(80.0,65.9,89.9,68.5),(65,73,71.9,78.3)],
 "scythe":[(26.81,54.49,84.1,82.4),(37.4,41,84.2,19.4),(27.5,29.6,84.7,62.1),
           (43.3,67,83,44.3),(60.93,22.52,87.2,10.9),(54.9,33.5,85.0,15.0),(41.4,45.5,86.1,23.3)],
}
# The outlines are inside the transparent ground around the implement; leave
# the adjacent boot, hood, and far fingers in the original illustration.
HEADS = {
 "scythe":[[(80,82),(80,74),(80,53),(90,55),(100,65),(100,100),(90,100),(79,89)],
 [(80,18),(81,10),(70,0),(100,0),(100,31),(93,30),(83,22)],[(80,60),(86,56),(81,39),(100,42),(100,78),(84,76),(79,65)],
 [(78,42),(82,35),(72,27),(76,21),(100,23),(100,50),(91,50),(81,47)],
 [(82,10),(81,6),(73,2),(78,0),(100,0),(100,16),(90,13),(84,14)],
 [(81,15),(83,8),(72,3),(78,0),(100,0),(100,22),(90,18),(82,19)],
 [(82,23),(85,18),(73,7),(78,2),(100,3),(100,29),(89,25),(83,28)]],
 "hatchet":[[(55,10),(58,8),(48,0),(58,0),(68,2),(69,13),(66,16),(61,12),(55,15)],
 [(57,9),(59,6),(52,0),(63,0),(74,3),(75,14),(68,16),(62,10),(57,14)],
 [(85,12),(87,8),(81,0),(92,0),(99,4),(100,20),(92,22),(89,16),(85,17)],
 [(66,69),(70,68),(79,63),(85,66),(83,82),(76,86),(62,80),(61,73)],
 [(87,59),(90,56),(91,51),(100,54),(100,65),(96,72),(84,69),(84,64)],
 [(88,65),(90,65),(92,59),(100,63),(100,79),(96,85),(84,82),(83,75),(88,72)],
 [(69,75),(73,75),(79,71),(81,83),(80,97),(72,98),(65,91),(66,85),(71,83)]],
}
EDGE_END = {
 "daggers":[(73,81.4),(68.2,70.8),(88,66.7),(51,72.5),(98.4,41.1),(98.4,55.2),(98.7,72.5)],
 "broadsword":[(2,12.7),(.6,24),(1,8.5),(.6,29.8),(99.7,39.3),(98.4,50.6),(99.7,46.4)],
}
# Where the original shaft exits the outer glove and its butt emerges behind
# the lower glove, measured along the weapon axis from the registration socket.
FREE_SHAFT = {"scythe":[(.69,-.15),(.62,-.12),(.70,-.12),(.64,-.12),(.57,-.13),(.60,-.13),(.70,-.13)]}
# Existing new contact and recovery clocks remain gameplay-authored. Shorts
# rotate around the load-bearing palm; the hatchet descends into a deep landing.
BREAKDOWN = {
 "daggers": ((0,0,649,606),(148,100),(180,99),(157,185),4.3),
 "scythe": ((649,0,1298,606),(319,105),(352,102),(244,183),4.65),
 "hatchet": ((0,606,649,1212),(169,225),(198,208),(171,225),4.75),
 "broadsword": ((649,606,1298,1212),(335,282),(356,287),(411,397),4.38),
}
# Desired position (in pitch units) of the reference palm, boot or catch wrist.
BREAK_PINS = {"daggers":(1,-1),"scythe":(-16,-12),"hatchet":(33,-138),"broadsword":(19,-5)}
CUFF = {"daggers":(73,45.5),"scythe":(54,31.7),"hatchet":(73,45.8),"broadsword":(52.5,48.6)}

def v(value):
    return np.asarray(value,dtype=float)

def ints(value):
    return np.rint(value).astype(int).tolist()

def unit(a):
    return a/np.linalg.norm(a)

def rot(angle):
    c,s=math.cos(angle),math.sin(angle)
    return np.array([[c,-s],[s,c]])

def heading(a):
    return math.atan2(a[1],a[0])

@lru_cache(maxsize=24)
def sheet(name):
    return Image.open(ART/name).convert("RGBA")

def master(key):
    x,y,w,h=key["region"]
    return sheet(key["file"]).crop((x,y,x+w,y+h))

def pack(name, entries, columns):
    w=max(im.width for im,_ in entries)+4
    h=max(im.height for im,_ in entries)+4
    page=Image.new("RGBA",(w*columns,h*math.ceil(len(entries)/columns)))
    for i,(im,key) in enumerate(entries):
        x,y=i%columns*w+2,i//columns*h+2
        page.paste(im,(x,y)); key.update(file=name+".webp",region=[x,y,*im.size])
    page.save(OUT/(name+".webp"),lossless=True,exact=True,method=4)

def implement(name):
    region,g,t,neck,heel,length,plant_x=LIVERY[name]
    src=sheet("forged-implements.webp")
    im=src.crop(region)
    box=im.getbbox()
    im=im.crop(box)
    shift=v(region[:2])+v(box[:2])
    marks=v([g,t,neck,heel])*v(src.size)/[375,410]-shift
    # Publish point-down, shared by catch, strike, flight, discard and pickup.
    marks=v(im.size)-1-marks
    im=im.transpose(Image.Transpose.ROTATE_180)
    if name=="hatchet":
        # The edge leads the overhead. The short hammer poll trails the wrist.
        im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        marks[:,0]=im.width-1-marks[:,0]
    ppu=np.linalg.norm(marks[1]-marks[0])/length
    scale=UNIT/ppu
    size=tuple(ints(v(im.size)*scale))
    im=im.resize(size, Image.Resampling.LANCZOS)
    g,t,n,h=v([ints(p*scale) for p in marks])
    vec=(t-g)/UNIT
    plant_angle=math.acos(plant_x/np.linalg.norm(vec))-heading(vec)
    return {"im":im,"grip":g,"tip":t,"neck":n,"heel":h,"plant_angle":plant_angle}

def pack_stock(slots):
    """Crop the exposed metal and grips at the leather socket on the pack."""
    source=sheet("forged-implements.webp")
    ratio=v(source.size)/[375,410]
    sections={"dagger_a":(78,40,110,172),"dagger_b":(78,40,110,172),
              "hatchet":(46,239,141,301),"scythe":(199,2,304,101),"broadsword":(244,311,316,404)}
    atlas=Image.new("RGBA",(640,768))
    for name,k in slots.items():
        atlas_x,atlas_y,w,h=k["region"]
        x,y,xx,yy=sections[name]
        im=source.crop(tuple(ints(v([x,y,xx,yy])*np.tile(ratio,2))))
        if name=="scythe":
            # The shaft is in its sleeve; the whole crescent stays exposed.
            rgba=np.array(im)
            gy,gx=np.mgrid[:im.height,:im.width]
            rgba[(gx/ratio[0]+x>283) & (gy/ratio[1]+y>50),3]=0
            im=Image.fromarray(rgba)
        if name=="broadsword" or name.startswith("dagger"):
            im=im.transpose(Image.Transpose.ROTATE_180)
        im=im.rotate(-15,Image.Resampling.BICUBIC,expand=True)
        im=im.crop(im.getbbox())
        im.thumbnail((w,h),Image.Resampling.LANCZOS)
        atlas.paste(im,(atlas_x+(w-im.width)//2,atlas_y+h-im.height))
    atlas.save(OUT/"rack-slots.webp",lossless=True,exact=True,method=4)

def remove_old(name,i,cel,g,n):
    dims=v(cel.size)/100
    matte=Image.new("L",cel.size)
    pen=ImageDraw.Draw(matte)
    axis=unit(n-g)
    if name in HEADS:
        pen.polygon([tuple(v(p)*dims) for p in HEADS[name][i]],fill=255)
        start=.55 if name=="hatchet" else FREE_SHAFT[name][i][0]
        pen.line([tuple(g+(n-g)*start),tuple(n+axis*3)],fill=255,width=round((9 if name=="hatchet" else 12)*cel.width/540))
    else:
        tip=v(EDGE_END[name][i])*dims
        blade=unit(tip-n)
        cross=v([-blade[1],blade[0]])
        width=(.135 if name=="broadsword" else .16)*np.linalg.norm(tip-n)+3
        a=n-blade*3
        b=tip+blade*6
        pen.polygon([tuple(x) for x in (a+cross*width,b+cross*width,b-cross*width,a-cross*width)],fill=255)
        # The iron guard belongs to the prop. Keep the actual glove underneath.
        pen.line([tuple(n-cross*width*1.46),tuple(n+cross*width*1.46)],fill=255,width=max(6,round(cel.width*.022)))
        pen.line([tuple(g+(n-g)*.65),tuple(n)],fill=255,width=max(5,round(cel.width*.023)))
    rgba=np.array(cel)
    rgba[np.asarray(matte)>0,3]=0
    labels,count=label(rgba[:,:,3]>6)
    if count:
        sizes=np.bincount(labels.ravel())
        small=sizes<max(14,cel.width*.11)
        small[0]=False
        rgba[small[labels],3]=0
    return Image.fromarray(rgba)

def compose(body,root,actor_ppu,grip,direction,impl,edge_on=1.0,far_hand=None):
    """Rigid weapon under the illustrated fingers. Foreshorten only its depth turn."""
    g,t,n,h=[impl[k] for k in ("grip","tip","neck","heel")]
    # Local x is across the blade and local y is along the haft.
    axis=unit(n-g)
    lengthwise=np.outer(axis,axis)
    squeeze=np.eye(2)+(edge_on-1)*lengthwise
    orientation=rot(heading(direction)-heading(axis))
    matrix=orientation@squeeze*actor_ppu/UNIT
    def place(pt):
        return grip+matrix@(pt-g)
    im=impl["im"]
    corners=v([[0,0],[im.width,0],im.size,[0,im.height]])
    lo=np.floor(np.minimum(0,[place(p) for p in corners]).min(axis=0)).astype(int)-2
    hi=np.ceil(np.maximum(body.size,[place(p) for p in corners]).max(axis=0)).astype(int)+2
    size=tuple(hi-lo)
    inv=np.linalg.inv(matrix)
    affine=np.column_stack([inv,g+inv@(lo-grip)])
    prop=im.transform(size,Image.Transform.AFFINE,affine.flatten(),Image.Resampling.BICUBIC)
    # Run the prop through the same depth order in every pose. The coat is
    # behind the blade; the registered illustrated gloves are in front of it.
    actor=Image.new("RGBA",size)
    actor.alpha_composite(body,tuple(-lo))
    actor.alpha_composite(prop)
    hands=Image.new("L",size)
    pen=ImageDraw.Draw(hands)
    for point in [grip] if far_hand is None else [grip,far_hand]:
        center=point-lo
        pad=v([4.8,4.5])*actor_ppu
        pen.ellipse((*tuple(center-pad),*tuple(center+pad)),fill=255)
    near=Image.new("RGBA",size)
    near.alpha_composite(body,tuple(-lo))
    near.putalpha(Image.fromarray((np.asarray(near.getchannel("A"),dtype=float)*np.asarray(hands)/255).astype("uint8")))
    actor.alpha_composite(near)
    prop=actor
    box=prop.getbbox()
    prop=prop.crop(box)
    origin=lo+box[:2]
    sockets=v([grip,place(t),place(n),place(h)])
    world=(sockets-root)/actor_ppu
    key={"pivot":ints(root-origin),"pixels_per_world_unit":actor_ppu,
         "held_grip":np.round(world[0],3).tolist(),"held_tip":np.round(world[1],3).tolist()}
    return prop,key,world,sockets-origin

def trace(name,start,end,cuff):
    """Expose the final part of the actual swing; separate blade flats, edge, grip and cuff."""
    g0=start[0]; g1,tip,neck,heel=end
    delta=heading(neck-g1)-heading(start[2]-g0)
    delta=(delta+math.pi)%(2*math.pi)-math.pi
    # Mid travels in depth around the waist; a projected broadside replaces the foreshortened pass.
    mid={"daggers":(35,-30),"scythe":(43,-125),"hatchet":(50,-151),"broadsword":(41,-27)}[name]
    roll={"daggers":.51,"scythe":.28,"hatchet":-.26,"broadsword":.37}[name]
    material=[(0,2,.0,.23,(104,68,46),.55),(0,2,.24,.80,(142,90,57),.55),
              (0,2,.80,1.,(181,140,83),.78),(2,1,0,.34,(91,89,93),.83),
              (2,1,.35,.76,(140,143,148),1),(2,1,.77,1,(203,208,209),1),
              (1,3,0,.40,(229,222,201),.88),(4,0,.2,.57,(128,113,108),.37),(4,0,.62,1,(78,57,44),.56)]
    paths=[]
    for u in np.linspace(.16,1,24):
        grip=(1-u)**2*g0+2*(1-u)*u*v(mid)+u*u*g1
        radius=1.0 if name!="broadsword" else .33+.67*u
        angle=-delta*(1-u)+roll*4*u*(1-u)
        weapon=[grip+rot(angle)@(p-g1)*radius for p in (g1,tip,neck,heel)]
        paths.append(v(weapon+[grip+rot(-delta*(1-u)*.45)@(cuff-g1)]))
    all_pts=np.vstack(paths)
    low=np.floor(all_pts.min(axis=0)*UNIT)-2
    high=np.ceil(all_pts.max(axis=0)*UNIT)+2
    im=Image.new("RGBA",tuple((high-low).astype(int)))
    pen=ImageDraw.Draw(im)
    for near,far,a,b,color,opacity in material:
        for i,(old,new) in enumerate(zip(paths,paths[1:]),1):
            f=i/(len(paths)-1)
            # A tapered tail and small separations keep the weapon silhouette readable.
            k=a+(b-a)*(.76*(1-f)**2)
            poly=[(rig[near]+(rig[far]-rig[near])*z)*UNIT-low for rig,z in ((old,k),(old,b),(new,b),(new,k))]
            pen.polygon([tuple(p) for p in poly],fill=color+(round((12+140*f**.75)*opacity),))
    # The two bright contours are the travelling point and a bevel on this
    # particular head. Both narrow and expire before the solid leading edge.
    for a,b,tint,width in [(1,1,(236,225,206),1.15),(1,3,(176,179,182),.75)]:
        for i in range(5,len(paths)-2):
            u=i/(len(paths)-1)
            old,new=paths[i-1],paths[i]
            start=(old[a]*.57+old[b]*.43)*UNIT-low
            finish=(new[a]*.57+new[b]*.43)*UNIT-low
            pen.line([tuple(start),tuple(finish)],fill=tint+(round(40+130*u),),width=max(1,round(width*UNIT*u)))
    # Keep the solid leading hand and blade clear on the last inked exposure.
    mask=Image.new("L",im.size,255)
    pen=ImageDraw.Draw(mask)
    wrist,tip,neck,heel=(end*UNIT-low)
    pen.line([tuple(cuff*UNIT-low),tuple(wrist)],fill=0,width=round(4.6*UNIT))
    pen.ellipse((*tuple(wrist-4.5*UNIT),*tuple(wrist+4.5*UNIT)),fill=0)
    pen.line([tuple(wrist),tuple(neck)],fill=0,width=round(2.7*UNIT))
    pen.polygon([tuple(neck),tuple(tip),tuple(heel)],fill=0)
    im.putalpha(Image.fromarray((np.asarray(im.getchannel("A"),dtype=float)*np.asarray(mask)/255).astype("uint8")))
    return im,{"pivot":ints(-low),"pixels_per_world_unit":UNIT}

def main():
    original=json.loads((ART/"motion.json").read_text())
    pair=json.loads(PAIR.read_text())
    motion=pair["motion"]
    loose=[]; trails=[]
    brakes={
        "daggers": ((0,0,647,604),(217,106),(239,104),(156,190),(18,-3),4.48),
        "scythe": ((649,0,1297,605),(358,91),(415,43),(258,178),(-14,-27),4.55),
        "hatchet": ((0,607,648,1212),(192,354),(212,370),(172,406),(20,-9),4.35),
        "broadsword": ((648,607,1297,1212),(396,316),(420,317),(406,408),(30,-1),4.55),
    }
    for name in NAMES:
        action=motion["actions"][name]
        keys=action["keys"]
        item=motion["weapons"][name]
        impl=implement(name)
        item.update(grip=ints(impl["grip"]),tip=ints(impl["tip"]),pixels_per_world_unit=UNIT,plant_angle=round(impl["plant_angle"],6))
        # A broad axe head moves the center away from the handle. Register the
        # actual painted mass so even the off-axis implements tumble naturally.
        alpha = np.asarray(impl["im"].getchannel("A"), dtype=float)
        yy, xx = np.indices(alpha.shape)
        item["balance"] = [round(float(np.average(axis, weights=alpha)), 3) for axis in (xx, yy)]
        loose.append((impl["im"],item))
        rows=[]; rigs=[]
        for i,socket in enumerate(SOCKETS[name]):
            k=original["actions"][name]["keys"][i]
            cel=master(k)
            g,n=v(socket).reshape((2,2))*v(cel.size)/100
            actor_ppu=k["pixels_per_world_unit"]
            root=v(k["pivot"])
            if name=="hatchet":
                root+=v([(0,0),(0,0),(0,7),(0,-4),(0,0),(0,0),(0,0)][i])*actor_ppu
            # The load comes from the back leg and palm. Keep the tucked somersault
            # centered between takeoff and contact rather than jumping to screen left.
            if name=="scythe" and i in (4,5):
                root[1]-=(13 if i==4 else 6)*actor_ppu
            if name=="broadsword" and i==5: root[0]+=5*actor_ppu
            body=remove_old(name,i,cel,g,n)
            direction=n-g
            if name in EDGE_END:
                direction=v(EDGE_END[name][i])*v(cel.size)/100-n
            far_hand=g+(n-g)*.56 if name=="scythe" else None
            frame,reg,world,local=compose(body,root,actor_ppu,g,direction,impl,far_hand=far_hand)
            keys[i].update(reg)
            keys[i]["preview_ticks"]=k["preview_ticks"]
            keys[i]["travel_up"]=0 if i==4 else k.get("travel_up",0)
            rows.append((frame,keys[i]))
            rigs.append(world)
            if i in (0,4):
                beat="catch" if i==0 else "contact"
                item[beat+"_grip"]=np.round(local[0],3).tolist()
                item[beat+"_tip"]=np.round(local[1],3).tolist()
            if i==6:
                item["release_hand"]=np.round(world[0],3).tolist()
                item["release_angle"]=round(heading(world[1]-world[0])-heading(impl["tip"]-impl["grip"]),6)
        # Freshly drawn bridging pose; the hands and wrist come from the new master.
        reg,g,n,pin,ppu=BREAKDOWN[name]
        base=sheet("acrobat-breakdowns.webp")
        body=base.crop(reg)
        box=body.getbbox(); body=body.crop(box)
        coords=v([g,n,pin])*v(base.size)/[439,410]-v(reg[:2])-v(box[:2])
        g,n,pin=coords
        root=pin-v(BREAK_PINS[name])*ppu
        frame,key,bridging,_=compose(body,root,ppu,g,n-g,impl,.28 if name=="broadsword" else 1.0)
        action["pass"]=key
        rows.append((frame,key))
        reg,g,n,pin,world_pin,ppu=brakes[name]
        base=sheet("acrobat-landings.webp")
        body=base.crop(reg)
        box=body.getbbox(); body=body.crop(box)
        g,n,pin=v([g,n,pin])*v(base.size)/[460,430]-v(reg[:2])-v(box[:2])
        frame,key,rising,_=compose(body,pin-v(world_pin)*ppu,ppu,g,n-g,impl,far_hand=n if name=="scythe" else None)
        action["brake"]=key
        rows.append((frame,key))
        # Extra cels and smears share the existing four attack textures.
        pack(name,rows,3)
        k=original["actions"][name]["keys"][4]
        cuff=(v(CUFF[name])*v(k["region"][2:])/100-v(k["pivot"]))/k["pixels_per_world_unit"]
        start=bridging if name in ("hatchet","broadsword","daggers") else rising
        if name=="scythe": start=start-v([0,7])
        if name=="hatchet": start=start-v([0,4])
        trails.append(trace(name,start,rigs[4],cuff))
        action["smear"]=trails[-1][1]
    pack_stock(pair["idle"]["slots"])
    pack("implements",loose,2)
    pack("edge-trails",trails,2)
    PAIR.write_text(json.dumps(pair,ensure_ascii=False,indent=2)+"\n")

if __name__=="__main__":
    main()
