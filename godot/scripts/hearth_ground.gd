extends RefCounted
## Local DLC grounded action clock. Tick one is the first drawing of a move.

const CLOSE_RANGE := 128.0
# One exposure for the pommel check, then step back and turn over the blade.
# Retreat begins after the clean pommel endpoint and ends before the steel lands.
const CLOSE_RETREAT := [-5,-8,-12,-14,-14,-10,-6,-3]
const MOVES := {
	"c.S": {"startup":7, "active":2, "recovery":18, "damage":4, "stop":3, "stun":14, "blockstun":13,
		"second_hit":{"startup":17, "active":3, "damage":6, "stop":4, "stun":21, "blockstun":16}},
	"5K": {"startup":7, "active":3, "recovery":13, "damage":7, "stop":3, "stun":11, "clip":"kick", "keys":[0,6,1,2,2]},
	"2K": {"startup":9, "active":3, "recovery":16, "damage":6, "stop":3, "stun":13, "clip":"kick", "keys":[3,7,4,5,5]},
	"f.S": {"startup":10, "active":3, "recovery":18, "damage":11, "stop":4, "stun":18, "clip":"slash", "keys":[0,4,1,2,3]},
	"5Hs": {"startup":16, "active":5, "recovery":26, "damage":16, "stop":5, "stun":22, "clip":"heavy", "keys":[0,4,1,2,3]},
}
# Forward displacement in pitch units on each startup tick. The opening
# stride transfers her weight before the held load and final push into contact.
const FOOTWORK := {
	"f.S": [1,2,3,2,0,0,0,0,1,3],
	"5Hs": [2,3,4,5,5,5,4,4,3,3,0,0,0,2,4,8],
}
const GUARD_HURT := [[-42,-47,42,0], [-29,-89,23,-43], [-5,-113,22,-83]]
var cels: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_ground.json"))
var anvil_poses: Dictionary
var clip := "neutral"
var key := 0
var idle_ticks := 0
var travel := 0.0
var direction := 0
var move := ""
var tick := 0
var last_hit := 0
var far_queued := false
var confirmed: bool:
	get: return last_hit > 0

func _init() -> void:
	var collision: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fighter_collision.json"))
	anvil_poses = collision.fighters[0].poses

func end_of_strikes(m: Dictionary) -> int:
	var last: Dictionary = m.get("second_hit",m)
	return int(last.startup) + int(last.active)

func recovery_complete() -> bool:
	if move.is_empty(): return false
	var m: Dictionary = MOVES[move]
	return tick >= end_of_strikes(m) + int(m.recovery) - 1

func can_chain(id: String) -> bool:
	return (move == "f.S" and confirmed and id == "5Hs") or (
		move == "c.S" and last_hit == 2 and tick > int(MOVES["c.S"].second_hit.startup) and id == "f.S")

func start(id: String) -> bool:
	if not MOVES.has(id): return false
	if not move.is_empty() and not recovery_complete() and not can_chain(id):
		return false
	move = id
	tick = 0
	last_hit = 0
	far_queued = false
	idle_ticks = 0
	direction = 0
	return true

func interrupt() -> void:
	move = ""
	tick = 0
	last_hit = 0
	far_queued = false
	idle_ticks = 0
	direction = 0
	clip = "neutral"
	key = 0

func step_motion(delta_x: float, crouched: bool) -> void:
	var next_direction := signi(roundi(delta_x * 1000.0))
	if next_direction != direction:
		travel = 0
	direction = next_direction
	if not is_zero_approx(delta_x):
		idle_ticks = 0
		travel += absf(delta_x)
		clip = "walk" if direction > 0 else "retreat"
		key = floori(travel / (7.0 if direction > 0 else 5.5)) % 6
	elif crouched:
		idle_ticks = 0
		clip = "kick"
		key = 3
	else:
		clip = "neutral"
		var t := (idle_ticks + 90) % 232
		if t >= 180:
			key = [3,4,5][FighterArt.idle_key([12,24,16], t-180)]
		else:
			key = [0,1,0,2][FighterArt.idle_key([22,17,16,35], t)]
		idle_ticks += 1

func close_exposure(m: Dictionary, end_active: int) -> float:
	var withdraw := int(m.startup) + int(m.active)
	if tick < withdraw:
		clip = "kick"
		key = 0
		if tick >= m.startup: key = 6 if tick == m.startup else 1
	elif tick < m.second_hit.startup:
		var i := tick - withdraw
		if i < 2:
			clip = "kick"
			key = 2
		elif i < 5:
			clip = "retreat"
			key = i-1
		else:
			clip = "heavy"
			key = 0
		if i < CLOSE_RETREAT.size(): return float(CLOSE_RETREAT[i])
	elif tick < end_active + 9:
		clip = "heavy"
		if tick < end_active:
			key = 4 if tick == m.second_hit.startup else 1
		else:
			key = 2 if tick < end_active+4 else 3
	else:
		clip = "neutral"
		key = 0
	return 0.0

func advance_attack() -> float:
	if far_queued and can_chain("f.S"):
		start("f.S")
	var m: Dictionary = MOVES[move]
	tick += 1
	var end_active := end_of_strikes(m)
	if tick >= end_active + int(m.recovery):
		interrupt()
		return 0.0
	if move == "c.S": return close_exposure(m,end_active)
	clip = m.clip
	var keys: Array = m.keys
	key = keys[0]
	if tick == m.startup:
		key = keys[1]
	elif tick > m.startup and tick < end_active:
		key = keys[3] if move == "5Hs" and tick >= end_active-2 else keys[2]
	elif tick >= end_active:
		key = keys[3] if tick < end_active+5 else keys[4]
		if tick >= end_active + int(m.recovery) - 4:
			clip = "neutral"
			key = 0
	var steps: Array = FOOTWORK.get(move, [])
	if tick <= steps.size():
		var stride_ticks := 4 if move == "f.S" else 10
		if tick <= stride_ticks:
			clip = "walk"
			key = mini(2, floori((tick-1)*3.0/stride_ticks))
		return float(steps[tick-1])
	return 0.0

func frame() -> Dictionary:
	return cels[clip].frames[key]

static func rect(edges: Array, x: float, facing: int) -> Rect2:
	var a := Vector2(x+float(edges[0])*facing, edges[1])
	var b := Vector2(x+float(edges[2])*facing, edges[3])
	return Rect2(a, b-a).abs()

func strike_number() -> int:
	if move.is_empty() or not frame().has("strike"): return 0
	var m: Dictionary = MOVES[move]
	if tick >= m.startup and tick < int(m.startup) + int(m.active): return 1
	if m.has("second_hit") and tick >= m.second_hit.startup and tick < end_of_strikes(m): return 2
	return 0

func confirm_contact() -> Dictionary:
	last_hit = strike_number()
	var m: Dictionary = MOVES[move]
	return m.second_hit if last_hit == 2 else m

func hits_rival(x: float, rival_x: float, phase: String, pose: int, facing := 1) -> bool:
	if strike_number() <= last_hit: return false
	var strike := rect(frame().strike, x, facing)
	var sheet := FighterArt.sheet(0, phase)
	var cel: Dictionary = sheet.frames[pose]
	var scale := 150.0 / float(cel.get("body_height", sheet.body_height))
	for box: Array in anvil_poses[phase][pose].hurt.values():
		var edges := [(box[0]-cel.pivot[0])*scale, (box[1]-cel.pivot[1])*scale,
			(box[2]-cel.pivot[0])*scale, (box[3]-cel.pivot[1])*scale]
		if strike.intersects(rect(edges, rival_x, -facing)): return true
	return false

func takes_hit(x: float, strike: Rect2) -> bool:
	for box: Array in frame().get("hurt", GUARD_HURT):
		if strike.intersects(rect(box, x, 1)): return true
	return false
