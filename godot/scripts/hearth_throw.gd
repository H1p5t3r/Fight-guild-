extends RefCounted
## World-space blocking for Hearth's forward and reverse throws. Every contact
## is sampled on the capture clock, including the clean drawing after each smear.
const JOIN := 7
const LIFT := 12
const ARRIVE := 13
const FIRST := 18
const LAST := 25
const FLOOR_TICK := 33
const LEAVE := 36
const FINISH := 40
const GAP := 340.0
static var sheets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_throw.json"))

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
	var step := 5.0 * side * (smoothstep(0,5,t)-smoothstep(8,14,t))
	return clampf(lerpf(origin,home,smoothstep(10,34,t))+step,40,960)

func victim(t: int) -> Vector2:
	if t <= LIFT:
		return Vector2(lerpf(caught,grip,smoothstep(0,7,t)),0)
	var skid_from := landing-direction*38
	if t >= FLOOR_TICK:
		var u := clampf(float(t-FLOOR_TICK)/(FINISH-FLOOR_TICK),0,1)
		return Vector2(lerpf(skid_from,landing,1.0-pow(1.0-u,2.0)),0)
	if not joined:
		var u := float(t-LIFT)/(FLOOR_TICK-LIFT)
		return Vector2(lerpf(grip,skid_from,u),-4*u*(1-u)*(106 if back else 74))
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
		distance = lerpf(.22,.43,u)
		lift = lerpf(first_y,last_y,u)-36*u*(1.0-u)
	else:
		var u := float(t-LAST-1)/(FLOOR_TICK-LAST-1)
		distance = lerpf(.43,1,1.0-pow(1.0-u,1.45))
		lift = last_y*(1.0-u*u)
	return Vector2(lerpf(grip,skid_from,distance),lift)

func chest(t: int) -> Vector2:
	return victim(t)+Vector2(7*side,lerpf(-82,-31,smoothstep(LAST+1,FLOOR_TICK,t)))

func contact(t: int) -> Vector2:
	# Place steel and boots on the near surface of the chest.
	var reach_side := side if t <= LIFT else direction
	return chest(t)+Vector2(-reach_side*15,5 if t == FIRST and not back else -2)

func receiver_turn(t: int) -> float:
	var rise := -.28*smoothstep(LIFT,FIRST,t)
	var recoil := -.30*smoothstep(FIRST,FIRST+2,t) if joined else 0.0
	return direction*(rise+recoil-1.02*smoothstep(LAST,FLOOR_TICK,t))

func hearth_key(t: int) -> String:
	var beat := 0
	if t >= 4: beat = 1
	if t >= 8: beat = 2
	if t >= LIFT: beat = 3
	if t >= (19 if back else 17): beat = 4
	if t >= (29 if back else 27): beat = 5
	return ("reverse" if back else "drive")+str(beat)

func alloy_cel(t: int) -> int:
	if not joined or t < ARRIVE or t >= LEAVE: return -1
	if t < ARRIVE+3: return 0
	if t < FIRST: return 1
	if t <= FIRST+1: return 2
	if t < LAST: return 3
	if t < FLOOR_TICK-2: return 4
	return 5

func partner_sheet() -> Dictionary:
	return sheets["back" if back else "forward"]

func alloy_root(t: int) -> Vector2:
	var sheet := partner_sheet()
	var a := contact(FIRST)-local_point(sheet.frames[2].tip)
	var b := contact(LAST)-local_point(sheet.frames[4].tip)
	if t <= FIRST+1:
		var u := clampf(float(t-ARRIVE)/(FIRST-ARRIVE),0,1)
		var start_at := a+Vector2(-direction*58,63 if back else 52)
		return start_at.lerp(a,1-pow(1-u,1.35))+Vector2.UP*(14*sin(u*PI))
	if t <= LAST+1:
		var u := clampf(float(t-FIRST-1)/(LAST-FIRST-1),0,1)
		return a.lerp(b,u*u)+Vector2(-direction*9,-11)*sin(u*PI)
	var u := clampf(float(t-LAST-1)/(FLOOR_TICK-LAST-1),0,1)
	var floor_at := Vector2(clampf(b.x+direction*45,28,972),-float(sheet.frames[5].sole))
	return Vector2(lerpf(b.x,floor_at.x,u),lerpf(b.y,floor_at.y,u*u))

func local_point(p: Array) -> Vector2:
	return Vector2(float(p[0])*direction,p[1])
