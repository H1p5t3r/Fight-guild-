"""Tapper and Hammer's pitch performances, registered to the playable guards."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

from project_sfx import RATE, layer, put, write_wav
from storyboard_entrances import board_cells

# Rear sole (walking drawings use the belt x and contact floor y) in trimmed ink.
PEGS = {
    'stride': [(159,457),(158,457),(188,452),(156,458),(155,457),(162,455)],
    'swallow': [(65,465),(65,465),(57,465),(73,464),(122,464),(153,463)],
    'wipe': [(55,463),(55,462),(58,462),(66,461),(123,461),(140,464)],
    'unsling': [(127,470),(64,470),(55,472),(43,480),(38,478),(40,481)],
    'pivot': [(37,457),(30,454),(37,445),(35,455),(31,459),(28,465)],
    'spin': [(37,461),(37,460),(38,458),(35,462),(40,458),(30,470)],
    'drag': [(336,456),(331,459),(346,461),(327,459),(316,456),(333,459)],
    'park': [(194,459),(139,417),(88,433),(38,454),(35,452),(56,464)],
    'chalk': [(80,471),(85,471),(90,471),(85,471),(83,471),(85,471)],
    'bag': [(90,459),(77,459),(113,459),(101,459),(96,459),(78,459)],
    'brace': [(84,459),(39,445),(39,441),(39,435),(38,431),(33,433)],
    'lift': [(54,464),(38,460),(35,392),(37,464),(77,473),(106,476)],
    'heft': [(31,373),(33,408),(34,420),(37,446),(58,448),(97,461)],
}
# Source hand marks travel with the ink. The low (near) glove turns the rod.
GRIPS = {
    'spin': [(143,229),(200,216),(269,208),(236,188),(166,214),(156,216)],
    'pivot': [(156,207),(198,186),(315,153),(307,155),(156,219),(163,219)],
}
OFF_HAND = {'spin':[(287,121),(285,124),(264,118),(277,89),(279,96),(269,114)],
            'pivot':[(288,116),(291,124),(34,138),(26,141),(307,124),(263,115)]}

RESAMPLE = Image.Resampling.LANCZOS


class Drawing:
    def __init__(self, cell, peg, mark, scale, canvas):
        self.cell = cell
        self.scale = scale
        self.origin = np.rint(np.asarray(mark)-np.asarray(peg)*scale).astype(int)
        self.size = canvas
        self.ink = self.register(cell)

    def register(self, cel):
        w,h = np.rint(np.array(cel.size)*self.scale).astype(int)
        out = Image.new('RGBA', self.size)
        out.alpha_composite(cel.resize((w,h),RESAMPLE), tuple(self.origin))
        return out

    def point(self, mark):
        return self.origin + self.scale*np.asarray(mark)


def staff_master(source, art, register):
    file=art/'tapper-spinning-staff.webp'
    if source and (source/'prop-staff.png').exists():
        with Image.open(source/'prop-staff.png') as original:
            register.trim(original.convert('RGBA'),232).save(file,lossless=True,method=4)
    with Image.open(file) as ink:
        return ink.convert('RGBA')


def speech_drawings(pose, mouth):
    # Four replacement mouth cels on one registered head. The chin outline,
    # eye, teeth line above the opening, facial hair and both boots stay put.
    x,y,w,slope = mouth
    original = pose.cell
    neutral = pose.ink
    drawings = [neutral]
    for gap in (1.5,4.1,2.6):
        size=(w+6,14)
        local=Image.new('RGBA',(size[0]*4,size[1]*4))
        pen=ImageDraw.Draw(local)
        def polygon(vertices,fill):
            pen.polygon([(round(a*4),round(b*4)) for a,b in vertices],fill=fill)
        a,b=2,5
        end=b+slope
        polygon([(a,b+.5),(a+w*.38,b-1),(a+w,end),(a+w-1,end+gap*.75),
                 (a+w*.53,b+gap*.76),(a+w*.20,b+gap*.46)],(66,32,28,255))
        if gap>2:
            polygon([(a+w*.32,b-.3),(a+w-.5,end+.1),(a+w-2,end+1.2),(a+w*.54,b+.8)],
                    (194,152,117,255))
        edited=original.copy()
        edited.alpha_composite(local.resize(size,RESAMPLE),(x-a,y-b))
        edited.putalpha(original.getchannel('A'))
        drawings.append(pose.register(edited))
    return [(drawings[i],ticks) for i,ticks in ((0,5),(1,4),(2,5),(1,2),(0,6),
            (3,4),(1,3),(0,6),(1,3),(3,4),(1,3),(0,15))]


def wind_hold(pose, polygon):
    # The exposed scarf or coat tails have their own level. Keep the cloth's
    # attachment point and all silhouettes outside this cutout pinned.
    cel=pose.cell
    mask=Image.new('L',cel.size)
    ImageDraw.Draw(mask).polygon(polygon,fill=255)
    left,top,right,bottom=mask.getbbox()
    section=cel.crop((left,top,right,bottom))
    shape=np.asarray(mask.crop((left,top,right,bottom)))
    clean=cel.copy()
    clean.paste((0,0,0,0),(0,0),mask)
    frames=[pose.ink]
    for rise in (3,6,2):
        fresh=clean.copy()
        # Shift only loose ink to the left of the seam, with a soft curve from tip to seam.
        for col in range(section.width):
            phase=(1-col/max(1,section.width-1))**1.45
            strip=section.crop((col,0,col+1,section.height))
            pixels=np.array(strip)
            pixels[:,:,3]=np.minimum(pixels[:,:,3],shape[:,col:col+1])
            fresh.alpha_composite(Image.fromarray(pixels),(left+col,top-round(rise*phase)))
        frames.append(pose.register(fresh))
    return [(frames[i],t) for i,t in ((0,12),(1,11),(2,15),(3,12),(0,10))]


def rotated_prop(body, weapon, grip, angle, offset):
    # Place by grip point independently of the rotating image's bounding box.
    turn=np.deg2rad(angle)
    direction=np.array([np.cos(turn),np.sin(turn)])
    center=grip+direction*offset
    c,s=np.cos(turn),np.sin(turn)
    cx,cy=center
    # The authored staff is centrally symmetric; its wrapped shaft is on this axis.
    wx,wy=weapon.width*.5,weapon.height*.50
    matrix=(c,s,wx-c*cx-s*cy,-s,c,wy+s*cx-c*cy)
    ink=weapon.transform(body.size,Image.Transform.AFFINE,matrix,Image.Resampling.BICUBIC)
    return ink


def spin_frame(pose,weapon,group,index,angle,previous,catch,trail):
    grip=pose.point(GRIPS[group][index])
    off=pose.point(OFF_HAND[group][index])
    canvas=pose.ink.copy()
    if trail:
        # Each ribbon sweeps from the glove to the far crook. Ivory bindings,
        # brown collar and gold hook travel at different radii in front of the body.
        supersample=2
        arc=Image.new('RGBA',tuple(n*supersample for n in canvas.size))
        pen=ImageDraw.Draw(arc)
        for sign,tip in ((1,weapon.width*.5+17),(-1,weapon.width*.5-17)):
            for inner,outer,color in ((9,tip*.73,(225,201,159,182)),
                                      (tip*.73,tip*.84,(145,91,42,203)),
                                      (tip*.84,tip,(234,165,69,213)),
                                      (tip*.966,tip,(255,221,145,228))):
                points=[]
                for rim in (1,0):
                    for u in (np.linspace(0,1,14) if rim else np.linspace(1,0,14)):
                        theta=np.deg2rad(previous+(angle-previous)*u)
                        thickness=(.05+.95*u**.68)*(outer-inner)
                        r=sign*(outer-(0 if rim else thickness))
                        px=grip+np.array([np.cos(theta),np.sin(theta)])*r
                        points.append(tuple(px*supersample))
                pen.polygon(points,fill=color)
        canvas.alpha_composite(arc.resize(canvas.size,RESAMPLE))
    offset=float(np.interp(angle,[260,293,307,319],[17,10,4,1]))
    canvas.alpha_composite(rotated_prop(canvas,weapon,grip,angle,offset))
    # Existing knuckles go over the real shaft; the wrist and far elbow stay behind it.
    occlusion=Image.new('L',pose.cell.size)
    pen=ImageDraw.Draw(occlusion)
    for center in ([GRIPS[group][index],OFF_HAND[group][index]] if catch else [GRIPS[group][index]]):
        x,y=center
        pen.polygon([(x-12,y-8),(x-6,y-16),(x+7,y-15),(x+15,y-7),(x+13,y+7),
                     (x+5,y+12),(x-8,y+10),(x-14,y+3)],fill=255)
    glove=Image.new('RGBA',pose.cell.size)
    glove.paste(pose.cell,(0,0),occlusion.filter(ImageFilter.GaussianBlur(.7)))
    canvas.alpha_composite(pose.register(glove))
    return canvas


def retain_belt_vessel(donor, groups):
    # The small hanging vessel is a costume fastening in the actual gameplay
    # drawing. The much larger stein in his hand is the one he throws.
    outline=[(176,211),(184,210),(188,208),(197,208),(201,211),(204,214),(207,217),
             (205,224),(208,233),(211,243),(209,254),(206,267),(206,280),
             (203,287),(196,289),(181,287),(166,283),(156,279),(155,274),
             (158,261),(160,257),(163,251),(165,241),(164,237),(167,230),
             (173,226),(179,225),(179,222),(176,219)]
    mask=Image.new('L',donor.size)
    ImageDraw.Draw(mask).polygon(outline,fill=255)
    cut=Image.new('RGBA',donor.size)
    cut.paste(donor,(0,0),mask.filter(ImageFilter.GaussianBlur(.55)))
    box=(153,204,214,291)
    token=cut.crop(box)
    pins=[[(124,198),(121,198),(122,198),(126,195),(243,198),(249,199)],
          [(132,207),(129,207),(124,205),(150,209),(206,205),(252,207)],
          [(237,197),(175,197),(165,199),(156,219),(156,220),(173,222)]]
    for g,(poses,marks) in enumerate(zip(groups,pins,strict=True)):
        for i,(pose,(x,y)) in enumerate(zip(poses,marks,strict=True)):
            left,top=x-37,y
            layered=pose.cell.copy()
            layered.alpha_composite(token,(left,top))
            if g==2 and i>=3:
                # The newly drawn gripping hand and ivory shaft pass in front.
                rect=(left,top,left+token.width,top+token.height)
                front=pose.cell.crop(rect)
                rgb=np.array(front)
                keep=ndimage.binary_dilation((rgb[:,:,0]>133)&(rgb[:,:,1]>86),iterations=2)
                layered.paste(front,(left,top),Image.fromarray(keep.astype('uint8')*255))
            pose.cell=layered
            pose.ink=pose.register(layered)


def tapper_performance(group, guard, expose, out, staff):
    walk=group('stride')
    wipe=group('wipe')
    swallow=group('swallow')
    draw=group('unsling')
    spin=group('spin')
    pivot=group('pivot')
    retain_belt_vessel(pivot[2].cell,(wipe,swallow,draw))
    home=wipe[5]
    expose('walk',[(walk[i].ink,t) for _ in range(2) for i,t in ((2,7),(3,6),(4,5),(5,7),(0,6),(1,5))])
    # A retained belt vessel is separate from the large drinking stein in his hand.
    cel=swallow[5].cell.crop((0,144,73,231))
    mask=Image.new('L',cel.size)
    ImageDraw.Draw(mask).polygon([(0,55),(10,20),(21,9),(33,6),(52,8),(57,14),(57,21),
                                (52,32),(53,40),(53,54),(48,71),(44,84),(28,85),(6,80),(0,74)],fill=255)
    mug=Image.new('RGBA',cel.size)
    mug.paste(cel,(0,0),mask)
    # Only the handle's outside edge appears beyond the drinking hand. Complete
    # that small brass loop on the separate level as the fingers open.
    handle=Image.new('RGBA',cel.size)
    pen=ImageDraw.Draw(handle)
    pen.ellipse((35,23,70,62),fill=(52,33,23),outline=(39,24,17),width=2)
    pen.ellipse((38,25,68,59),fill=(171,119,60))
    pen.ellipse((42,29,63,55),fill=(0,0,0,0),outline=(83,53,31),width=2)
    handle.alpha_composite(mug)
    handle.save(out/'tapper-stein.webp',lossless=True,method=4)
    throw_hand=wipe[4].point((36,121))
    throw_center=throw_hand+[-15,3]
    held=wipe[4].ink.copy()
    drink=handle.resize((43,54),RESAMPLE)
    held.alpha_composite(drink,tuple(np.rint(throw_center-np.array(drink.size)/2).astype(int)))
    arrive=[(wipe[0].ink,9),(swallow[0].ink,5),(swallow[1].ink,4),(swallow[2].ink,6),
            (swallow[3].ink,5),(swallow[4].ink,3),(held,2)]
    release=sum(t for _,t in arrive)
    expose('arrive',arrive+[(wipe[4].ink,5),(home.ink,12)])
    expose('idle',wind_hold(home,[(62,292),(75,251),(128,208),(152,201),(150,212),(108,260)]))
    expose('speak',speech_drawings(home,(255,47,10,-2)))
    staff=staff.resize((303,round(303*staff.height/staff.width)),RESAMPLE)
    pre=[(home.ink,3),(draw[0].ink,2),(draw[1].ink,5),(draw[2].ink,6),(draw[3].ink,4),
         (draw[4].ink,4),(draw[5].ink,4)]
    # Unwrapped clockwise angles: check the sweep, accelerate through the front,
    # give each smear a clean exposure at the same angle, then close the high hand.
    phases=[
        ('spin',0,-72,2,False),('pivot',0,-79,2,False),('pivot',0,-70,1,False),
        ('spin',1,-53,2,False),('pivot',1,-30,1,True),('pivot',1,-30,1,False),
        ('spin',2,0,1,True),('spin',2,0,1,False),('pivot',2,35,1,True),
        ('pivot',2,35,1,False),('pivot',3,78,1,True),('pivot',3,78,1,False),
        ('pivot',3,117,1,True),('pivot',3,117,1,False),('spin',2,157,1,True),
        ('spin',2,157,1,False),('spin',3,193,1,True),('spin',3,193,1,False),
        ('pivot',4,229,1,True),('pivot',4,229,1,False),('spin',4,256,1,False),
        ('spin',4,277,2,False),('spin',5,293,2,False),('spin',5,307,2,False),
        ('spin',5,319,2,False)]
    final,quiet=list(pre),list(pre)
    previous=-72
    for batch,i,angle,t,smear in phases:
        p=(spin if batch=='spin' else pivot)[i]
        catch=angle>=307
        clean=spin_frame(p,staff,batch,i,angle,previous,catch,False)
        quiet.append((clean,t))
        final.append((spin_frame(p,staff,batch,i,angle,previous,catch,True) if smear else clean,t))
        previous=angle
    # On the catch itself, the second hand closes on the game's actual staff.
    guard_start=sum(t for _,t in final[:-1])
    expose('finish',final[:-1]+[(guard,12)])
    expose('finish_clean',quiet[:-1]+[(guard,12)])
    return {'release':release,'prop_size':[43,54],'launch':(throw_center-[285,398]).round(2).tolist(),
            'spin_start':sum(t for _,t in pre),'spin_angles':np.repeat([p[2] for p in phases],[p[3] for p in phases]).tolist(),
            'guard_start':guard_start}


def parked_layers(pose):
    # His first four reach drawings leave daylight between the front boot and
    # the maul. Split their original ink at that gap before pinning the prop.
    rgba=np.array(pose.ink)
    components,_=ndimage.label(rgba[:,:,3]>110)
    label=components[385,398]
    if label==0 or np.count_nonzero(components==label)>10000:
        raise ValueError("The parked maul must be separated from Hammer in this drawing")
    mask=ndimage.binary_dilation(components==label,iterations=2)
    body=rgba.copy()
    body[mask]=0
    level=np.zeros_like(rgba)
    level[mask]=rgba[mask]
    return Image.fromarray(body),Image.fromarray(level)


def gripping_pose(pose,maul):
    # Restore the same rigid maul beneath the articulated fingers. Use the
    # painted metal color to lift the old shaft without cutting out the gloves.
    rgba=np.array(pose.ink)
    y,x=np.indices(rgba.shape[:2])
    r,g,b=rgba[:,:,:3].astype(int).transpose(2,0,1)
    head=(y>=322)&(y<=398)&(abs(x-398)<np.interp(y,[322,335,345,358,379,398],[10,22,33,41,44,39]))
    steel=(r>=b-1)&(r-g<33)&(g-b<25)&(b>38)
    # Keep the complete hand/shaft contact drawing above the head. When he
    # leans across the haft his arms and face naturally occlude the pommel.
    mask=ndimage.binary_dilation(head&steel&(rgba[:,:,3]>70),iterations=2)
    body=rgba.copy()
    body[mask]=0
    result=Image.fromarray(body)
    result.alpha_composite(maul.crop((345,320,450,400)),(345,320))
    return result


def hammer_performance(group,guard,expose,out):
    drag,park,chalk,bag,lift,heft,brace=[group(k) for k in ('drag','park','chalk','bag','lift','heft','brace')]
    expose('walk',[(drag[i].ink,t) for _ in range(2) for i,t in enumerate((7,6,5,7,6,5))])
    # Keep the first reaching drawing's exact floor contact and shaft position
    # from the original touchdown through chalking, conversation and re-grip.
    floor=np.array([398,396])
    separated=[parked_layers(p) for p in brace[:4]]
    maul=separated[0][1]
    def planted(ink):
        frame=ink.copy()
        frame.alpha_composite(maul)
        return frame
    def park_all(sequence):
        return [(planted(ink),ticks) for ink,ticks in sequence]
    reaching=[planted(body) for body,_ in separated]+[gripping_pose(p,maul) for p in brace[4:]]
    pre=[(park[i].ink,t) for i,t in enumerate((7,5,5,5))]
    parked=sum(t for _,t in pre)
    pre += [(reaching[5],4),(reaching[4],2)]
    pre+=park_all([(park[5].ink,5),(chalk[0].ink,6),(chalk[1].ink,6),(chalk[2].ink,6),
                   (chalk[1].ink,3),(chalk[2].ink,4),(chalk[3].ink,6),(chalk[5].ink,9)])
    expose('arrive',pre)
    wind=[(12,119),(1,157),(2,89),(62,34),(128,14),(166,17),(157,30),(129,48),(84,77),(45,112)]
    expose('idle',park_all(wind_hold(chalk[5],wind)))
    expose('speak',park_all(speech_drawings(chalk[5],(250,44,12,-3))))
    # Take the airborne pouch out of the final held drawing. Both use the
    # exact same colored ink, scale, angle, and position on the release tick.
    grip=bag[2]
    cut=Image.new('L',grip.cell.size)
    ImageDraw.Draw(cut).polygon([(-2,146),(28,146),(34,148),(40,154),(47,158),
                                (54,160),(60,162),(61,199),(-2,199)],fill=255)
    pouch=Image.new('RGBA',grip.cell.size)
    pouch.paste(grip.cell,(0,0),cut)
    box=pouch.getbbox()
    pouch.crop(box).save(out/'hammer-bag.webp',lossless=True,method=4)
    empty=grip.cell.copy()
    empty.paste((0,0,0,0),(0,0),cut)
    center=grip.point(((box[0]+box[2])*.5,(box[1]+box[3])*.5))
    extent=(np.array(box[2:])-box[:2])*grip.scale
    throw=[(bag[0].ink,4),(bag[1].ink,5),(bag[2].ink,3),(grip.register(empty),3),
           (bag[3].ink,4),(bag[4].ink,5),(bag[5].ink,4)]
    expose('throw',park_all(throw))
    expose('empty_idle',park_all(wind_hold(bag[5],wind)))
    expose('empty_speak',park_all(speech_drawings(bag[5],(234,43,11,-3))))
    start=park_all([(bag[5].ink,4)])
    start+= [(ink,4) for ink in reaching]
    # Align the planted head to its scene point as he loads the haft and folds
    # at hips/knees. After the head tips, his supporting heel arrests the swing.
    start+= [(gripping_pose(lift[2],maul),4)]
    start+= [(gripping_pose(heft[0],maul),4)]+[(heft[i].ink,3) for i in (1,2,3)]
    start+= [(lift[3].ink,4),(heft[4].ink,3),(lift[4].ink,4),(heft[5].ink,3),(lift[5].ink,3)]
    guard_start=sum(t for _,t in start)
    expose('finish',start+[(guard,10)])
    return {'park':parked,'park_floor':(floor-[285,398]).tolist(),'chalk':45,
            'chalk_point':(chalk[2].point((250,132))-[285,398]).round(2).tolist(),
            'throw_release':sum(t for _,t in throw[:3]),'prop_size':extent.round(2).tolist(),'launch':(center-[285,398]).round(2).tolist(),
            'guard_start':guard_start}


def paint_captain(name,index,source,read,guard,expose,register,art,out,root,canvas):
    def group(kind):
        cells=board_cells(name,kind,source,read)
        tapper=name=='tapper'
        walk=kind in ('stride','drag')
        mark=np.array(root)+([0,0] if walk else ([-72,2] if tapper else [-68,-2]))
        pegs=PEGS[kind]
        scale=(.643 if tapper else .640)
        if kind=='stride': scale=.656
        if kind=='lift': scale=.626
        if kind=='spin': scale=.635
        drawings=[]
        for i,(cell,peg) in enumerate(zip(cells,pegs,strict=True)):
            dest=mark.copy()
            if kind=='spin' and i in (4,5):
                dest+=(-2,1) if i==4 else (-5,3)
            if kind=='brace':
                center=(359,356,374,369,363,335)[i]
                dest[0]=398-round((center-peg[0])*scale)
            if kind=='lift' and i<=2:
                center=(280,294,268)[i]
                dest[0]=398-round((center-peg[0])*scale)
            if kind=='heft' and i==0: dest[0]=398-round((301-peg[0])*scale)
            if kind=='heft' and i in (1,2,3): dest[0]+=(15,9,4)[i-1]
            drawings.append(Drawing(cell,peg,dest,scale,canvas))
        return drawings
    neutral=guard(index)
    if name=='tapper':
        block=tapper_performance(group,neutral,expose,out,staff_master(source,art,register))
    else:
        block=hammer_performance(group,neutral,expose,out)
    # Travel on the 60 Hz clock, with the boot loading at the beginning of
    # each half-stride; the two last passing drawings carry the body onto its mark.
    t=np.arange(73,dtype=float)
    distance=450 if name=='tapper' else 485
    u=t/18
    progress=(u-np.sin(2*np.pi*u)*.20/(2*np.pi))/4
    block['walk_root']=np.round((progress-1)*distance,2).tolist()
    return block


def captain_foley(name,out):
    rng=np.random.default_rng(2587 if name=='tapper' else 9152)
    def track(events,length,suffix):
        mix=np.zeros(round(length*RATE))
        for tick,material,gain,speed in events:
            put(mix,layer(material,speed,rng),tick/60,gain)
        write_wav(out/f'{name}-{suffix}.wav',np.tanh(mix)*.89)
    foot='wood' if name=='tapper' else 'slab'
    steps=[(t,foot,.28 if t<35 else .37,.87+.04*(i%2)) for i,t in enumerate((1,19,37,55,73))]
    if name=='tapper':
        track(steps+[(9,'wash',.11,1.35),(33,'glass',.14,.88),(61,'wash',.13,1.4),
              (88,'cloth',.3,.89),(101,'swish',.43,1.12),(107,'brass',.23,1.31),
              (143,'wood',.27,.92),(145,'brass',.20,1.18)],2.67,'in')
        track([(9,'hide',.30,.91),(15,'shaft',.24,.98),(20,'rope',.29,1.17),
               (35,'sweep',.49,.90),(40,'whip',.32,1.22),(47,'swish',.58,1.05),
               (55,'hide',.34,.97),(58,'shaft',.55,.96),(59,'brass',.27,1.17)],1.27,'out')
    else:
        scrape=[(t,'gravel',.14+.022*(i%3),.70+.04*(i%3)) for i,t in enumerate(range(0,82,7))]
        track(steps+scrape+[(82,'plate',.24,.76),(88,'sweep',.28,.69),(94,'slab',.83,.72),
              (94,'drum',.56,.76),(96,'grit',.39,.99),(112,'cloth',.24,1.05),
              (117,'sand',.34,1.33),(126,'cloth',.23,1.41),(128,'paper',.27,1.42)],2.59,'in')
        track([(9,'hide',.28,.81),(18,'iron',.37,.94),(24,'shaft',.32,.87),(32,'grit',.49,.82),
               (37,'plate',.42,.66),(45,'sweep',.40,.74),(49,'hide',.36,.88),(56,'iron',.21,.95)],1.37,'out')
        track([(0,'cloth',.29,1.16),(2,'paper',.18,1.18),(32,'sand',.17,.91)],.83,'toss')
