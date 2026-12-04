"""Acting keys, prop registration and sound cues for the two storyboard entrances."""
import numpy as np
from PIL import Image
from project_sfx import RATE, layer, put, write_wav

SMOKE = {'first_words': 12, 'dismiss': 18, 'clear': 35, 'lift': 38, 'aloft': 55}
FILLET = {'release': 54, 'stick': 64}

# Glove marks are percentages of each trimmed drawing. The angle is measured
# clockwise from stage-right. The same anatomical hand releases the steel.
HANDS = {
    'walk': [(78,51,67),(93,50,66),(94,39,61),(78,49,67),(94,49,65),(94,37,59)],
    'stride': [(82,41,66),(92,41,64),(74,40,62),(82,41,67),(89,40,65),(74,40,61)],
    'passing': [(79,41,66),(92,41,64),(79,40,62),(80,41,66),(90,41,64),(76,40,61)],
    'hone': [(77,29,-128),(73,33,-124),(76,27,-96),(85,23,-78),(87.5,20,-15),(88,24,16)],
    'hone-pass': [(80,45,57),(77,43,50),(77,25,-124),(71,26,-125),(73,25,-122),(75,25,-106)],
    'cast': [(73,31,-96),(58,23,-112),(81,23,-93),(86,21,-57),(89,20,-14),(95,25,15)],
}

# The support ankle changes identity at the two heel strikes. Pinning the
# illustrated ankle to a world point determines the movement of the body.
# (original contact, new load, original passing, new passing, original up, new reach).
PASS_ANKLES = {'smoke': (80,63,25,77,57,26), 'fillet': (76,46,14,76,46,14)}
LOAD_ANKLES = {'smoke': (79,68,26,79,40,27), 'fillet': (79,44,13,79,22,14)}
OLD_ANKLES = {'smoke': (67,39,-31,78,26,-58), 'fillet': (65,-5,-61,66,-5,-67)}
TRAIL_ANKLES = {'smoke': (-107,-96), 'fillet': (-76,-85)}


def board_cells(name, group, source, read):
    kind = group+'-board'
    update = source if source and (source/f'{name}-{kind}.png').is_file() else None
    return read(name,kind,update)


def talking_mouths(name, cells):
    # Marks on the original full-resolution paintings: lip corner on the
    # listening head, donor mouth corner, and local width/height registration.
    # Keep the ink of the eye, nose, chin and hood on the listening drawing.
    from PIL import ImageFilter
    base = cells[0]
    if name == 'smoke':
        corner, box, tilt = (149,49.5), (139,45,151,55), -.06
        marks = [(3,162,47.5,1.20,1.40),(4,160.5,49,1.18,1.05),(3,162,47.5,1.18,.93)]
    else:
        corner, box, tilt = (171,70.5), (161,66,174,77), .27
        marks = [(3,169,60.5,1.30,2.70),(3,169,60.5,1.22,1.22),(3,169,60.5,1.24,1.75)]
    l,t,r,b = box
    # Feather inside the cheek. Preserve the profile contour and source alpha
    # even where the drawing behind the open mouth has a different jaw angle.
    neutral = base.crop(box)
    skin = neutral.convert('RGB')
    xx,yy = np.meshgrid(np.arange(l,r),np.arange(t,b))
    mask = np.clip(np.minimum.reduce([xx-l,r-1-xx,yy-t,b-1-yy])/1.5,0,1)
    inside = np.array(base.getchannel('A').filter(ImageFilter.MinFilter(3)).crop(box))
    cx,cy = corner
    mouths = []
    for key,lip_x,lip_y,sx,sy in marks:
        warp = (sx,0,lip_x+(l-cx)*sx,-tilt*sy,sy,lip_y+(t-cy-(l-cx)*tilt)*sy)
        paint = cells[key].transform((r-l,b-t),Image.Transform.AFFINE,warp,Image.Resampling.BICUBIC)
        coverage = mask*inside
        if name == 'fillet':
            # Her open-mouth drawing tilts the chin upward. Stop at the lower
            # lip so compressing a vowel cannot sample a second jaw line.
            donor_y = lip_y+(yy-cy-(xx-cx)*tilt)*sy
            coverage = coverage*np.clip(70-donor_y,0,1)
        layer = Image.composite(paint.convert('RGB'),skin,
                                Image.fromarray(np.uint8(coverage))).convert('RGBA')
        layer.putalpha(neutral.getchannel('A'))
        drawing = base.copy()
        drawing.paste(layer,(l,t))
        mouths.append(drawing)
    return mouths


def body_keys(name, group, source, read, resize, paste, root, stature):
    cells = board_cells(name,group,source,read)
    # Keep the illustrated scale consistent within each row of the gait.
    if group in ('walk','stride','passing','plant'):
        heights = [np.median([im.height for im in cells[r:r+3]]) for r in (0,3) for _ in range(3)]
    else:
        heights = [np.median([im.height for im in cells])]*6
    if group in ('ground','hold'):
        cells[3:] = talking_mouths(name,cells)
    drawings,grips,placements = [],[],[]
    for i,(cell,height) in enumerate(zip(cells,heights,strict=True)):
        c = resize(cell,stature/height)
        alpha = np.asarray(c.getchannel('A'))
        if group in ('walk','stride','passing','plant'):
            head = np.nonzero(alpha[round(c.height*.045):round(c.height*.14)]>185)[1]
            anchor = float(np.median(head)) + (1 if name=='smoke' else 0)
        else:
            boots = np.nonzero(alpha[round(c.height*.925):]>190)[1]
            anchor = (np.percentile(boots,3)+np.percentile(boots,97))*.5
        x = round(root[0]-anchor)
        y = root[1]-c.height
        drawings.append(paste(c,x,y))
        placements.append((x-root[0],c.width))
        if name=='fillet' and group in HANDS:
            hx,hy,angle = HANDS[group][i]
            grips.append([round(x-root[0]+c.width*hx/100,1),round(y-root[1]+c.height*hy/100,1),angle])
    return drawings,grips,placements


def costume_holds(name, holds, root):
    # Each patch is ink from the alternate costume drawing. The mask is static
    # in character space, covering only the loose ends of fabric and hair.
    from PIL import ImageDraw
    regions = {
        'smoke': [[(-167,-285),(-46,-285),(-41,-259),(-47,-214),(-56,-181),(-167,-181)],
                  [(-161,-115),(-51,-115),(-49,-92),(-45,-72),(-47,-18),(-161,-18)]],
        'fillet': [[(-10,-144),(15,-144),(19,-113),(22,-80),(17,-51),(-16,-51),(-19,-96)]],
    }
    def drawing(key, polygons):
        mask = Image.new('L',holds[0].size)
        pen = ImageDraw.Draw(mask)
        for polygon in polygons:
            pen.polygon([(root[0]+x,root[1]+y) for x,y in polygon],fill=255)
        return Image.composite(holds[key],holds[0],mask)
    breeze = [holds[0],drawing(1,regions[name]),drawing(2,regions[name])]
    speech = [holds[0],*holds[3:]]
    return breeze,speech


def rear_sole(image):
    # The back shoe is the leftmost of the two on Fillet's right-facing art.
    alpha = np.asarray(image.getchannel('A'))
    y,x = np.nonzero(alpha>160)
    rear = (x < x.min()+.42*(x.max()-x.min())) & (y > y.max()-.15*(y.max()-y.min()))
    floor = y[rear].max()
    return np.array([np.median(x[rear & (y>=floor-5)]),floor])


def register_recovery(cel, eye, sole_target, eye_target, canvas):
    # Two anatomical registration pegs give a rigid turn and one uniform
    # scale. The leg can straighten while the rear shoe stays on its mark.
    sole = rear_sole(cel)
    source = np.asarray(eye)-sole
    target = np.asarray(eye_target)-sole_target
    dot = np.dot(source,target)
    cross = source[0]*target[1]-source[1]*target[0]
    inverse = np.array([[dot,cross],[-cross,dot]])/np.dot(target,target)
    offset = sole-inverse@sole_target
    matrix = np.column_stack((inverse/2,offset)).ravel()
    ink = cel.transform((canvas.width*2,canvas.height*2),Image.Transform.AFFINE,
                        matrix,Image.Resampling.BICUBIC)
    return ink.resize(canvas.size,Image.Resampling.LANCZOS)


def finish_performance(name, source, read, resize, paste, home, neutral, root, stature):
    recover = board_cells(name,'settle',source,read)
    if name == 'fillet':
        draw = board_cells(name,'draw',source,read)
        extension = board_cells(name,'draw-pass',source,read)
        first, plant = rear_sole(home), rear_sole(neutral)
        # Follow the drawing of each blade through the unsheathing, then
        # carry both forward from the extended hand into the low guard.
        steps = [(cel,stature/draw[0].height) for cel in draw[:4]]
        steps += [(cel,stature/extension[0].height) for cel in extension[4:]]
        poses = []
        for (cel,scale),weight in zip(steps,(0,.12,.35,.62,1,1),strict=True):
            ink = resize(cel,scale)
            target = first+(plant-first)*weight
            poses.append(paste(ink,*(target-rear_sole(ink))))
        # In the recovery the pupil eases back from the lowest lunge to its
        # position in the gameplay drawing. The back foot bears her weight.
        eyes = [(315,51),(305,52),(296,49),(289,55),(279,53),(276,54)]
        offsets = [(20,7),(14,4),(9,2),(5,1),(2,0),(0,0)]
        guard_eye = np.asarray(root)+[57,-211]
        for cel,eye,offset in zip(recover,eyes,offsets,strict=True):
            ink = register_recovery(cel,eye,plant,guard_eye+offset,home)
            poses.append(paste(ink,*(plant-rear_sole(ink))))
        return [(home,7),*zip(poses,(5,6,5,5,5,5,3,3,3,4,4,5),strict=True)]
    sweep = board_cells(name,'sweep',source,read)
    # Pupil marks on the six dismissal drawings followed by the six floating
    # drawings. A lifting toe and a trailing hood are both moving extremities.
    # Register on the face so the 60 Hz stage lift carries the body intact.
    pins = [(141,36),(172,36),(205,36),(205,35),(178,33),(196,34),
            (184,28),(167,28),(160,28),(173,28),(157,27),(148,28)]
    # Pitch coordinates relative to the entrance mark, in ink pixels.
    from_eye = np.array([6,-283])
    to_eye = np.array([-3,-280])
    root = np.array(root)
    ratios = [stature/np.median([c.height for c in row]) for row in (sweep[:3],sweep[3:])]
    scales = [ratios[0]]*3+[ratios[1]]*3+[stature/recover[-1].height]*6
    phases = (0,.04,.1,.18,.31,.5,.63,.74,.85,.93,.98,1)
    poses = []
    for cel,pin,scale,phase in zip(sweep+recover,pins,scales,phases,strict=True):
        ink = resize(cel,scale)
        target = root+from_eye+(to_eye-from_eye)*phase
        # Use the actual resize factors, including integer dimension rounding.
        anchor = np.array(pin)*np.array(ink.size)/cel.size
        poses.append(paste(ink,*(target-anchor)))
    return [(home,7),*zip(poses,(6,5,6,10,9,8,3,3,3,3,4,5),strict=True)]


def planted_lower_body(drawing, base, root):
    # Traditional held lower-body level for the honing ritual. The moving
    # vest, hips, both arms and exposed knife are from the action drawing.
    # A short seam across the dark trousers stays well above the knees.
    from scipy import ndimage
    pixels = np.asarray(drawing)
    y,x = np.ogrid[:drawing.height,:drawing.width]
    y,x = y-root[1],x-root[0]
    blade = ((x < -17) & (x > -115) & (y > -163) & (y < -65) &
             (pixels[:,:,0] > 119) & (pixels[:,:,2] > pixels[:,:,0].astype(int)-48) &
             (pixels[:,:,3] > 160))
    blade = ndimage.binary_dilation(blade,iterations=3)
    mask = np.broadcast_to(np.clip((-y-109)/23,0,1),pixels.shape[:2])
    return Image.composite(drawing,base,Image.fromarray(np.uint8(np.where(blade,1,mask)*255)))


def roll_step(pins, end):
    # Ink changes on exposures, stage travel runs on every tick. The foot
    # arrests for the first two heel-strike ticks. During the roll the whole
    # intact cel translates over the support ankle, including the held prop.
    start = pins[0]
    measured = np.maximum.accumulate(np.clip([*pins,end],start,end))
    weights = np.array([1,2,3,4,3,2,1],dtype=float)/16
    smoothed = np.convolve(np.pad(measured,(3,3),mode='edge'),weights,'valid')
    phase = np.clip((np.arange(len(smoothed))-1)/(len(smoothed)-2),0,1)
    tracked = np.clip((smoothed-smoothed[1])/(smoothed[-1]-smoothed[1]),0,1)
    return np.round(start+(end-start)*(.67*tracked+.33*phase),2)[:-1].tolist()


def paint_board(name,index,source,read,resize,paste,guard,expose,root,stature):
    def group(which):
        return body_keys(name,which,source,read,resize,paste,root,stature)
    walk,old_grips,_ = group('walk')
    stride,new_grips,placement = group('stride')
    passing,pass_walk_grips,pass_places = group('passing')
    hold,_,_ = group('ground' if name=='smoke' else 'hold')
    breeze,speech = costume_holds(name,hold,root)
    counts = (3,3,3,2,3,3,3,3,3)
    walk_art,walk_root,walk_grips = [],[],[]
    ankles = [round(left+width*pct/100) for (left,width),pct in zip(placement,LOAD_ANKLES[name])]
    pass_ankles = [round(left+width*pct/100) for (left,width),pct in zip(pass_places,PASS_ANKLES[name])]
    land = OLD_ANKLES[name]
    trailing = TRAIL_ANKLES[name]
    half_distance = land[0]-trailing[1]
    full_distance = half_distance+land[3]-trailing[0]
    for step in range(2):
        base = 3*step
        start = land[base]+step*half_distance
        # Heel, load, roll, passing, up and reach. The three drawing sheets
        # supplement one another where an ankle would otherwise jump a boot length.
        poses = [(walk,old_grips,land,0),(passing,pass_walk_grips,pass_ankles,0),
                 (stride,new_grips,ankles,0),(walk,old_grips,land,1),
                 (stride,new_grips,ankles,1),(passing,pass_walk_grips,pass_ankles,1),
                 (walk,old_grips,land,2),(passing,pass_walk_grips,pass_ankles,2),
                 (stride,new_grips,ankles,2)]
        for (body,grips,pins,offset),count in zip(poses,counts,strict=True):
            k = base+offset
            walk_art.append((body[k],count))
            walk_root.extend([start-pins[k]]*count)
            if name=='fillet': walk_grips.extend([grips[k]]*count)
    half = len(walk_root)//2
    walk_root = roll_step(walk_root[:half],half_distance)+roll_step(walk_root[half:],full_distance)
    expose('walk',walk_art)
    blocking = dict(SMOKE if name=='smoke' else FILLET)
    blocking.update(walk_root=walk_root,half_stride=half_distance,full_stride=full_distance)
    if name=='smoke':
        plant,_,_ = group('plant')
        # Gather on both feet midway through the line. Long recordings can
        # rest on this planted pose before the final step into her pitch mark.
        expose('gather',[(walk[3],3),(plant[1],3),(plant[2],4),(plant[3],5),(plant[4],5),(breeze[0],1)])
        blocking['gather_root'] = [-67]*3+[-44]*3+[-23]*4+[-9]*5+[-2]*5+[0]
        expose('arrive',[(breeze[0],3),(plant[3],3),(stride[4],3),(walk[5],2),(plant[0],3),
                         (plant[1],4),(plant[2],4),(plant[3],3),(plant[4],3),(plant[5],4),(breeze[0],4)])
        blocking['arrive_root'] = [-76]*3+[-74]*3+[-70]*3+[-62]*2+[-58]*3+[-40]*4+[-20]*4+[-10]*3+[-4]*3+[0]*8
    else:
        hone,hone_grips,_ = group('hone')
        pass_hone,pass_grips,_ = group('hone-pass')
        cast,cast_grips,_ = group('cast')
        sheath,_,_ = group('sheath')
        # Her weight is over two stationary boots from the last step to the
        # draw cue. Preserve that ink even when a reference sheet varies.
        def settled(cel):
            return planted_lower_body(cel,breeze[0],root)
        hone = [settled(cel) for cel in hone]
        pass_hone[2:] = [settled(cel) for cel in pass_hone[2:]]
        cast = [settled(cel) for cel in cast]
        sheath = [settled(cel) for cel in sheath]
        step = [(pass_hone[0],4),(pass_hone[1],4),(pass_hone[2],4),(pass_hone[3],4)]
        expose('step_in',step)
        blocking['gather_root'] = [-50]*4+[-15]*4+[0]*8
        grips = walk_grips+[g for g,(_,n) in zip(pass_grips,step) for _ in range(n)]
        # Two abrasive strokes, a five-tick load and a two-tick wrist flick.
        prep = [(pass_hone,pass_grips,3,5),(hone,hone_grips,0,4),(hone,hone_grips,1,3),
                (pass_hone,pass_grips,4,3),(pass_hone,pass_grips,5,6),(hone,hone_grips,0,5),
                (hone,hone_grips,1,3),(pass_hone,pass_grips,4,3),(cast,cast_grips,0,8),
                (cast,cast_grips,1,5),(cast,cast_grips,2,4),(cast,cast_grips,3,3),(cast,cast_grips,4,2)]
        assert sum(n for _,_,_,n in prep) == FILLET['release']
        # Release uses the same extended fingertips on the exact first flight tick.
        arrive = [(art[k],ticks) for art,_,k,ticks in prep]
        arrive += [(cast[4],3),(cast[5],3),(sheath[1],3),(sheath[2],3),(sheath[3],4),
                   (sheath[4],4),(sheath[5],6),(breeze[0],8)]
        expose('arrive',arrive)
        grips.extend(g[k] for _,g,k,n in prep for _ in range(n))
        blocking['grips'] = grips+[cast_grips[4]]
    expose('idle',[(breeze[0],39),(breeze[1],9),(breeze[2],9),(breeze[1],11),(breeze[0],30)])
    expose('speak',[(speech[0],6),(speech[1],5),(speech[2],7),(speech[1],3),(speech[0],12),
                    (speech[3],6),(speech[2],5),(speech[1],4),(speech[0],12)])
    neutral = guard(index)
    finish = finish_performance(name,source,read,resize,paste,breeze[0],neutral,root,stature)
    duration = 81 if name == 'smoke' else 71
    blocking['guard_start'] = sum(ticks for _,ticks in finish)
    expose('finish',finish+[(neutral,duration-blocking['guard_start'])])
    return blocking


def smoke_bank(art,out,source,register):
    path = art/'smoke-bank.webp'
    if source and (source/'smoke-bank.png').is_file():
        with Image.open(source/'smoke-bank.png') as src:
            # Normalize all six drawings to the same floor and frame. The later
            # dissipating drawings keep their hand-painted negative space.
            cells = register.grid(src.convert('RGBA'))
            sheet = Image.new('RGBA',(3*448,2*340))
            for i,cell in enumerate(cells):
                alpha = cell.getchannel('A')
                box = alpha.point(lambda x: 255 if x>55 else 0).getbbox()
                cell = cell.crop(box)
                factor = min(440/cell.width,328/cell.height)
                cell = cell.resize((round(cell.width*factor),round(cell.height*factor)),Image.Resampling.LANCZOS)
                sheet.paste(cell,(i%3*448+4,i//3*340+336-cell.height))
            sheet.save(path,lossless=True,method=3,exact=True)
    with Image.open(path) as sheet:
        sheet.save(out/'smoke-bank.webp',quality=91,alpha_quality=98,method=4,exact=True)


def storyboard_foley(name,out):
    rng = np.random.default_rng(2965 if name=='smoke' else 9342)
    def track(events,seconds,suffix):
        samples = np.zeros(round(seconds*RATE))
        for tick,material,gain,speed in events:
            put(samples,layer(material,speed,rng),tick/60,gain)
        write_wav(out/f'{name}-{suffix}.wav',np.tanh(samples)*.9)
    if name=='smoke':
        track([(0,'vent',.31,.63),(7,'wave',.32,.65),(19,'wash',.24,.88),(28,'cloth',.20,.85)],1.65,'in')
        track([(0,'hide',.50,.91),(1,'sand',.43,1.06),(3,'cloth',.18,1.07)],.38,'step')
        track([(12,'cloth',.23,.93),(18,'sweep',.37,.78),(21,'vent',.48,.79),(27,'wake',.42,.71),
               (38,'cloth',.23,.73),(44,'wash',.28,.76),(52,'vial',.12,.86)],1.65,'out')
    else:
        # Walking contacts use the same clock as the feet in either player order.
        track([(0,'hide',.28,1.04),(1,'grit',.16,1.13)],.29,'in')
        track([(7,'draw',.34,.82),(10,'wire',.26,1.24),(13,'grit',.18,1.2),
               (26,'draw',.35,.94),(29,'wire',.25,1.30),(32,'grit',.20,1.20),
               (FILLET['release']-1,'whip',.38,1.48),(FILLET['release'],'swish',.20,1.8),
               (FILLET['stick'],'knock',.70,1.46),(FILLET['stick'],'edge',.58,1.54),
               (FILLET['stick']+1,'grit',.24,1.4),(72,'sheath',.27,.98),(75,'shaft',.12,1.28)],1.48,'steel')
        track([(10,'hide',.25,.95),(17,'whip',.33,1.04),(20,'edge',.23,1.18),
               (24,'swish',.33,1.14),(27,'wire',.17,1.33),(34,'cloth',.22,.95),
               (39,'sand',.28,1.04)],1.05,'out')
