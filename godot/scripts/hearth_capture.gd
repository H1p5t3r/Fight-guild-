extends RefCounted
## One confirmed airborne catch. All contacts, attached poses and the drop share this clock.
const STRIKES := {18:5, 32:5, 46:6, 86:19}
const SLAM := 86
const HANDOFF := 53
const FINISH := 101
const DOWN := 69
var owner := -1
var side := 1
var tick := 0
var pin := Vector2.ZERO
var landing := 0.0
var outline: Array = []
var dropped_center := Vector2.ZERO
var dropped_direction := 0.0

func start(player: int, face: int, at: Vector2, profile: Array) -> void:
	outline = profile
	owner = player
	side = face
	pin = at
	tick = 0
	landing = clampf(pin.x+side*53.0,45,955)

func victim_point() -> Vector2:
	if tick < HANDOFF: return pin
	var t := clampf(float(tick-HANDOFF)/(SLAM-HANDOFF),0,1)
	var top := pin + Vector2((landing-pin.x)*.47,-30)
	if t < .49: return pin.lerp(top,sin(t/.49*PI*.5))
	var center := top.lerp(Vector2(landing,-24),pow((t-.49)/.51,1.7))
	# The rotated body reaches the turf with its lowest painted extremity.
	# Preserve the victim's proportions and keep the head above the pitch.
	var bottom := 0.0
	for edge: Array in outline:
		var local := Vector2(-side*edge[0],edge[1])
		bottom = maxf(bottom,local.rotated(rotation()).y)
	center.y = minf(center.y,-bottom)
	return center

func drop_pole(root: Vector2, ends: Array, defender_face: int) -> void:
	var butt := Vector2(ends[0][0]*defender_face,ends[0][1])
	var tip := Vector2(ends[1][0]*defender_face,ends[1][1])
	dropped_center = root+(butt+tip)*.5
	dropped_direction = (tip-butt).angle()

func loose_pole() -> Transform2D:
	var t := clampf(tick/19.0,0,1)
	# Match the receiver's prone drawing on the landing mark.
	var center := Vector2(landing-side*75.186,-18.42)
	var angle := Vector2(-side*220.372,-26.84).angle()
	return Transform2D(lerp_angle(dropped_direction,angle,smoothstep(0,1,t)),
		dropped_center.lerp(center,t*t)+Vector2.UP*10*sin(t*PI))

func rotation() -> float:
	if tick < HANDOFF+5: return 0
	var t := clampf(float(tick-HANDOFF-5)/(SLAM-HANDOFF-5),0,1)
	return side*PI*3.0*smoothstep(0,1,t)

func alloy_pose() -> int:
	if tick < 18: return 0
	if tick < 24: return 1
	if tick < 32: return 0
	if tick < 39: return 2
	if tick < 46: return 0
	if tick < HANDOFF: return 3
	if tick < 62: return 4
	if tick < 72: return 5
	if tick < SLAM: return 6
	return 7 if tick < 94 else 8

func alloy_point() -> Vector2:
	var beat := alloy_pose()
	if beat == 0:
		var from := Vector2(-87,76)
		var to := Vector2(-59,7)
		var t := clampf(tick/17.0,0,1)
		if tick >= 24:
			from = Vector2(-59,7)
			to = Vector2(40,48)
			t = clampf((tick-24)/7.0,0,1)
		if tick >= 39:
			from = Vector2(40,48)
			to = Vector2(-49,37)
			t = clampf((tick-39)/6.0,0,1)
		return pin + Vector2(side,1)*from.lerp(to,smoothstep(0,1,t)) + Vector2.UP*14*sin(t*PI)
	if beat < 4: return pin+Vector2(side*(2 if beat != 2 else -1),0)
	if beat < 7: return victim_point()+Vector2(side*4,0)
	return Vector2(clampf(landing+side*(30+(tick-SLAM)*1.7),25,975),0)

func alloy_rotation() -> float:
	match alloy_pose():
		4: return rotation()
		5: return rotation()-side*PI*.5
		6: return rotation()-side*PI
	return 0
