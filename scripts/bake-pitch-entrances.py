#!/usr/bin/env python3
"""Register pre-fight performances on the native 60 Hz presentation clock.

Requires Pillow, NumPy and SciPy. The default uses archived artwork.
Use --board-sources to register revised storyboard drawings.
"""
import argparse
import importlib.util
import json
import hashlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from guild_captain_entrances import captain_foley, paint_captain
from pitch_ball_and_shield import ball_and_shield_foley, paint_ball_and_shield
from storyboard_entrances import paint_board, smoke_bank, storyboard_foley

import numpy as np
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
        # A planted boot keeps identical pixels across packing positions.
        image.save(path,'WEBP',lossless=True,method=3,exact=True)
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
    index,name,board_source = job
    factor = STATURE[index]*UNIT/OLD[name]['height']
    pages = Pages(name)
    clips = {}
    def expose(label, sequence):
        start = len(pages.frames)
        for drawing, ticks in sequence:
            pages.expose(drawing, ticks)
        clips[label] = [start, len(pages.frames) - start]

    if name in ('hammer','tapper'):
        blocking = paint_captain(name,index,board_source,source_keys,guard,expose,register,
                                 ART,OUT,(ROOT_X,GROUND),CANVAS)
    elif name in ('smoke','fillet'):
        blocking = paint_board(name,index,board_source,source_keys,scaled,paste,guard,expose,
                               (ROOT_X,GROUND),STATURE[index]*UNIT)
    else:
        blocking = paint_ball_and_shield(name,index,board_source,source_keys,guard,expose,
                                         register,ART,(ROOT_X,GROUND),CANVAS)
    loop = json.loads((GAME/f'assets/fighters/pose-transitions/{index}.json').read_text())['idle']['stand']
    phases = [phase for phase,_ in loop['keys']]
    guards = [guard(index,phase,hover=False) for phase in phases]
    counts = np.diff(phases+[loop['period']]).tolist()
    blocking['guard_hover'] = loop.get('hover_height',0)*UNIT
    expose('guard',zip(guards,counts,strict=True))
    pages.flush()
    print(name, len(pages.frames),'ticks,', pages.page, 'pages',flush=True)
    for path in OUT.glob(f'{name}-[0-9][0-9].webp'):
        if int(path.stem.rsplit('-',1)[1])>=pages.page:
            path.unlink()
            path.with_suffix('.webp.import').unlink(missing_ok=True)
    return name, {'blocking':blocking,'pages':pages.page,'clips':clips,'frames':pages.frames,'source_scale':round(factor,6),
                 'rear_offset':round(CENTER[index]*factor,3)}


def bake_foley(fighters=NAMES):
    for name in fighters:
        if name in ('shark','anvil'):
            ball_and_shield_foley(name,OUT)
        elif name in ('hammer','tapper'):
            captain_foley(name,OUT)
        else:
            storyboard_foley(name,OUT)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--jobs',type=int,default=2)
    parser.add_argument('--board-sources','--sources',type=Path,help='Re-register source sheets for the storyboard entrances.')
    parser.add_argument('--fighters',nargs='+',choices=NAMES,default=list(NAMES))
    args=parser.parse_args()
    OUT.mkdir(exist_ok=True,parents=True)
    bake_foley(args.fighters)
    if 'smoke' in args.fighters: smoke_bank(ART,OUT,args.board_sources,register)
    manifest_path = GAME/'data/pitch_entrances.json'
    manifest = json.loads(manifest_path.read_text()) if manifest_path.is_file() else {'fps':60,'unit':UNIT,'fighters':{}}
    with ProcessPoolExecutor(max_workers=args.jobs) as pool:
        jobs = [(i,n,args.board_sources) for i,n in enumerate(NAMES) if n in args.fighters]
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
            if name=='anvil' and motion=='idle':
                # Fillet aims beside his boot. The tip of his lodged shield
                # occupies a separate island farther forward on the same floor.
                cols = cols[cols<px+int(info['blocking']['grip'][0])-10]
            if len(cols): edges.append(int(max(cols))-px)
        front_boot[name] = max(0,*edges)
    manifest['front_boot'] = front_boot
    manifest_path.write_text(json.dumps(manifest,separators=(',',':'))+'\n')
