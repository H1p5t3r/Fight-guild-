"""Register Hearth's grounded checks and supers and Alloy's capture contact cels."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

from hearth_polearm import strike_box, render_pole
from hearth_slash_passes import paper_matte, register, UNITS

# Points are in a 900-wide proof of the unaltered masters, local to each tile.
# Foot / pack socket / two grip pins / ferrule-to-first-pin distance / head box.
# A jump uses the virtual foot below the airborne pelvis, keeping body scale fixed.
STRIDE = [
    ("gather",(145,277),(148,76),(133,164),(176,164),91,(151,78,193,124)),
    ("step",(94,277),(128,79),(84,155),(45,147),82,(127,77,170,119)),
    ("coil",(137,277),(153,85),(85,162),(47,152),87,(152,83,196,128)),
    ("cut",(143,273),(151,70),(145,146),(253,145),89,(157,72,201,117)),
    ("through",(138,272),(159,79),(151,159),(247,167),89,(162,81,204,125)),
    ("withdraw",(138,273),(156,74),(141,160),(203,137),89,(155,74,200,118)),
]
CHECKS = [
    ("stand",(127,291),(157,73),(194,171),(194,152),67,(151,80,202,129)),
    ("jab",(105,291),(142,74),(127,174),(127,154),65,(137,79,184,126)),
    ("duck_jab",(103,291),(152,111),(129,193),(129,179),55,(147,116,198,164)),
    ("low_load",(128,264),(159,76),(170,170),(119,169),56,(161,82,209,128)),
    ("low_cut",(124,263),(159,91),(184,191),(251,197),60,(164,90,209,137)),
    ("low_through",(126,265),(154,92),(190,186),(239,210),83,(154,93,205,141)),
    ("rise_load",(128,274),(167,90),(155,183),(97,176),64,(167,96,212,145)),
    ("rise_cut",(126,274),(148,67),(137,154),(195,134),63,(147,71,193,119)),
    ("rise_through",(126,274),(142,50),(174,108),(213,75),66,(137,52,183,101)),
]
THORN = [
    ("brace",(140,277),(157,102),(131,192),(202,156),87,(158,101,202,146)),
    ("skewer",(137,277),(117,83),(153,128),(219,60),80,(116,68,162,115)),
    ("lift",(148,277),(135,78),(191,69),(218,40),100,(130,70,169,116)),
    ("lower",(137,273),(138,66),(153,137),(186,105),82,(137,70,183,116)),
    ("jump",(133,265),(134,23),(167,91),(181,65),160,(123,26,164,71)),
    ("tuck",(125,240),(62,79),(130,122),(129,105),82,(75,62,111,108)),
]
FISTS = {"jab":((226,130),(251,128)), "duck_jab":((221,189),(247,192))}
BLADE = {"cut","low_cut","rise_cut","skewer"}

def pack(poses, dest, scale, columns=3):
    width = max(im.width for _,im,_ in poses)+4
    height = max(im.height for _,im,_ in poses)+4
    page = Image.new("RGBA",(columns*width,((len(poses)+columns-1)//columns)*height))
    frames, names = [], {}
    for i,(name,im,frame) in enumerate(poses):
        x,y = i%columns*width+2,i//columns*height+2
        page.paste(im,(x,y))
        frame["region"] = [x,y,im.width,im.height]
        names[name]=i
        frames.append(frame)
    page.save(dest,lossless=True,exact=True,method=4)
    return {"units":scale,"names":names,"frames":frames}

def bake_ground(source, output):
    clips = {}
    for name,rows,specs,world_per_proof in [
        ("stride-cut",2,STRIDE,.565),("checks",3,CHECKS,.555),("thorn",2,THORN,.575),
    ]:
        poses=[]
        with Image.open(source/(name+".png")) as sheet:
            proof=sheet.width/900
            w,h = sheet.width//3, sheet.height//rows
            for i,spec in enumerate(specs):
                x,y = i%3*w,i//3*h
                cell = paper_matte(sheet.crop((x,y,x+w,y+h)))
                pose,im,frame = register(cell,spec,proof,proof/world_per_proof)
                if pose in BLADE:
                    butt,tip = np.asarray(frame["polearm"])
                    frame["strike"]=np.round(strike_box(butt,tip,1,False),3).tolist()
                if pose in FISTS:
                    wrist,end = (np.round((np.array(p)-spec[1])*world_per_proof,3) for p in FISTS[pose])
                    frame["glove"]=[wrist.tolist(),end.tolist()]
                    frame["strike"]=[wrist[0]-2,min(wrist[1],end[1])-5,end[0]+3,max(wrist[1],end[1])+5]
                    frame["hurt"].append([wrist[0]-13,wrist[1]-6,end[0]+1,end[1]+5])
                poses.append((pose,im,frame))
        clips[name]=pack(poses,output/("ground-"+name+".webp"),UNITS)
    return clips

def bake_drop(source,output):
    # Some boots and cloth tips cross the nominal grid. Extract by connected
    # silhouette before cropping, retaining their original coordinates.
    with Image.open(source/"izuna.png") as original:
        body=paper_matte(original)
        scale=original.width/900
    alpha=np.array(body.getchannel("A"))
    labels,n=ndimage.label(ndimage.binary_dilation(alpha>42,iterations=2))
    boxes=ndimage.find_objects(labels)
    poses={}
    anchors=[(157,147),(274,140),(46,28),(250,74),(220,81),(168,135),(151,170),(137,241),(178,245)]
    for idx,box in enumerate(boxes,1):
        if box is None:continue
        sy,sx=box
        if sx.stop-sx.start<100 or sy.stop-sy.start<100:continue
        cy,cx=ndimage.center_of_mass(alpha,labels,idx)
        col,row=int(cx/(300*scale)),int(cy/(300*scale))
        i=row*3+col
        if i in poses: raise ValueError(f"Duplicate figure {i}")
        part=body.crop((sx.start,sy.start,sx.stop,sy.stop))
        part.putalpha(Image.fromarray(np.where(labels[box]==idx,alpha[box],0).astype(np.uint8)))
        anchor=(np.array(anchors[i])+[col*300,row*300])*scale-[sx.start,sy.start]
        poses[i]=(str(i),part,{"pivot":anchor.round(3).tolist()})
    if len(poses)!=9:raise ValueError(f"Expected nine complete Alloy drawings, found {sorted(poses)}")
    result = pack([poses[i] for i in range(9)],output/"izuna.webp",scale/.51)
    # Keep the receiver's body and pole separate so the pole can fall before
    # the throw spins the victim. The pin is at the chest, in source pixels.
    with Image.open(source/"thorn.png") as master:
        w,h=master.width//3,master.height//2
        proof=master.width/900
        injured=paper_matte(master.crop((2*w,h,3*w,2*h)))
    bounds=injured.getbbox()
    pivot=np.array([118,120])*proof-bounds[:2]
    injured=injured.crop(bounds)
    scale=proof/.575
    result["receiver"]=pack([("hearth",injured,{"pivot":pivot.tolist()})],output/"izuna-receiver.webp",scale,1)
    result["receiver"]["outline"]=outline(injured,pivot,scale)
    import json
    base=output.parent
    anvil=json.loads((base/"manifest.json").read_text())["fighters"][0]["wall_reel"]
    key=anvil["frames"][2]
    x,y,w,h=key["region"]
    with Image.open(base/key.get("file",anvil["file"])) as im:
        received=im.convert("RGBA").crop((x,y,x+w,y+h))
    scale=key["body_height"]/150
    chest=np.array([170,177])
    result["anvil"]={"anchor":((chest-key["pivot"])/scale).round(3).tolist(),"outline":outline(received,chest,scale)}
    scale=UNITS
    center=np.array([116,33])*scale
    loose=render_pole((round(232*scale),round(68*scale)),np.zeros(2),center+[111*scale,0],np.array([1.,0.]),scale)
    result["pole"]=pack([("pole",loose,{"pivot":center.tolist()})],output/"izuna-pole.webp",scale,1)
    return result

def outline(cel, pivot, pixels_per_unit):
    y,x=np.nonzero(np.asarray(cel.getchannel("A"))>120)
    points=(np.column_stack([x,y])-pivot)/pixels_per_unit
    border=[]
    for theta in np.linspace(0,2*np.pi,24,endpoint=False):
        extreme=points[np.argmax(points[:,0]*np.cos(theta)+points[:,1]*np.sin(theta))].round(3).tolist()
        if extreme not in border: border.append(extreme)
    return border

def bake_portrait(source, output, name="skyhook"):
    with Image.open(source/(name+".png")) as master:
        # The paired cut-ins crop into each hood independently at match resolution.
        art = master.convert("RGB")
    art.save(output/(name+".webp"),quality=92,method=5)
    # Match the playable mirror's forge-cloth pigment mask on the printed art.
    rgb = np.asarray(art,dtype=float)/255
    red,green,blue = rgb.transpose(2,0,1)
    spread = red-np.minimum(green,blue)
    sat = spread/np.maximum(red,.001)
    hue = (green-blue)/np.maximum(spread*6,.001)
    def smooth(a,b,x):
        t=np.clip((x-a)/(b-a),0,1)
        return t*t*(3-2*t)
    mask=smooth(.79,.89,sat)*smooth(.036,.055,hue)*(1-smooth(.089,.115,hue))*smooth(.32,.58,red)
    cool=(np.array([.10,.32,.40])+red[...,None]*[.24,.40,.35])*red[...,None]
    alt=rgb+(cool-rgb)*mask[...,None]
    Image.fromarray(np.uint8(np.clip(alt*255,0,255))).save(output/(name+"-alt.webp"),quality=92,method=5)
