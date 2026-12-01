#!/usr/bin/env python3
"""Register pre-fight performances on the native 60 Hz presentation clock.

Requires Pillow, NumPy, SciPy and opencv-python-headless (4.12). The default
uses archived artwork. Use --board-sources to register revised storyboard
drawings, or --sources for the other fighters’ walk and listening sheets.
"""
import argparse
import importlib.util
import json
import hashlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from guild_captain_entrances import captain_foley, paint_captain
from project_sfx import RATE, layer, put, write_wav
from storyboard_entrances import paint_board, smoke_bank, storyboard_foley

import numpy as np
from scipy.interpolate import RBFInterpolator
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT/'art/character-intros/entrance-sheets'
GAME = ROOT/'godot'
OUT = GAME/'assets/entrances/pitch'
NAMES = ('anvil','hammer','smoke','tapper','shark','fillet')
OLD = json.loads((GAME/'data/entrance_art.json').read_text())
loader = importlib.util.spec_from_file_location('register', ROOT/'scripts/bake-character-entrances.py')
register = importlib.util.module_from_spec(loader)
loader.loader.exec_module(register)
# Pixels in these drawings per world unit. Each fighter has a single scale,
# including when they crouch. Their last drawing uses the actual gameplay pivot.
UNIT = 2
ROOT_X, GROUND = 285, 398
CANVAS = (600, 410)
STATURE = (172,154,153,160,154,147)
CENTER = (105,116,58,102,83,114)
FIRST = ((0,6,1,7,8,2,9,3), (0,6,1,7,8,2,9,3), (0,6,1,7,2,8,9,3,10,4,11,5),
         (0,6,1,7,2,3,8,9), (0,6,1,7,2,8,9,3), (0,6,7,1,8,2,9,3))
LAST = ((3,9,8,4,10,11,5), (3,9,4,10,11,5), (5,11,4,10,5),
        (9,8,3,10,4,11,5), (3,4,7,10,11,5), (3,9,8,1,10,4,11,5))
# Walking ink is centered on the actor, not whichever boot happens to be trailing.
BOB = (0,2,0,-2,1,-1)
HOLD = (3,3,5,9,3,3)


def source_keys(name, kind, source):
    if source:
        with Image.open(source/f'{name}-{kind}.png') as im:
            cells = register.grid(im.convert('RGBA'))
            level = 246 if (name,kind)==('smoke','hold') else 232
            cleaned = [register.trim(c,level) for c in cells]
        # Keep the final, matte-free drawings at their original resolution.
        width = max(c.width for c in cleaned)+8
        height = max(c.height for c in cleaned)+8
        sheet = Image.new('RGBA',(width*3,height*2))
        for i, c in enumerate(cleaned):
            sheet.paste(c,(i%3*width+(width-c.width)//2,i//3*height+height-c.height-4))
        sheet.save(ART/f'{name}-{kind}.webp',lossless=True,method=2,exact=True)
    else:
        with Image.open(ART/f'{name}-{kind}.webp') as sheet:
            width, height = sheet.width//3, sheet.height//2
            cleaned = []
            for i in range(6):
                left,top = i%3*width,i//3*height
                cel = sheet.crop((left,top,left+width,top+height))
                cleaned.append(cel.crop(cel.getchannel('A').getbbox()))
    return cleaned


def scaled(cel, scale):
    return cel.resize((round(cel.width*scale),round(cel.height*scale)),Image.Resampling.LANCZOS)


def paste(cel,x,y):
    canvas = Image.new('RGBA', CANVAS)
    canvas.alpha_composite(cel,(round(x),round(y)))
    return canvas


def original(index, name, factor):
    atlas = Image.open(GAME/f'assets/entrances/{name}.webp').convert('RGBA')
    images = []
    for k, record in enumerate(OLD[name]['cels']):
        x,y,w,h = record['region']
        px,py = record['pivot']
        cel = scaled(atlas.crop((x,y,x+w,y+h)),factor)
        img = paste(cel,ROOT_X-(px+CENTER[index])*factor,GROUND-py*factor)
        if name=='tapper' and k in (8,9):
            add_mug(img,factor,index)
        images.append(img)
    return images


def add_mug(image,factor,index):
    mug = Image.open(GAME/'assets/entrances/tankard.webp').convert('RGBA')
    mug = mug.resize((round(60*factor),round(63*factor)),Image.Resampling.LANCZOS)
    image.alpha_composite(mug,(round(ROOT_X+(265-CENTER[index])*factor),round(GROUND-128*factor)))


def guard(index, phase=0, hover=True):
    folder = GAME/'assets/fighters/pose-transitions'
    idle = json.loads((folder/f'{index}.json').read_text())
    loop = idle['idle']['stand']
    key = next(k for t,k in reversed(loop['keys']) if t<=phase)
    p,x,y,w,h,px,py = idle['frames'][key]
    img = Image.open(folder/f'{index}-{p}.webp').crop((x,y,x+w,y+h)).convert('RGBA')
    factor = UNIT/idle['scale']
    lift = (loop.get('hover_height',0) if hover else 0)*UNIT*(1-np.cos(phase/loop['period']*2*np.pi))*.5
    return paste(scaled(img,factor), ROOT_X-px*factor, GROUND-py*factor-lift)


def register_keys(index,name,source,olds,factor):
    anchor = olds[HOLD[index]].getchannel('A').getbbox()
    walk = source_keys(name,'walk',source)
    hold = source_keys(name,'hold',source)
    # Register the silhouettes in the same character space as the approved poses.
    # The listening drawings retain their planted boot. Foot positions can cross
    # in a stride, so use the torso center for the walk cycle.
    chosen = [[],[]]
    for group,cels in enumerate((walk,hold)):
        target = STATURE[index]*UNIT if group==0 else anchor[3]-anchor[1]
        ratio = target/np.median([im.height for im in cels])
        for i,im in enumerate(cels):
            c = scaled(im,ratio)
            a = np.array(c.getchannel('A'))
            if group==0:
                body = np.nonzero(a[round(c.height*.24):round(c.height*.52)]>190)[1]
                center = np.median(body) if len(body) else c.width/2
                image = paste(c,ROOT_X-center,GROUND-c.height-BOB[i])
            else:
                px,py = register.pivot(c)
                target_x = ROOT_X-CENTER[index]*factor
                if name=='smoke':
                    # Her drapery has no planted sole.
                    target_x = (anchor[0]+anchor[2])/2
                    px = c.width/2
                image = paste(c,target_x-px,anchor[3]-py-1)
                if name=='tapper': add_mug(image,factor,index)
            chosen[group].append(image)
    return chosen


def premultiply(image):
    rgba = np.array(image,dtype=np.uint8)
    alpha = rgba[:,:,3:4].astype(np.float32)/255
    rgba[:,:,:3] = np.rint(rgba[:,:,:3]*alpha)
    return rgba


def make_flow(image):
    # A neutral matte exposes both dark outline and bright costume to the tracker.
    import cv2
    return cv2.cvtColor(np.uint8(np.clip(image[:,:,:3].astype(float)+(255.-image[:,:,3:4])*.48,0,255)),cv2.COLOR_RGB2GRAY)


# The ordered marks are (left knee, left boot, right knee, right boot).
# These are percentages of the cleaned key, allowing crossed ankles to keep
# their identity through contact, passing, and up positions.
LEG_MARKS = {
    'anvil': [(23,72,10,94,68,73,90,94),(30,75,22,95,62,70,62,83),(29,78,21,98,67,53,65,76),(29,71,9,91,68,69,79,96),(26,76,13,80,55,72,48,95),(34,73,14,95,73,76,91,91)],
    'hammer':[(17,75,4,95,56,71,80,94),(28,72,9,81,51,72,44,96),(28,78,15,96,48,55,44,76),(27,73,10,92,47,70,64,95),(30,68,17,81,49,68,39,96),(29,73,12,97,66,73,84,90)],
    'smoke': [(40,77,27,88,70,71,91,94),(56,78,48,87,75,62,63,93),(47,78,26,95,74,48,71,77),(44,75,36,84,75,71,95,95),(55,79,45,90,76,61,55,95),(46,75,32,88,77,73,92,94)],
    'tapper':[(25,76,10,94,73,74,87,94),(37,78,34,96,66,69,66,82),(34,78,33,96,74,55,67,76),(26,75,9,93,66,72,79,95),(25,72,12,81,58,72,59,96),(34,73,12,95,73,75,91,91)],
    'shark': [(21,75,9,92,65,72,85,95),(40,73,22,81,61,72,57,95),(35,79,29,96,69,54,70,74),(33,73,14,89,68,71,82,96),(39,71,26,82,57,72,47,95),(32,73,15,96,71,76,90,89)],
    'fillet':[(25,74,10,92,68,70,90,94),(29,79,23,96,60,62,38,83),(30,77,24,96,68,52,62,75),(32,74,8,91,72,68,78,96),(30,77,19,96,64,56,68,80),(31,73,11,96,67,76,90,93)]
}


def gait_points(image,name,key):
    x,y,r,b = image.getchannel('A').getbbox()
    points = list(np.reshape(LEG_MARKS[name][key],(-1,2)))
    for depth in (.12,.30,.50,.60):
        alpha = np.asarray(image)[y+int((b-y)*depth),x:r,3]
        band = np.flatnonzero(alpha>170)
        for pct in (33,70):
            points.append((100*np.percentile(band,pct)/(r-x),100*depth))
    return np.array(points)*[(r-x)/100,(b-y)/100]+[x,y]


def guided_flow(a,b,pa,pb,grid,dis):
    import cv2
    h,w = a.shape
    border = np.array([(x,y) for x in (-9,w//2,w+9) for y in (-9,h+9)]+[(-9,h//2),(w+9,h//2)])
    start,end = np.vstack([pa,border]),np.vstack([pb,border])
    spline = RBFInterpolator(start,end-start,smoothing=3.0,kernel='thin_plate_spline')
    coarse = spline(grid[::6,::6].reshape(-1,2)).reshape(grid[::6,::6].shape).astype('float32')
    field = cv2.resize(coarse,((coarse.shape[1]-1)*6+1,(coarse.shape[0]-1)*6+1),interpolation=cv2.INTER_CUBIC)
    field = cv2.copyMakeBorder(field,0,max(0,h-field.shape[0]),0,max(0,w-field.shape[1]),cv2.BORDER_REPLICATE)[:h,:w]
    warped = cv2.remap(b,grid+field,None,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)
    residual = dis.calc(a,warped,None)
    return residual+cv2.remap(field,grid+residual,None,cv2.INTER_LINEAR,borderMode=cv2.BORDER_REPLICATE)


def sample_pairs(left,right,count,marks=None):
    """Resolve both directions, using the nearest surface at an occlusion.

    Work in premultiplied alpha so a traced blade or boot cannot acquire a dark
    fringe. A confidence mask chooses one contour across an uncovered area.
    """
    import cv2
    box = Image.fromarray(np.maximum(np.asarray(left)[:,:,3],np.asarray(right)[:,:,3])).getbbox()
    x,y,r,b = box
    box = (max(0,x-12),max(0,y-12),min(CANVAS[0],r+12),min(CANVAS[1],b+12))
    a,b = (premultiply(im.crop(box)) for im in (left,right))
    ga,gb = make_flow(a),make_flow(b)
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    dis.setFinestScale(0)
    yy,xx = np.mgrid[0:a.shape[0],0:a.shape[1]].astype(np.float32)
    grid = np.dstack((xx,yy))
    if marks is None:
        ab,ba = dis.calc(ga,gb,None),dis.calc(gb,ga,None)
    else:
        pa,pb = (points-np.array(box[:2]) for points in marks)
        ab,ba = guided_flow(ga,gb,pa,pb,grid,dis),guided_flow(gb,ga,pb,pa,grid,dis)
    def remap(im,coords):
        return cv2.remap(im,coords,None,cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT)
    yield left
    for tick in range(1,count):
        t = tick/count
        sa,sb = grid-t*ab, grid-(1-t)*ba
        sa,sb = grid-t*remap(ab,sa),grid-(1-t)*remap(ba,sb)
        wa,wb = remap(a,sa).astype(np.float32),remap(b,sb).astype(np.float32)
        delta = np.max(np.abs(wa-wb),axis=2,keepdims=True)
        # At a strong disocclusion switch between solid drawings without ghosting.
        slope = np.clip(delta/31.,1.,3.75)
        mix = np.clip(.5+(t-.5)*slope,0,1)
        merged = wa*(1-mix)+wb*mix
        merged[:,:,:3] *= 255/np.maximum(merged[:,:,3:4],1)
        # Preserve the opaque painted silhouette if independently tracked surfaces
        # disagree at an exposed edge. Smooth only the antialiased contour.
        if marks is not None:
            preferred = wa if t<.5 else wb
            incompatible = np.abs(wa[:,:,3]-wb[:,:,3])>65
            merged[:,:,3][incompatible] = preferred[:,:,3][incompatible]
            rgb = preferred[:,:,:3]*255/np.maximum(preferred[:,:,3:4],1)
            merged[:,:,:3][incompatible] = rgb[incompatible]
        merged[:,:,3] = np.where(merged[:,:,3]>7,merged[:,:,3],0)
        result = Image.new('RGBA',CANVAS)
        result.paste(Image.fromarray(np.uint8(np.clip(merged,0,255))),box[:2])
        yield result


class Pages:
    def __init__(self,name):
        self.name=name
        self.page=0
        self.frames=[]
        self.drawings={}
        self.reset()

    def reset(self):
        self.im=Image.new('RGBA',(1536,1536))
        self.x=self.y=self.row=self.bottom=2

    def flush(self):
        if self.bottom<=2: return
        image=self.im.crop((0,0,self.im.width,self.bottom+2))
        path = OUT/f'{self.name}-{self.page:02}.webp'
        if self.drawings:
            # Identical ink on a planted boot remains pixel-identical anywhere
            # on the sheet, independent of the neighbouring compression blocks.
            image.save(path,'WEBP',lossless=True,method=3,exact=True)
        else:
            image.save(path,'WEBP',quality=88,alpha_quality=95,method=2,exact=True)
        self.page+=1
        self.reset()

    def expose(self, image, ticks):
        # Repeated exposures refer to one region, including when a drawing
        # returns in a later clip. Do not resample between the illustrated poses.
        if ticks < 1:
            raise ValueError("An exposure must last at least one tick")
        key = hashlib.sha256(image.tobytes()).digest()
        if key not in self.drawings:
            self.append(image)
            self.drawings[key] = self.frames[-1]
            ticks -= 1
        self.frames.extend([self.drawings[key]] * ticks)

    def append(self,im):
        box=im.getchannel('A').getbbox()
        crop=im.crop(box)
        w,h=crop.size
        if self.x+w+2>self.im.width:
            self.x=2
            self.y+=self.row+3
            self.row=0
        if self.y+h+2>self.im.height: self.flush()
        self.im.paste(crop,(self.x,self.y))
        self.frames.append([self.page,self.x,self.y,w,h,ROOT_X-box[0],GROUND-box[1]])
        self.bottom=max(self.bottom,self.y+h)
        self.x+=w+3
        self.row=max(self.row,h)


def bake(job):
    index,name,source,board_source = job
    factor = STATURE[index]*UNIT/OLD[name]['height']
    pages = Pages(name)
    clips = {}
    def clip(label,keys,durations,end=False,landmarks=None):
        start=len(pages.frames)
        for k,(a,b,count) in enumerate(zip(keys,keys[1:],durations)):
            marks = landmarks[k:k+2] if landmarks is not None else None
            for frame in sample_pairs(a,b,count,marks): pages.append(frame)
        if end: pages.append(keys[-1])
        clips[label]=[start,len(pages.frames)-start]
    def expose(label, sequence):
        start = len(pages.frames)
        for drawing, ticks in sequence:
            pages.expose(drawing, ticks)
        clips[label] = [start, len(pages.frames) - start]

    blocking = None
    if name in ('hammer','tapper'):
        blocking = paint_captain(name,index,board_source,source_keys,guard,expose,register,
                                 ART,OUT,(ROOT_X,GROUND),CANVAS)
    elif name in ('smoke','fillet'):
        blocking = paint_board(name,index,board_source,source_keys,scaled,paste,guard,expose,
                               (ROOT_X,GROUND),STATURE[index]*UNIT)
    else:
        import cv2
        cv2.setNumThreads(1)
        olds = original(index,name,factor)
        walk,hold = register_keys(index,name,source,olds,factor)
        marks = [gait_points(im,name,i) for i,im in enumerate(walk)]
        clip('walk',walk+[walk[0]],[6]*6,landmarks=marks+[marks[0]])
        ritual = [olds[i] for i in FIRST[index]]
        clip('arrive',[walk[0]]+ritual+[hold[0]],[12]+[8]*(len(ritual)-1)+[12])
        clip('idle', [hold[0],hold[1],hold[2],hold[0]], [19,17,24])
        # A spoken accent always enters and leaves through the shared listening key.
        clip('speak',[hold[0],hold[3],hold[4],hold[5],hold[0]], [9,12,12,12])
        keys = [olds[i] for i in LAST[index]]
        clip('finish',[hold[0]]+keys+[guard(index)],[10]+[7]*(len(keys)-1)+[15],True)
    loop = json.loads((GAME/f'assets/fighters/pose-transitions/{index}.json').read_text())['idle']['stand']
    phases = [phase for phase,_ in loop['keys']]
    guards = [guard(index,phase,hover=blocking is None) for phase in phases]
    counts = np.diff(phases+[loop['period']]).tolist()
    if blocking is None:
        clip('guard',guards+[guards[0]],counts)
    else:
        # Keep the gameplay guard ink. Its small hover runs as stage translation.
        blocking['guard_hover'] = loop.get('hover_height',0)*UNIT
        expose('guard',zip(guards,counts,strict=True))
    pages.flush()
    print(name, len(pages.frames),'ticks,', pages.page, 'pages',flush=True)
    for path in OUT.glob(f'{name}-[0-9][0-9].webp'):
        if int(path.stem.rsplit('-',1)[1])>=pages.page:
            path.unlink()
            path.with_suffix('.webp.import').unlink(missing_ok=True)
    return name, {**({'blocking':blocking} if blocking is not None else {}),'pages':pages.page,'clips':clips,'frames':pages.frames,'source_scale':round(factor,6),
                 'rear_offset':round(CENTER[index]*factor,3)}


def bake_foley(fighters=NAMES):
    roster = json.loads((ROOT/'art/character-intros/options.json').read_text())
    # Original contact times and their newly animated contact ticks after arrival.
    contact = ((1.05,52), (1.15,60), (1.36,64), (1.17,52), (1.06,60), (1.11,60))
    split = (2.15,2.18,1.8,2.03,1.77,2.08)
    foot = ('iron','slab','wash','wood','sand','cloth')
    for i,(name,fighter,letter) in enumerate(zip(NAMES,roster,'CABABC')):
        if name not in fighters: continue
        if name in ('hammer','tapper'):
            captain_foley(name,OUT)
            continue
        if name in ('smoke','fillet'):
            storyboard_foley(name,OUT)
            continue
        option = next(record for record in fighter['options'] if record['letter']==letter)
        rng = np.random.default_rng(1807+i)
        enter = np.zeros(round(3.25*RATE))
        finish = np.zeros(round(1.4*RATE))
        for tick in (3,21,39,57):
            put(enter,layer(foot[i],.92+(tick%4)*.035,rng),tick/60,.16+.13*tick/60)
            if name!='smoke': put(enter,layer('grit',1.12,rng),(tick+1)/60,.085)
        for seconds,material,gain,speed in option['foley']:
            if seconds<split[i]:
                t = 72/60 + seconds*contact[i][1]/(60*contact[i][0])
                target = enter
            else:
                t = .13+(seconds-split[i])*.91
                target = finish
            put(target,layer(material,speed,rng),t,.73*gain)
        for target,suffix in ((enter,'in'),(finish,'out')):
            write_wav(OUT/f'{name}-{suffix}.wav',np.tanh(target)*.88)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sources',type=Path,help='Fresh transparent PNG sheets; also archive the cleaned keys.')
    parser.add_argument('--jobs',type=int,default=2)
    parser.add_argument('--board-sources',type=Path,help='Re-register source sheets for the storyboard entrances.')
    parser.add_argument('--fighters',nargs='+',choices=NAMES,default=list(NAMES))
    args=parser.parse_args()
    OUT.mkdir(exist_ok=True,parents=True)
    bake_foley(args.fighters)
    if 'smoke' in args.fighters: smoke_bank(ART,OUT,args.board_sources,register)
    manifest_path = GAME/'data/pitch_entrances.json'
    manifest = json.loads(manifest_path.read_text()) if manifest_path.is_file() else {'fps':60,'unit':UNIT,'fighters':{}}
    with ProcessPoolExecutor(max_workers=args.jobs) as pool:
        jobs = [(i,n,args.sources,args.board_sources) for i,n in enumerate(NAMES) if n in args.fighters]
        manifest['fighters'].update(dict(pool.map(bake,jobs)))
    # Clear the furthest forward boot at the landing mark, even if the rival hasn't entered.
    front_boot = {}
    for index,name in enumerate(NAMES):
        info = manifest['fighters'][name]
        edges = []
        for motion in ('idle','guard'):
            p,x,y,w,h,px,py = info['frames'][info['clips'][motion][0]]
            with Image.open(OUT/f'{name}-{p:02d}.webp') as page:
                alpha = np.array(page.crop((x,y,x+w,y+h)).getchannel('A'))
            cols = np.nonzero(alpha[max(0,h-19):,:]>176)[1]
            if len(cols): edges.append(int(max(cols))-px)
        front_boot[name] = max(0,*edges)
    manifest['front_boot'] = front_boot
    manifest_path.write_text(json.dumps(manifest,separators=(',',':'))+'\n')
