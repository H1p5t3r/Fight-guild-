"""Shark's keep-ups and Anvil's embedded shield, in pitch drawing coordinates."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from guild_captain_entrances import Drawing, RESAMPLE, speech_drawings, wind_hold
from project_sfx import render, write_wav
from storyboard_entrances import board_cells, rear_sole


# Belt plumb line and sole during travel. On one leg, use the supporting boot.
SHARK_PEGS = {
    'dribble': [(167,473),(157,467),(164,473),(165,480),(160,485),(161,477)],
    'instep': [(193,479),(170,482),(197,477),(176,467),(162,468),(184,461)],
    'flick': [(159,469),(166,470),(118,469),(127,492),(153,493),(185,495)],
    'scoop': [(42,465),(41,464),(42,464),(40,464),(41,464),(42,464)],
    'keep': [(109,471),(112,471),(112,472),(113,470),(113,470),(112,470)],
    'pass': [(169,471),(158,471),(123,464),(154,483),(148,485),(151,486)],
    'land': [(151,475),(143,474),(114,473),(130,483),(106,486),(98,487)],
}
# A source sheet can use a different camera scale on each row. These values
# register skull and boot size; bending a knee never enlarges a drawing.
SCALE = {
    'dribble': (.634,.625), 'instep': (.625,.638), 'flick': (.632,.610),
    'scoop': (.642,.642), 'keep': (.630,.630), 'pass': (.630,.617), 'land': (.626,.611),
    'buckle': (.555,.555), 'rise': (.657,.657), 'welcome': (.750,.732),
    'handle': (.714,.692), 'extract': (.711,.696), 'haul': (.679,.676),
}
BALL_RADIUS = 18
KEEP_TICKS = 40
KICK_TICK = 27
UNLODGE_TICK = 28


def visor(cell):
    color = np.asarray(cell).astype(int)[:65]
    y,x = np.nonzero((color[:,:,2]>120)&(color[:,:,2]>color[:,:,0]+45)
                     &(color[:,:,1]>65)&(color[:,:,3]>160))
    if len(x)==0: raise ValueError("Shark's visor is missing from an entrance drawing")
    return np.array([x.mean(),y.mean()])


class BalancedPose(Drawing):
    """Rigidly balance a drawn pose on its sole and register the moving eye."""
    def __init__(self,cell,peg,mark,scale,canvas,eye_x):
        self.cell, self.size = cell,canvas
        direction = scale*(visor(cell)-peg)
        target = np.array([eye_x-mark[0],direction[1]])
        angle = np.arctan2(target[1],target[0])-np.arctan2(direction[1],direction[0])
        c,s = np.cos(angle),np.sin(angle)
        self.forward = scale*np.array([[c,-s],[s,c]])
        self.origin = mark-self.forward@peg
        self.ink = self.register(cell)

    def point(self,point):
        return self.origin+self.forward@point

    def register(self,cell):
        inverse = np.linalg.inv(self.forward)
        matrix = np.column_stack((inverse/2,-inverse@self.origin)).ravel()
        ink = cell.transform(tuple(n*2 for n in self.size),Image.Transform.AFFINE,
                             matrix,Image.Resampling.BICUBIC)
        return ink.resize(self.size,RESAMPLE)


# The eye describes the weight transfer. Rigid turns about the planted sole
# let the knee come up without a lateral jump of the head or the shoulder gaff.
VISOR_PATH = {'scoop':(296,293,288,283,279,273),'flick':(298,290,278,269,264,260),'pass':(260,257,254,250,251,259),
              'land':(252,255,263,269,277,282)}


def local(point, root):
    return np.round(np.asarray(point)-root,2).tolist()


def shark_performance(group, guard, expose, root):
    dribble, step, flick, lift, keep, kick, plant = [group(k) for k in SHARK_PEGS]
    # Two alternating toe nudges. His body catches the freely rolling ball on
    # the next step. His weight is over the standing leg before the toe scoop.
    walking = [(dribble[0],5),(step[0],5),(step[1],5),(dribble[2],4),(step[2],3),
               (dribble[3],5),(step[3],5),(step[4],5),(dribble[5],4),(step[5],4)]
    sequence = [(p.ink,t) for p,t in walking]*2
    expose('walk',sequence)
    duration = sum(t for _,t in sequence)
    t = np.arange(duration+1)
    distance = 435
    stride = (t - 1.45*np.sin(2*np.pi*t/22.5))/duration
    walk_root = np.round((stride-1)*distance,2)
    # The actor draws onto a fixed foot. Only the advancing foot is airborne.
    arrival = [(flick[0],4),(lift[0],4),(lift[1],5),(lift[2],3),(lift[3],2),
               (lift[4],2),(lift[5],2),(flick[3],2),(flick[4],4),(keep[3],4),(keep[1],4)]
    expose('arrive',[(p.ink,t) for p,t in arrival])
    scoop = 9
    knee = keep[1]
    # The knee and the knife pass one another. Keep those original occlusions.
    # The crown, profile, shoulder weapon, support boot and torso are the same
    # painting in every exposure, including across a change of speaker.
    body_mask = Image.new('L',knee.size)
    pen = ImageDraw.Draw(body_mask)
    hip = knee.point((193,132))
    sx,sy = map(int,hip)
    pen.polygon([(sx,sy),(sx+28,sy-23),(599,sy-23),(599,409),
                 (sx-22,409),(sx-22,sy+158),(sx-5,sy+75)],fill=255)
    body_mask = body_mask.filter(ImageFilter.GaussianBlur(.7))
    leg = [Image.composite(p.ink,knee.ink,body_mask) for p in keep]
    mouth = speech_drawings(knee,(198,43,11,2))
    # Three apertures in the identical face, independent of the ball clock.
    for name, mouth_index in [('idle',0),('speak',1),('speak_wide',2),('speak_mid',5)]:
        head = mouth[mouth_index][0]
        takes = [Image.composite(f,head,body_mask) for f in leg]
        cycle = [(1,3),(3,3),(2,5),(3,5),(0,8),(4,6),(5,5),(0,3),(1,2)]
        assert sum(t for _,t in cycle)==KEEP_TICKS
        expose(name,[(takes[i],t) for i,t in cycle])

    # Keep the same boot down at the last setup touch. The instep meets the
    # dropping ball low; extension, recoil, landing and guard follow through.
    opening = [(leg[1],3),(leg[3],3),(leg[2],4),(kick[0].ink,5),(kick[1].ink,4),
               (kick[2].ink,5),(kick[3].ink,3)]
    assert sum(t for _,t in opening)==KICK_TICK
    finish = opening+[(kick[3].ink,2),(kick[4].ink,4),(plant[0].ink,3),
                      (plant[1].ink,4),(kick[5].ink,3),(plant[2].ink,4),
                      (plant[3].ink,4),(plant[4].ink,4),(plant[5].ink,4)]
    guard_start = sum(t for _,t in finish)
    expose('finish',finish+[(guard,12)])
    # Centers of the real leather ball at each physical contact, in stage ink.
    knee_center = knee.point((266,170))-[0,BALL_RADIUS-1]
    kick_center = kick[3].point((386,388))+[BALL_RADIUS-2,-5]
    ground_x = lift[0].point((380,442))[0]+BALL_RADIUS-2
    taps = []
    for tick,i,toe in [(0,0,(337,426)),(22,3,(345,430)),(45,0,(337,426)),(67,3,(345,430))]:
        center_x = dribble[i].point(toe)[0]+BALL_RADIUS-2
        taps.append([tick,round(walk_root[tick]+center_x-root[0],2)])
    floor_x = round(ground_x-root[0],2)
    taps += [[duration,floor_x-12],[duration+scoop,floor_x]]
    # During the scoop the boot carries the ball up. It leaves the curled
    # toe on the third drawing and follows its own free-flight parabola.
    toe = [[scoop,floor_x,-BALL_RADIUS]]
    for tick,i,tip,offset in [(11,1,(378,434),(13,-9)),(15,2,(370,398),(8,-16))]:
        toe.append([tick,*local(lift[i].point(tip)+offset,root)])
    return {'walk_root':walk_root.tolist(), 'dribble':taps, 'ground_x':floor_x,
            'radius':BALL_RADIUS,'scoop':scoop,'toe_lift':toe,
            'knee':local(knee_center,root),'kick_point':local(kick_center,root),
            'kick':KICK_TICK,'guard_start':guard_start}


def shield_master(source, art, register):
    path = art/'anvil-lodged-shield.webp'
    if source and (source/'anvil-shield.png').is_file():
        with Image.open(source/'anvil-shield.png') as drawing:
            register.trim(drawing.convert('RGBA'),232).save(path,lossless=True,method=3,exact=True)
    with Image.open(path) as drawing:
        return drawing.convert('RGBA')


def concentrate_on_buckle(poses, lowered_head):
    # Keep his grin for the moment he stands up. The closed moustache comes
    # from the next drawing looking down at the same boot. Only the muzzle
    # under his nose is replaced; the brow, nose, chin and alpha are original.
    corners = [(302,85,32,11),(296,91,33,11),(287,94,34,13),
               (295,95,32,11),(294,96,32,11),(292,94,32,12)]
    source = np.array([266,122])
    for pose,(x,y,width,drop) in zip(poses,corners,strict=True):
        factor = width/22
        # Align the two ends of the moustache in the different sheet scales.
        matrix = (1/factor,0,source[0]-x/factor,(8-drop/factor)/width,
                  1/factor,source[1]-y/factor-x*(8-drop/factor)/width)
        muzzle = lowered_head.transform(pose.cell.size,Image.Transform.AFFINE,matrix,Image.Resampling.BICUBIC)
        boundary = Image.new('L',pose.cell.size)
        points = [(-3,-3),(width*.37,-1),(width*.78,drop-4),(width+1,drop-2),
                  (width+2,drop+6),(width-3,drop+14),(width*.63,drop+17),
                  (width*.30,drop+13),(0,15),(-4,8)]
        ImageDraw.Draw(boundary).polygon([(x+dx,y+dy) for dx,dy in points],fill=255)
        result = Image.composite(muzzle,pose.cell,boundary.filter(ImageFilter.GaussianBlur(.75)))
        result.putalpha(pose.cell.getchannel('A'))
        pose.cell = result
        pose.ink = pose.register(result)


def anvil_performance(group,guard,expose,root,shield):
    boot, rise, welcome, hand, pull, haul = [group(k) for k in ('buckle','rise','welcome','handle','extract','haul')]
    concentrate_on_buckle(boot,rise[0].cell)
    # One rigid level remains in the ground from the first shot. It goes
    # behind the outstretched fingers when his hand closes around its grip.
    grip_points = [(375,283),(378,285),(371,251),(367,240),(342,200),(333,177)]
    grip = pull[0].point(grip_points[0])
    height = 213
    prop = shield.resize((round(shield.width*height/shield.height),height),RESAMPLE)
    grip_u = .177
    post_x = round(grip[0]-grip_u*prop.width)
    floor = np.array([post_x+prop.width//2,root[1]])
    def with_shield(body,dx=0,dy=0):
        level = Image.new('RGBA',body.size)
        level.alpha_composite(prop,(post_x+round(dx),root[1]-height+2+round(dy)))
        level.alpha_composite(body)
        return level
    def planted(drawings):
        return [(with_shield(ink),ticks) for ink,ticks in drawings]
    expose('walk',planted([(boot[2].ink,10),(boot[1].ink,5),(boot[2].ink,5),
                            (boot[3].ink,4),(boot[4].ink,7),(boot[3].ink,4),(boot[5].ink,5)]))
    expose('arrive',planted([(rise[i].ink,t) for i,t in enumerate((4,5,4,4,5,4))]
                             +[(welcome[i].ink,t) for i,t in [(0,5),(1,5),(4,5),(5,5)]]))
    home = welcome[5]
    expose('idle',planted(wind_hold(home,[(1,64),(11,47),(42,26),(89,16),(118,17),(95,31),(66,45),(36,51),(17,61)])))
    expose('speak',planted(speech_drawings(home,(174,44,23,3))))
    # His fingers close, then his shoulder sinks against the shield's weight.
    # Lift the same edge first; turn to the broad battle face only after release.
    ready = [(home.ink,4),(welcome[4].ink,3),(hand[0].ink,4),(hand[1].ink,5),
             (pull[0].ink,6),(pull[1].ink,6)]
    assert sum(t for _,t in ready)==UNLODGE_TICK
    finish = planted(ready)
    for i,t in [(2,3),(3,3),(4,4),(5,4)]:
        moving_grip = pull[i].point(grip_points[i])
        # On breakout the same edge travels vertically through the slot. Once
        # clear of the turf, it moves inward as he folds his elbow.
        dx = 0 if i<=3 else moving_grip[0]-grip[0]
        finish.append((with_shield(pull[i].ink,dx,moving_grip[1]-grip[1]),t))
    finish += [(haul[2].ink,3),(haul[3].ink,4),(haul[4].ink,4),(haul[5].ink,4)]
    start = sum(t for _,t in finish)
    expose('finish',finish+[(guard,14)])
    return {'floor':local(floor,root),'grip':local(grip,root),'unlodge':UNLODGE_TICK,
            'guard_start':start}


def paint_ball_and_shield(name,index,source,read,guard,expose,register,art,root,canvas):
    neutral = guard(index)
    sole = rear_sole(neutral)
    def group(kind):
        drawings = []
        for i,cel in enumerate(board_cells(name,kind,source,read)):
            peg = SHARK_PEGS[kind][i] if name=='shark' else rear_sole(cel)
            mark = sole.copy()
            scale = SCALE[kind][i//3]
            if kind in ('dribble','instep'):
                mark = np.array(root,dtype=float)
                mark[0] = (298,300,302,301,300,299)[i]-(visor(cel)[0]-peg[0])*scale
            elif kind=='flick':
                # The first two drawings transfer from the walking belt peg
                # to the planted rear sole; the scoop rotates about this foot.
                if i < 2:
                    peg = rear_sole(cel)
                mark = sole
            elif kind=='land' and i>=2:
                peg = rear_sole(cel)
            if kind in VISOR_PATH:
                drawings.append(BalancedPose(cel,np.array(peg),mark,scale,canvas,VISOR_PATH[kind][i]))
            else:
                drawings.append(Drawing(cel,peg,mark,scale,canvas))
        return drawings
    if name=='shark': return shark_performance(group,neutral,expose,root)
    return anvil_performance(group,neutral,expose,root,shield_master(source,art,register))


def ball_and_shield_foley(name,out):
    def track(suffix,seconds,events,level):
        recipe = (seconds,[(tick/60,surface,gain,speed) for tick,surface,gain,speed in events])
        write_wav(out/f'{name}-{suffix}.wav',render(recipe,name+'-entrance-'+suffix,level))
    if name=='shark':
        taps = [(t,'hide',.41,1.49) for t in (0,22,45,67)]
        steps = [(t,'sand',.23,1.06) for t in (7,28,52,74,94)]
        track('in',2.10,taps+steps+[(99,'hide',.56,1.41),(105,'knock',.15,1.32)],-11.5)
        track('knee',.19,[(0,'hide',.50,1.61),(0,'punch',.29,1.76)],-17.0)
        track('out',1.22,[(0,'hide',.30,1.55),(KICK_TICK-3,'swish',.20,1.56),
              (KICK_TICK,'hide',.83,1.18),(KICK_TICK,'punch',.40,1.52),
              (KICK_TICK+9,'sand',.28,1.18),(KICK_TICK+28,'sand',.34,.92)],-9.5)
    else:
        track('in',1.60,[(13,'hide',.23,.85),(20,'rope',.32,1.27),(24,'brass',.43,1.42),
              (30,'hide',.29,.83),(41,'cloth',.24,1.16),(50,'hide',.27,.87),
              (62,'plate',.14,1.11)],-14.0)
        track('out',1.15,[(12,'cloth',.25,1.08),(19,'iron',.33,.96),(24,'rope',.32,.78),
              (UNLODGE_TICK,'gravel',.65,.80),(UNLODGE_TICK,'slab',.38,.76),
              (33,'grit',.32,1.31),(39,'sand',.22,1.48),(45,'plate',.22,.77)],-10.0)
