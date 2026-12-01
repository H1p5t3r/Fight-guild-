#!/usr/bin/env python3
"""Register entrance cels on the planted foot, trim the painted layers and bake Foley.

The editable final cels and their pivots live together in the native atlases.
Re-register revised full-resolution RGBA sheets with --sheets.
"""
import argparse
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage, signal

from project_sfx import ROOT, write_wav

NAMES = ("anvil", "hammer", "smoke", "tapper", "shark", "fillet")
OUTPUT = ROOT / "godot/assets/entrances"
DATA = ROOT / "godot/data/entrance_art.json"
SLOT = 528


def open_sheet(folder, name):
    master = folder / (name + ".webp")
    return Image.open(master if master.is_file() else folder / (name + ".png"))


def grid(image, cols=3, rows=2):
    alpha = np.asarray(image.getchannel("A"))
    def cuts(projection, count):
        size = len(projection)
        cuts = [0]
        for index in range(1, count):
            middle = round(size * index / count)
            radius = round(size / count * .15)
            band = projection[middle-radius:middle+radius+1]
            candidates = np.flatnonzero(band == band.min()) + middle - radius
            cuts.append(min(candidates, key=lambda x: abs(x-middle)))
        return cuts + [size]
    solid = alpha > 216
    xs = cuts(solid.sum(axis=0), cols)
    ys = cuts(solid.sum(axis=1), rows)
    return [image.crop((xs[col], ys[row], xs[col+1], ys[row+1]))
            for row in range(rows) for col in range(cols)]


def trim(image, threshold=175):
    rgba = np.array(image)
    alpha = rgba[:, :, 3].astype(float)
    opaque = alpha >= threshold
    labels, count = ndimage.label(opaque)
    areas = np.bincount(labels.ravel(), minlength=count+1)
    areas[0] = 0
    solid = areas[labels] >= 24
    # Keep the antialiased outer ink, discard the generated atmospheric matte.
    distance = ndimage.distance_transform_edt(~solid)
    coverage = np.clip(1.75-distance, 0, 1)
    rgba[:,:,3] = np.where(solid, np.minimum(255, alpha * (255/250)),
                           np.minimum(alpha, (alpha / threshold)**2 * 255) * coverage).astype('uint8')
    result = Image.fromarray(rgba)
    bounds = result.getchannel("A").getbbox()
    if not bounds:
        raise ValueError("Empty animation cel")
    return result.crop(bounds)


def pivot(image):
    alpha = np.asarray(image.getchannel('A'))
    height, width = alpha.shape
    # The rear boot is on the left of each right-facing drawing. The near foot
    # may lift or slide; center-of-bounds registration would slide both boots.
    band = alpha[height-round(height*.12):height-round(height*.025)] > 205
    columns = band.sum(axis=0)
    runs, count = ndimage.label(columns > max(1, band.shape[0]*.21))
    boots = [np.flatnonzero(runs == i) for i in range(1,count+1)]
    boots = [run for run in boots if len(run) >= 9]
    x = float(np.average(boots[0], weights=columns[boots[0]])) if boots else width*.35
    return [round(x), height-1]


def save_webp(image, path):
    image.save(path, "WEBP", quality=94, alpha_quality=100, method=5, exact=True)


def bake_fighter(source, name):
    images = []
    for suffix in ('key', 'pass'):
        with open_sheet(source, f'{name}-{suffix}') as sheet:
            threshold = 242 if (name, suffix) in (('shark','key'), ('tapper','pass')) else 175
            images.extend(trim(cell, threshold) for cell in grid(sheet.convert('RGBA')))
    canvas = Image.new("RGBA", (SLOT*3,SLOT*4))
    info = []
    # Use one scale per sheet, retaining the changed body height in each drawing.
    main_height = np.median([cel.height for cel in images[:6]])
    pass_height = np.median([cel.height for cel in images[6:]])
    for i, image in enumerate(images):
        factor = 1.0 if i < 6 else main_height/pass_height
        if abs(factor-1) < .015:
            factor = 1.
        if factor != 1:
            image = image.resize((round(image.width*factor),round(image.height*factor)), Image.Resampling.LANCZOS)
        x, y = (i%3)*SLOT+2, (i//3)*SLOT+2
        if max(image.size) > SLOT-4:
            raise ValueError(f'Oversize cel {name} {i}: {image.size}')
        anchor = pivot(image)
        if name == 'smoke':
            solid = np.asarray(image.getchannel('A')) > 210
            rim = np.nonzero(solid[:max(3,round(image.height*.09))])[1]
            anchor = [round(float(np.median(rim)) - 52), 445]
        if name == 'tapper' and i in (8,9):
            # The detached mug in the passing drawings belongs on the crate.
            # Keep its own transparent layer and leave the hand free to lift.
            alpha = np.asarray(image.getchannel('A'))
            labels, count = ndimage.label(alpha > 100)
            areas = np.bincount(labels.ravel())
            component = sorted(range(1,count+1), key=lambda j:areas[j], reverse=True)[1]
            mug = ndimage.binary_dilation(labels == component,iterations=3)
            pixels = np.array(image)
            if i == 9:
                prop = pixels.copy()
                prop[:,:,3] *= mug
                prop = Image.fromarray(prop)
                save_webp(prop.crop(prop.getbbox()), OUTPUT/'tankard.webp')
            pixels[:,:,3][mug] = 0
            image = Image.fromarray(pixels)
        canvas.paste(image, (x,y))
        info.append({"region":[x,y,image.width,image.height], "pivot":anchor})
    save_webp(canvas, OUTPUT / f"{name}.webp")
    return {"height":int(main_height), "cels":info}


# The near eye fixes the reverse-angle camera while only the mouth and brows move.
EYES = dict(zip(NAMES, ((296,76), (352,65), (396,107), (355,104), (340,112), (336,154))))


def register_eye(first, cel, anchor):
    x,y=anchor
    def luma(image):
        return np.asarray(image.convert("L"), dtype=float)
    template=luma(first)[y-19:y+14, x-32:x+23]
    field=luma(cel)
    # Normalized cross-correlation on the brow patch. Keep the search away
    # from repeated costume motifs even when both expressions are turned.
    left,top=max(0,x-86),max(0,y-57)
    field=field[top:y+60,left:x+78]
    centered=template-template.mean()
    kernel=np.ones_like(template)
    sums=signal.correlate(field,kernel,mode="valid",method="fft")
    energy=signal.correlate(field*field,kernel,mode="valid",method="fft")-sums*sums/template.size
    match=signal.correlate(field,centered,mode="valid",method="fft")/np.sqrt(np.maximum(energy,1))
    dy,dx=np.unravel_index(np.argmax(match),match.shape)
    return [int(left+dx+32),int(top+dy+19)]


def bake_faces(source):
    manifest={}
    for name in NAMES:
        with open_sheet(source,f'{name}-face') as sheet:
            cels=[trim(cell,197) for cell in grid(sheet.convert('RGBA'))]
        atlas=Image.new("RGBA",(3*SLOT,2*SLOT))
        regions=[]
        eyes=[]
        for i,cel in enumerate(cels):
            x,y=i%3*SLOT+2,i//3*SLOT+2
            atlas.paste(cel,(x,y))
            regions.append([x,y,*cel.size])
            eyes.append(register_eye(cels[0],cel,EYES[name]))
        save_webp(atlas,OUTPUT/f'{name}-face.webp')
        manifest[name]={"height":round(np.median([cel.height for cel in cels])),"regions":regions,"eyes":eyes}
    (DATA.parent/'entrance_faces.json').write_text(json.dumps(manifest,indent=2)+'\n')


def bake_atmosphere(source):
    with open_sheet(source,'pitch-props') as sheet:
        for name,cell in zip(('ball','crate'),grid(sheet.convert('RGBA'),2,1)):
            image=trim(cell)
            image.thumbnail((420,325),Image.Resampling.LANCZOS)
            save_webp(image,OUTPUT/f'{name}.webp')
    with open_sheet(source,'listeners') as sheet:
        for name,cell in zip(NAMES,grid(sheet.convert('RGBA'))):
            image=trim(cell)
            save_webp(image,OUTPUT/f'{name}-shoulder.webp')
    fog=Image.new('RGBA',(3*320,2*160))
    with open_sheet(source,'pitch-fog') as sheet:
        for index,cell in enumerate(grid(sheet.convert('RGBA'))):
            box=cell.getchannel('A').point(lambda a:255 if a>25 else 0).getbbox()
            cell=cell.crop(box)
            cell.thumbnail((315,151),Image.Resampling.LANCZOS)
            fog.paste(cell,((index%3)*320+(320-cell.width)//2,(index//3)*160+156-cell.height))
    save_webp(fog,OUTPUT/'fog.webp')


def bake_foley():
    spec=importlib.util.spec_from_file_location("intro_options",Path(__file__).with_name("build-character-intro-options.py"))
    options=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(options)
    roster=json.loads((options.ART/'options.json').read_text())
    for name,choice,fighter in zip(NAMES,"CABABC",roster):
        option=next(item for item in fighter['options'] if item['letter']==choice)
        write_wav(OUTPUT/f'{name}.wav',options.intro_audio(fighter,option))


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sheets', type=Path, nargs='?', const=ROOT/'art/character-intros/entrance-sheets')
    parser.add_argument('--foley',action='store_true')
    args=parser.parse_args()
    OUTPUT.mkdir(exist_ok=True,parents=True)
    if args.sheets:
        art={name:bake_fighter(args.sheets,name) for name in NAMES}
        bake_atmosphere(args.sheets)
        bake_faces(args.sheets)
        DATA.write_text(json.dumps(art,indent=2)+'\n')
    if args.foley:
        bake_foley()
