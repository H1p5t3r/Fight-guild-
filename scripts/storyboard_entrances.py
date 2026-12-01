"""Acting keys, prop registration and sound cues for the two storyboard entrances."""
import numpy as np
from PIL import Image
from project_sfx import RATE, layer, put, write_wav

SMOKE = {'first_words': 42, 'walk_ticks': 100, 'dismiss': 19, 'clear': 54, 'lift': 43, 'aloft': 69}
FILLET = {'release': 66, 'stick': 103}

# Right-facing screen coordinates for the glove carrying the straight steel.
# Values give the position within the trimmed drawing and the rod angle
# measured from screen-right. The body art contains only the curved knife.
WALK_HAND = [(78,51,67),(93,50,66),(94,39,61),(78,49,67),(94,49,65),(94,37,59)]
HONE_HAND = [(77,29,-128),(73,33,-124),(76,27,-96),(85,23,-78),(87.5,20,-15),(88,24,16)]


# Same anatomical leg in every column, including when the ankles cross.
# The stage-space marks describe knee, ankle, opposite knee and opposite ankle.
GAIT = {
    'smoke': [
        (-64,-100,-107,-25, 31,-96,67,-26), (-51,-93,-87,-36, 48,-97,39,-22),
        (57,-115,31,-49, -24,-86,-31,-20), (45,-102,78,-24, -69,-94,-96,-25),
        (39,-100,26,-22, -26,-89,-78,-49), (-45,-89,-58,-18, 65,-123,29,-55),
    ],
    'fillet': [
        (-44,-85,-76,-27, 36,-81,65,-24), (-18,-80,-73,-47, -5,-82,-5,-18),
        (45,-131,21,-66, -51,-79,-61,-20), (35,-78,66,-25, -50,-86,-85,-27),
        (-4,-79,-5,-19, -24,-79,-85,-42), (-51,-85,-67,-18, 45,-128,19,-65),
    ]
}


def stride_marks(walk,name,root):
    result = []
    for key,frame in enumerate(walk):
        points = list(np.reshape(GAIT[name][key],(-1,2))+np.asarray(root))
        alpha = np.asarray(frame.getchannel('A'))
        for height in (38,95,142):
            y = frame.getbbox()[1]+height
            xs = np.flatnonzero(alpha[y]>190)
            for pct in (35,75):
                points.append([np.percentile(xs,pct),y])
        result.append(np.array(points,dtype=float))
    return result


# Registration on a 300 x 330 working field, with the floor at (150,330).
# Fillet's first two marks follow her knife hand and its curved point. The
# second pair follow her free arm during the toss and her other blade on draw.
HONE = [
    (155,127,202,86,205,118,181,147), (150,132,198,110,199,132,180,151),
    (64,170,125,183,205,113,188,151), (62,194,106,233,226,102,190,135),
    (60,189,90,245,263,93,219,100),
]
SHEATH = [
    (63,190,107,241,261,96,213,104), (63,167,101,206,228,143,186,140),
    (81,160,104,188,212,166,173,156), (92,154,111,181,197,160,169,153),
    (92,151,106,178,178,161,164,151), (128,158,114,174,167,158,181,145),
]
BELT = (131,160,108,179,180,160,188,146)
DRAW = [
    (116,163,107,178,177,162,182,178), (91,163,128,196,180,158,159,196),
    (57,196,6,222,210,113,241,166), (58,184,109,221,223,106,263,153),
    (103,204,177,218,245,134,278,184), (87,221,188,220,229,162,271,205),
]
# The four points on Smoke are her rear wrist and elbow, then her forward
# wrist and elbow. The sweeping arm stays distinct from hair crossing it.
DISMISS = [
    (106,178,126,131,208,176,192,133), (143,140,105,116,210,178,192,137),
    (47,117,96,106,215,178,195,138), (43,106,100,99,227,161,201,132),
    (86,146,117,119,231,145,205,130), (96,147,124,118,231,145,208,129),
]


def action_marks(frames,landmarks,root):
    result = []
    for frame,coordinates in zip(frames,landmarks,strict=True):
        points = list(np.reshape(coordinates,(-1,2))+np.array(root)-[150,330])
        x,top,r,floor = frame.getbbox()
        alpha = np.asarray(frame.getchannel('A'))
        for depth in (.075,.24,.50,.94):
            y = top+round((floor-top)*depth)
            xs = np.flatnonzero(alpha[y]>185)
            if not len(xs): raise ValueError(f'Missing body registration at {y}')
            for pct in (32,71):
                points.append([np.percentile(xs,pct),y])
        result.append(np.array(points,dtype=float))
    return result


def body_keys(name, group, source, read, resize, paste, root, stature):
    cells = read(name, group+'-board', source)
    # All poses in a sheet share a scale, including the lowered Fillet finish.
    height = cells[0].height if group=='draw' else np.median([im.height for im in cells[:3]])
    # The two rows of the gait sheet depict the same three phases with the
    # feet exchanged. Match their reference stature before tracking the stride.
    second_height = np.median([im.height for im in cells[3:]]) if group=='walk' else height
    keys = []
    hands = []
    for i,cell in enumerate(cells):
        c = resize(cell,stature/(height if i<3 else second_height))
        alpha = np.array(c.getchannel('A'))
        if group=='walk' or (name=='smoke' and group=='finish'):
            head = np.nonzero(alpha[round(c.height*.045):round(c.height*.14)]>185)[1]
            anchor = float(np.median(head)) + (1 if name=='smoke' else 0)
        else:
            boots = np.nonzero(alpha[round(c.height*.925):]>190)[1]
            anchor = (np.percentile(boots,3)+np.percentile(boots,97))*.5
        x = round(root[0]-anchor)
        y = root[1]-c.height
        keys.append(paste(c,x,y))
        if name=='fillet' and group in ('walk','hone'):
            hx,hy,angle = (WALK_HAND if group=='walk' else HONE_HAND)[i]
            hands.append((x-root[0]+c.width*hx/100,y-root[1]+c.height*hy/100,angle))
    return keys,hands


def hand_trace(positions, durations):
    out = []
    for a,b,count in zip(positions,positions[1:],durations):
        for t in range(count):
            u = t/count
            out.append([round(x+(y-x)*u,1) for x,y in zip(a,b)])
    return out


def paint_board(name,index,source,read,resize,paste,guard,clip,root,stature):
    def group(which):
        return body_keys(name,which,source,read,resize,paste,root,stature)
    walk,walk_hands = group('walk')
    hold,_ = group('ground' if name=='smoke' else 'hold')
    walk_counts = [29,26,41,29,26,41] if name=='smoke' else [6]*6
    marks = stride_marks(walk,name,root)
    clip('walk',walk+[walk[0]],walk_counts,landmarks=marks+[marks[0]])
    if name=='smoke':
        clip('arrive',[walk[0],walk[1],hold[0],hold[2],hold[0]],[7,9,10,10])
        blocking = dict(SMOKE)
    else:
        hone,hands = group('hone')
        sheath,_ = group('sheath')
        sequence = [0,1,2,0,1,2,3,4]
        counts = [12,10,10,10,5,12,7]
        assert sum(counts[:7]) == FILLET['release']
        clip('step_in',[walk[0],hone[0]],[12])
        entrance = [hone[k] for k in sequence]+sheath+[hold[0],hold[2],hold[0]]
        control = [HONE[k] for k in sequence]+SHEATH+[BELT]*3
        clip('arrive',entrance,counts+[4,8,8,6,6,9,8,10,8],
             landmarks=action_marks(entrance,control,root))
        grips = hand_trace(walk_hands+[walk_hands[0]],walk_counts)
        grips += hand_trace([walk_hands[0],hands[0]],[12])
        grips += hand_trace([hands[k] for k in sequence],counts)
        grips.append([round(v,1) for v in hands[4]])
        blocking = dict(FILLET,grips=grips)
    clip('idle',[hold[0],hold[1],hold[2],hold[0]],[19,17,24])
    clip('speak',[hold[0],hold[3],hold[4],hold[5],hold[0]],[9,12,12,12])
    if name=='smoke':
        gesture,_ = group('finish')
        ending = [hold[0]]+gesture+[guard(index)]
        control = [(135,175,132,132,181,174,180,140)]+DISMISS+[(83,158,115,125,206,157,185,138)]
        clip('finish',ending,[6,12,9,12,16,12,17],True,action_marks(ending,control,root))
    else:
        gesture,_ = group('draw')
        ending = [hold[0]]+gesture+[guard(index)]
        control = [(131,160,110,179,180,160,185,179)]+DRAW+[(90,219,182,218,212,157,248,203)]
        clip('finish',ending,[8,13,9,11,13,12,16],True,action_marks(ending,control,root))
    return blocking


def smoke_bank(art,out,source,register):
    path = art/'smoke-bank.webp'
    if source:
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
        track([(13,'cloth',.23,.93),(19,'sweep',.37,.78),(23,'vent',.48,.79),(32,'wake',.42,.71),
               (44,'cloth',.23,.73),(49,'wash',.28,.76),(58,'vial',.12,.86)],1.65,'out')
    else:
        # Fire the honing track when the two-step entrance lands on its mark.
        track([(1,'sand',.20,.97),(15,'cloth',.22,.92),(30,'sand',.28,1.04),(45,'cloth',.25,1.12),(58,'sand',.17,1.14)],1.02,'in')
        track([(7,'spark',.28,.78),(11,'wire',.31,1.08),(18,'grit',.22,1.14),
               (35,'spark',.32,.9),(40,'wire',.29,1.14),(48,'grit',.18,1.15),
               (FILLET['release']-2,'whip',.31,.92),(74,'swish',.19,1.35),
               (84,'hide',.28,.91),(87,'shaft',.14,1.21),
               (FILLET['stick'],'knock',.60,1.38),(FILLET['stick'],'edge',.47,1.32),
               (FILLET['stick']+2,'grit',.26,1.14),(FILLET['stick']+6,'wire',.12,1.43)],2.16,'steel')
        track([(10,'hide',.25,.95),(19,'whip',.33,.87),(22,'edge',.21,1.13),
               (25,'swish',.35,1.09),(28,'wire',.19,1.33),(48,'cloth',.22,.88),
               (59,'sand',.28,.95)],1.50,'out')
