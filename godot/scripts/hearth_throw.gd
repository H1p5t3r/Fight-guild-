extends RefCounted
## World-space blocking for Hearth's forward and reverse throws. Every contact
## is sampled on the capture clock, including the clean drawing after each smear.
const JOIN := 7
const DEPART := 42
const LIFT := 48
const ARRIVE := 51
const FIRST := 72
const LAST := 104
const FLOOR_TICK := 132
const LEAVE := 146
const FINISH := 160
const GAP := 340.0
static var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_throw.json"))

# Each pair is the first live tick and the drawing to expose. The original
# launch and contact drawings stay on their marks. Both strikes show a clean
# repeat after the smear; each cocking, recoil and landing has its own timing.
const DRIVE := [
	Vector2i(0,0), Vector2i(5,6), Vector2i(11,7), Vector2i(17,1), Vector2i(23,8),
	Vector2i(29,9), Vector2i(34,2), Vector2i(40,10), Vector2i(45,11), Vector2i(LIFT,3),
	Vector2i(55,12), Vector2i(65,13), Vector2i(73,4), Vector2i(85,14), Vector2i(102,15),
	Vector2i(119,16), Vector2i(138,5), Vector2i(151,17)]
const REVERSE := [
	Vector2i(0,0), Vector2i(6,6), Vector2i(12,7), Vector2i(17,1), Vector2i(22,8),
	Vector2i(28,9), Vector2i(34,2), Vector2i(40,10), Vector2i(45,11), Vector2i(LIFT,3),
	Vector2i(56,12), Vector2i(64,13), Vector2i(73,4), Vector2i(84,14), Vector2i(96,15),
	Vector2i(106,14), Vector2i(115,13), Vector2i(124,16), Vector2i(140,5), Vector2i(152,17)]
const KNEE := [
	Vector2i(ARRIVE,6), Vector2i(54,7), Vector2i(56,0), Vector2i(58,8), Vector2i(61,1),
	Vector2i(64,9), Vector2i(67,10), Vector2i(70,11), Vector2i(FIRST,2), Vector2i(77,12),
	Vector2i(84,3), Vector2i(93,13), Vector2i(101,14), Vector2i(LAST,4), Vector2i(112,15),
	Vector2i(121,16), Vector2i(130,5), Vector2i(138,17)]
const CARTWHEEL := [
	Vector2i(ARRIVE,6), Vector2i(54,0), Vector2i(56,7), Vector2i(58,8), Vector2i(61,9),
	Vector2i(65,1), Vector2i(68,10), Vector2i(70,11), Vector2i(FIRST,2), Vector2i(75,18),
	Vector2i(78,19), Vector2i(81,20), Vector2i(84,21), Vector2i(88,22), Vector2i(91,3),
	Vector2i(94,23), Vector2i(96,12), Vector2i(99,13), Vector2i(102,14), Vector2i(LAST,4),
	Vector2i(112,15), Vector2i(122,16), Vector2i(130,5), Vector2i(139,17)]
const RECEIVER_FLIGHT := [
	Vector2i(LIFT,2), Vector2i(FIRST,3), Vector2i(LAST,4), Vector2i(116,5),
	Vector2i(118,6), Vector2i(121,7), Vector2i(124,8), Vector2i(127,9)]

var back := false
var joined := false
var side := 1
var direction := 1
var origin := 0.0
var caught := 0.0
var grip := 0.0
var home := 0.0
var landing := 0.0

func start(reverse: bool, face: int, start_x: float, target_x: float) -> void:
	back = reverse
	joined = false
	side = face
	direction = -side if back else side
	origin = start_x
	caught = target_x
	grip = clampf(origin+side*46,40,960)
	var minimum := 60.0 if direction > 0 else 60.0+GAP
	home = clampf(origin-direction*28,minimum,minimum+880-GAP)
	landing = home+direction*GAP

func hearth_x(t: int) -> float:
	var step := 6.0*side*(smoothstep(0,12,t)-smoothstep(34,LIFT,t))
	return clampf(lerpf(origin,home,smoothstep(37,FLOOR_TICK,t))+step,40,960)

func victim(t: int) -> Vector2:
	if t <= LIFT:
		var brace := side*4.0*(smoothstep(14,29,t)-smoothstep(37,LIFT,t))
		return Vector2(clampf(lerpf(caught,grip,smoothstep(0,18,t))+brace,40,960),0)
	var skid_from := landing-direction*38
	if t >= FLOOR_TICK:
		var u := clampf(float(t-FLOOR_TICK)/(FINISH-FLOOR_TICK),0,1)
		return Vector2(lerpf(skid_from,landing,1.0-pow(1.0-u,2.0)),0)
	if not joined:
		var over_grip := lerpf(grip,skid_from,.16)
		if t <= FIRST:
			var lift := smoothstep(LIFT,FIRST,t)
			return Vector2(lerpf(grip,over_grip,lift),-36.0*lift)
		var u := float(t-FIRST)/(FLOOR_TICK-FIRST)
		return Vector2(lerpf(over_grip,skid_from,u),lerpf(-36,0,u)-4*u*(1-u)*(83 if back else 55))
	# The heel descends from above the reversed launch. Keep its chamber and
	# the hood inside the same combat framing as Hearth's upright billhook.
	var first_y := -76.0 if back else -57.0
	var last_y := -63.0 if back else -80.0
	var distance: float
	var lift: float
	if t <= FIRST+1:
		var u := minf(1.0,float(t-LIFT)/(FIRST-LIFT))
		distance = .22*u
		lift = first_y*u*(2.0-u)
	elif t <= LAST+1:
		var u := minf(1.0,float(t-FIRST-1)/(LAST-FIRST-1))
		distance = lerpf(.22,.43,1.0-pow(1.0-u,1.4))
		lift = lerpf(first_y,last_y,u)-68*u*(1.0-u)
	else:
		var u := float(t-LAST-1)/(FLOOR_TICK-LAST-1)
		distance = lerpf(.43,1,1.0-pow(1.0-u,1.45))
		lift = last_y*(1.0-u*u)
	return Vector2(lerpf(grip,skid_from,distance),lift)

func chest(t: int) -> Vector2:
	return victim(t)+Vector2(7*side,lerpf(-82,-31,smoothstep(LAST+1,FLOOR_TICK,t)))

func at_grip(t: int) -> bool:
	return t <= FIRST and victim(t).y > -28.0

func contact(t: int) -> Vector2:
	# Place steel and boots on the near surface of the chest.
	var reach_side := side if t <= LIFT else direction
	return chest(t)+Vector2(-reach_side*15,5 if t == FIRST and not back else -2)

func receiver_turn(t: int) -> float:
	var rise := -.28*smoothstep(LIFT,FIRST,t)
	var recoil := -.30*smoothstep(FIRST,FIRST+2,t) if joined else 0.0
	return direction*(rise+recoil-1.02*smoothstep(LAST,FLOOR_TICK,t))

func hearth_receiver_turn(t: int) -> float:
	# Her airborne drawings already recoil away from the strike. Roll onto
	# the hip so the boots clear the pitch as the shoulders come down.
	return -receiver_turn(t)*.60

static func exposure(track: Array, t: int) -> int:
	var result: int = track[0].y
	for cue: Vector2i in track:
		if t < cue.x: break
		result = cue.y
	return result

func hearth_key(t: int) -> String:
	return ("reverse" if back else "drive")+str(exposure(REVERSE if back else DRIVE,t))

func alloy_cel(t: int) -> int:
	if not joined or t < ARRIVE or t >= LEAVE: return -1
	return exposure(CARTWHEEL if back else KNEE,t)

func partner_sheet() -> Dictionary:
	return sheets["back" if back else "forward"]

func alloy_root(t: int) -> Vector2:
	var sheet := partner_sheet()
	var a := contact(FIRST)-local_point(sheet.frames[2].tip)
	var b := contact(LAST)-local_point(sheet.frames[4].tip)
	if t <= FIRST+1:
		var u := clampf(float(t-ARRIVE)/(FIRST-ARRIVE),0,1)
		var start_at := Vector2(clampf(a.x-direction*76,28,972),-float(sheet.frames[6].sole))
		return Vector2(lerpf(start_at.x,a.x,u),lerpf(start_at.y,a.y,1.0-pow(1.0-u,1.75)))
	if t <= LAST+1:
		var u := clampf(float(t-FIRST-1)/(LAST-FIRST-1),0,1)
		return a.lerp(b,u*u)+Vector2(-direction*9,-14)*sin(u*PI)
	var u := clampf(float(t-LAST-1)/(FLOOR_TICK-LAST-1),0,1)
	var floor_x := clampf(b.x+direction*45,28,972)
	var cel := exposure(CARTWHEEL if back else KNEE,t)
	var grounded_y := -float(sheet.frames[cel].sole)
	if t >= FLOOR_TICK: return Vector2(floor_x,grounded_y)
	var y := lerpf(b.y,-float(sheet.frames[5].sole),u*u)
	return Vector2(lerpf(b.x,floor_x,u),minf(y,grounded_y))

func local_point(p: Array) -> Vector2:
	return Vector2(float(p[0])*direction,p[1])
