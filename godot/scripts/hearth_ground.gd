extends RefCounted
## Local DLC grounded action clock. Tick one is the first drawing of a move.

const CLOSE_RANGE := 128.0
# One exposure for the pommel check, then step back and turn over the blade.
# Retreat begins after the clean pommel endpoint and ends before the steel lands.
const CLOSE_RETREAT := [-5,-8,-12,-14,-14,-10,-6,-3]
const MOVES := {
	"c.S": {"startup":11, "active":2, "recovery":18, "damage":4, "stop":3, "stun":20, "blockstun":20,
		"second_hit":{"startup":26, "active":3, "damage":6, "stop":4, "stun":27, "blockstun":25}},
	"5K": {"startup":10, "active":3, "recovery":13, "damage":7, "stop":3, "stun":11, "clip":"kick", "keys":[0,6,1,2,2]},
	"2K": {"startup":13, "active":3, "recovery":16, "damage":6, "stop":3, "stun":13, "clip":"kick", "keys":[3,7,4,5,5]},
	"f.S": {"startup":20, "active":3, "recovery":24, "damage":11, "stop":4, "stun":42, "clip":"slash", "keys":[0,1,1,2,3]},
	"5Hs": {"startup":32, "active":5, "recovery":46, "damage":16, "stop":5, "stun":41, "blockstun":10, "clip":"heavy", "keys":[0,4,1,2,3]},
}
# Forward displacement in pitch units on each startup tick. The opening
# stride transfers her weight before the held load and final push into contact.
const FOOTWORK := {
	"f.S": [0,0,0,1,2,2,1,0,0,0,0,0,0,0,0,0,0,0,2,4],
	"5Hs": [0,0,0,1,2,3,3,3,2,1,0,0,0,0,0,0,0,0,0,0,0,1,2,3,3,3,2,1,0,3,7,12],
}
const GUARD_HURT := [[-42,-47,42,0], [-29,-89,23,-43], [-5,-113,22,-83]]
var cels: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_ground.json"))
var anvil_poses: Dictionary
var clip := "neutral"
var key := 0
var idle_ticks := 0
var break_tick := -1
var motion_clock := 0
var travel := 0.0
var direction := 0
var move := ""
var tick := 0
var last_hit := 0
var last_hit_blocked := false
var far_queued := false
var starting_extended := false
var trace_from: Array = []
var trace_step := 0.0
var confirmed: bool:
	get: return last_hit > 0

func _init() -> void:
	for band: Array in cels.swing.smear_bands:
		band[4] = Color.html(band[4])
	var collision: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fighter_collision.json"))
	anvil_poses = collision.fighters[0].poses

func end_of_strikes(m: Dictionary) -> int:
	var last: Dictionary = m.get("second_hit",m)
	return int(last.startup) + int(last.active)

func recovery_complete() -> bool:
	if move.is_empty(): return false
	var m: Dictionary = MOVES[move]
	return tick >= end_of_strikes(m) + int(m.recovery) - 1

func can_call() -> bool:
	return move.is_empty() or recovery_complete() or (confirmed and (move != "5Hs" or not last_hit_blocked))

func can_chain(id: String) -> bool:
	return (move == "f.S" and confirmed and id == "5Hs") or (
		move == "c.S" and last_hit == 2 and tick > int(MOVES["c.S"].second_hit.startup) and id == "f.S")

func start(id: String) -> bool:
	if not MOVES.has(id): return false
	if not move.is_empty() and not recovery_complete() and not can_chain(id):
		return false
	var pole: Array = frame().polearm
	starting_extended = float(pole[1][0])-float(pole[0][0]) > 130
	move = id
	tick = 0
	last_hit = 0
	last_hit_blocked = false
	far_queued = false
	idle_ticks = 0
	break_tick = -1
	direction = 0
	return true

func interrupt() -> void:
	trace_from = []
	trace_step = 0
	move = ""
	tick = 0
	last_hit = 0
	last_hit_blocked = false
	far_queued = false
	idle_ticks = 0
	break_tick = -1
	direction = 0
	clip = "neutral"
	key = 0

func step_motion(delta_x: float, crouched: bool) -> void:
	trace_from = []
	motion_clock += 1
	var next_direction := signi(roundi(delta_x * 1000.0))
	if next_direction != direction:
		travel = 0
	direction = next_direction
	if not is_zero_approx(delta_x):
		idle_ticks = 0
		break_tick = -1
		travel += absf(delta_x)
		clip = "walk" if direction > 0 else "retreat"
		key = floori(travel / (7.0 if direction > 0 else 5.5)) % 6
	elif crouched:
		idle_ticks = 0
		break_tick = -1
		clip = "kick"
		key = 3
	else:
		clip = "neutral"
		const PERIOD := 90
		if idle_ticks >= 3*PERIOD and (idle_ticks-3*PERIOD) % (2*PERIOD) == 0:
			if posmod(hash([motion_clock, 0, "Hearth"]), 100) < 40: break_tick = 0
		if break_tick >= 0:
			key = [3,4,5][FighterArt.idle_key([12,24,16], break_tick)]
			break_tick += 1
			if break_tick >= 52: break_tick = -1
		else:
			key = [0,1,0,2][FighterArt.idle_key([22,17,16,35], idle_ticks % PERIOD)]
		idle_ticks += 1

func swing_pose(name: String) -> void:
	clip = "swing"
	key = cels.swing.names[name]

func close_exposure(m: Dictionary, end_active: int) -> float:
	var withdraw := int(m.startup) + int(m.active)
	if tick < m.startup - 3:
		swing_pose("tip_back" if tick == 1 else "coil")
	elif tick < withdraw:
		clip = "kick"
		key = 0
		if tick >= m.startup: key = 6 if tick == m.startup else 1
	elif tick < m.second_hit.startup:
		var i := tick - withdraw
		if i == 0:
			clip = "kick"
			key = 2
		else:
			var turn := ["draw_in","coil","coil","rear_shoulder","rear_shoulder","crown","crown","crown","crown"]
			swing_pose(turn[mini(i-1,turn.size()-1)])
		if i < CLOSE_RETREAT.size(): return float(CLOSE_RETREAT[i])
	elif tick < end_active:
		clip = "heavy"
		key = 1
	elif tick < end_active+3:
		clip = "heavy"
		key = 2
	elif tick < end_active+6:
		swing_pose("brake")
	else:
		replant(tick-end_active-6)
	return 0.0

func replant(t: int) -> void:
	if t < 2:
		swing_pose("drive")
	elif t < 4:
		swing_pose("draw_up")
	elif t < 6:
		swing_pose("brace")
	elif t < 9:
		swing_pose("settle")
	else:
		clip = "neutral"
		key = 0

func far_exposure(m: Dictionary, end_active: int) -> void:
	if tick < m.startup:
		if tick <= 2 and starting_extended: swing_pose("brake")
		elif tick <= 4 and starting_extended: swing_pose("drive")
		elif tick <= 5: swing_pose("brace" if starting_extended else "settle")
		elif tick <= 8: swing_pose("crown")
		elif tick <= 15: swing_pose("rear_shoulder")
		else: swing_pose("crown")
	elif tick < end_active:
		clip = "slash"
		key = 1
	elif tick < end_active+4:
		clip = "slash"
		key = 2
	elif tick < end_active+7: swing_pose("brake")
	else: replant((tick-end_active-7)*2/3)

func heavy_exposure(m: Dictionary, end_active: int) -> void:
	if tick < m.startup:
		if starting_extended and tick <= 8:
			const FROM_CUT := ["brake","brake","drive","drive","brace","crown","rear_shoulder","coil"]
			swing_pose(FROM_CUT[tick-1])
		elif tick <= 4: swing_pose("tip_back")
		elif tick <= 9: swing_pose("coil")
		elif tick <= 21:
			clip = "heavy"
			key = 0
		elif tick <= 28: swing_pose("rear_shoulder")
		else: swing_pose("crown")
	elif tick < end_active+9:
		clip = "heavy"
		key = 1 if tick < end_active-2 else 2
	elif tick < end_active+16: swing_pose("brake")
	elif tick < end_active+22: swing_pose("drive")
	elif tick < end_active+27: swing_pose("draw_up")
	elif tick < end_active+34: swing_pose("brace")
	elif tick < end_active+int(m.recovery)-1: swing_pose("settle")
	else:
		clip = "neutral"
		key = 0

func pommel_exposure(m: Dictionary, end_active: int) -> void:
	var low := move == "2K"
	var base := 3 if low else 0
	clip = "kick"
	key = base
	if tick <= 2 and not low:
		swing_pose("tip_back" if tick == 1 else "coil")
	elif tick == int(m.startup):
		key = 7 if low else 6
	elif tick > int(m.startup) and tick < end_active:
		key = base + 1
	elif tick >= end_active:
		var recovery_tick := tick - end_active
		if recovery_tick < 4:
			key = base + 2
		elif low:
			key = base
		elif recovery_tick < 7:
			swing_pose("coil")
		elif recovery_tick < 10:
			swing_pose("tip_back")
		else:
			clip = "neutral"
			key = 0

func advance_attack() -> float:
	if far_queued and can_chain("f.S"):
		start("f.S")
	trace_from = frame().polearm if move in ["c.S","f.S","5Hs"] else []
	trace_step = 0.0
	var m: Dictionary = MOVES[move]
	tick += 1
	var end_active := end_of_strikes(m)
	if tick >= end_active + int(m.recovery):
		interrupt()
		return 0.0
	if move == "c.S": return close_exposure(m,end_active)
	if move == "f.S":
		far_exposure(m,end_active)
		var stride: Array = FOOTWORK[move]
		return float(stride[tick-1]) if tick <= stride.size() else 0.0
	if move == "5Hs":
		heavy_exposure(m,end_active)
		var steps: Array = FOOTWORK[move]
		return float(steps[tick-1]) if tick <= steps.size() else 0.0
	pommel_exposure(m,end_active)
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

func confirm_contact(guarded := false) -> Dictionary:
	last_hit_blocked = guarded
	last_hit = strike_number()
	var m: Dictionary = MOVES[move]
	return m.second_hit if last_hit == 2 else m

func hits_rival(x: float, rival_x: float, phase: String, pose: int, facing := 1) -> bool:
	if strike_number() <= last_hit: return false
	var strike := rect(frame().strike, x, facing)
	for body in rival_hurtboxes(rival_x, phase, pose, -facing):
		if strike.intersects(body): return true
	return false

func rival_hurtboxes(x: float, phase: String, pose: int, facing: int) -> Array[Rect2]:
	var sheet := FighterArt.sheet(0, phase)
	var cel: Dictionary = sheet.frames[pose]
	var scale := 150.0 / float(cel.get("body_height", sheet.body_height))
	var boxes: Array[Rect2] = []
	for box: Array in anvil_poses[phase][pose].hurt.values():
		var edges := [(box[0]-cel.pivot[0])*scale, (box[1]-cel.pivot[1])*scale,
			(box[2]-cel.pivot[0])*scale, (box[3]-cel.pivot[1])*scale]
		boxes.append(rect(edges, x, facing))
	return boxes

func takes_hit(x: float, strike: Rect2, facing := 1) -> bool:
	for box: Array in frame().get("hurt", GUARD_HURT):
		if strike.intersects(rect(box, x, facing)): return true
	return false
