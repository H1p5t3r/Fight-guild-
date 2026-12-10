extends RefCounted
## Local DLC grounded action clock. Tick one is the first drawing of a move.

const Personal := preload("res://scripts/hearth_personal.gd")
const Air := preload("res://scripts/hearth_air.gd")
const Alloy := preload("res://scripts/alloy_controller.gd")
const AIR_THROW_KEYS := ["gather","pass","release","release"]
const ENDER := "236S"
const SUPER := "236236S"
const INSTRUCTION := "214214Hs"
const CLOSE_RANGE := 128.0
# One exposure for the pommel check, then step back and turn over the blade.
# Retreat begins after the clean pommel endpoint and ends before the steel lands.
const CLOSE_RETREAT := [-5,-8,-12,-14,-14,-10,-6,-3]
const MOVES := {
	"j.P":{"block_push":7,"startup":6,"active":3,"recovery":9,"damage":3,"stop":3,"stun":12,"blockstun":8,"landing":3,"overhead":true,"surface":"body","clip":"air-checks","load":"jab_load","contact":"jab","brake":"jab_brake"},
	"j.K":{"block_push":8,"startup":8,"active":4,"recovery":13,"damage":6,"stop":3,"stun":15,"blockstun":10,"landing":3,"overhead":true,"surface":"blunt","clip":"air-checks","load":"heel_load","contact":"heel","brake":"heel_brake"},
	"j.S":{"block_push":10,"startup":13,"active":3,"recovery":19,"damage":9,"stop":4,"stun":20,"blockstun":13,"landing":4,"overhead":true,"clip":"air-billhook","load":"slash_load","contact":"slash","brake":"slash_brake"},
	"j.Hs":{"block_push":8,"startup":17,"active":3,"recovery":25,"damage":13,"stop":5,"stun":24,"blockstun":16,"landing":6,"overhead":true,"clip":"air-billhook","load":"heavy_load","contact":"heavy","brake":"heavy_brake"},
	"5P":{"block_push":7,"startup":7,"active":2,"recovery":12,"damage":3,"stop":3,"stun":10,"blockstun":7,"surface":"body"},
	"2P":{"block_push":7,"startup":8,"active":2,"recovery":13,"damage":3,"stop":3,"stun":10,"blockstun":7,"surface":"body"},
	"2S":{"block_push":7,"startup":19,"active":3,"recovery":25,"damage":9,"stop":4,"stun":52,"blockstun":12,"down":52,"low":true},
	"2Hs":{"block_push":3,"startup":24,"active":3,"recovery":32,"damage":13,"stop":5,"stun":38,"blockstun":11},
	ENDER:{"block_push":3,"startup":22,"active":3,"recovery":35,"damage":18,"stop":6,"stun":66,"blockstun":13,"down":66},
	SUPER:{"block_push":2,"startup":12,"active":3,"recovery":44,"damage":7,"stop":5,"stun":18,"blockstun":13},
	"c.S": {"block_push":5,"startup":11, "active":2, "recovery":18, "damage":4, "stop":3, "stun":20, "blockstun":20,
		"second_hit":{"block_push":5,"startup":26, "active":3, "damage":6, "stop":4, "stun":27, "blockstun":25}},
	"5K": {"block_push":8,"startup":10, "active":3, "recovery":13, "damage":7, "stop":3, "stun":11, "clip":"kick", "keys":[0,6,1,2,2]},
	"2K": {"block_push":7,"low":true, "startup":13, "active":3, "recovery":16, "damage":6, "stop":3, "stun":13, "clip":"kick", "keys":[3,7,4,5,5]},
	"f.S": {"block_push":10,"startup":20, "active":3, "recovery":24, "damage":11, "stop":4, "stun":42, "clip":"slash", "keys":[0,1,1,2,3]},
	"5Hs": {"block_push":3,"startup":32, "active":5, "recovery":46, "damage":16, "stop":5, "stun":41, "blockstun":10, "clip":"heavy", "keys":[0,4,1,2,3]},
}
# Forward displacement in pitch units on each startup tick. The opening
# stride transfers her weight before the held load and final push into contact.
const FOOTWORK := {
	ENDER:[0,0,0,0,1,2,3,4,5,6,6,6,6,6,5,4,4,3,3,3,3,4],
	"f.S": [0,0,0,1,2,2,1,0,0,0,0,0,0,0,0,0,0,0,2,4],
	"5Hs": [0,0,0,1,2,3,3,3,2,1,0,0,0,0,0,0,0,0,0,0,0,1,2,3,3,3,2,1,0,3,7,12],
}
const GUARD_HURT := [[-42,-47,42,0], [-29,-89,23,-43], [-5,-113,22,-83]]
var cels: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_ground.json"))
var body := Air.new()
var jump_buffer := ""
var anvil_poses: Dictionary
var clip := "neutral"
var key := 0
var idle_ticks := 0
var break_tick := -1
var motion_clock := 0
var travel := 0.0
var direction := 0
var reaction_length := 0
var reaction_low := false
var move := ""
var tick := 0
var last_hit := 0
var last_hit_blocked := false
var far_queued := false
var starting_extended := false
var trace_from: Array = []
var trace_step := 0.0
var trace_y := 0.0
var air_throw_tick := -1
var air_throw_face := 1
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
	if body.down_left > 0 or body.landing_lock > 0 or air_throw_locked(): return false
	if body.air_tick >= 0:
		if body.air_tick <= Air.PREJUMP or (body.dash_age >= 0 and body.dash_age < body.dash_pause): return false
		return move.is_empty() or recovery_complete() or (move.begins_with("j.") and confirmed)
	return move.is_empty() or recovery_complete() or (confirmed and move not in [SUPER,ENDER] and not blocked_heavy())

func air_throw_locked() -> bool:
	return air_throw_tick >= 0 and air_throw_tick < Alloy.THROW_RELEASE

func call_alloy(assist: Alloy, weapon: String) -> bool:
	if not can_call(): return false
	if not assist.use_this(weapon, assist.foe_x, "live"): return false
	interrupt()
	if body.air_tick >= 0:
		air_throw_face = assist.hearth_face
		air_throw_tick = 0
		assist.pending.air_hand = assist.pack_position()
		personal_pose("air-call", AIR_THROW_KEYS[0])
	return true

func update_throw_hand(assist: Alloy) -> void:
	if air_throw_tick <= 0 or clip != "air-call" or not assist.pending.has("air_hand"): return
	if assist.clock - int(assist.pending.age_zero) >= Alloy.THROW_RELEASE: return
	var palm := Alloy.xy(frame().throw_grip)
	assist.pending.air_hand = Vector2(assist.hearth_x + palm.x * air_throw_face, body.y + palm.y)

func start_reaction(duration: int, crouched: bool) -> void:
	reaction_length = duration
	reaction_low = duration > 0 and body.air_tick < 0 and (crouched or move in ["2P","2K","2S","2Hs"])

func reaction_frame(stun_left: int) -> int:
	var elapsed := maxi(0,reaction_length-stun_left)
	if elapsed < mini(3,maxi(1,reaction_length/3)): return 0
	if stun_left > mini(6,maxi(1,reaction_length/3)): return 1
	return 2

func blocked_heavy() -> bool:
	return move in ["5Hs","2Hs"] and last_hit_blocked

func resolve_button(command: String, low: bool, gap: float) -> String:
	if body.air_tick >= 0:
		return {"punch":"j.P", "kick":"j.K", "Slash":"j.S", "Heavy":"j.Hs"}.get(command, command)
	match command:
		"Slash":
			if body.motion([2,3,6,2,3,6],32): return SUPER
			if body.motion([2,3,6],20): return ENDER
			if low: return "2S"
			if move == "c.S" and confirmed and not recovery_complete(): return "follow.S"
			return "c.S" if gap <= CLOSE_RANGE else "f.S"
		"Heavy":
			if body.motion([2,1,4,2,1,4],32): return INSTRUCTION
			return "2Hs" if low else "5Hs"
		"kick": return "2K" if low else "5K"
		"punch": return "2P" if low else "5P"
	return command

func surface() -> String:
	if move in ["5K","2K"] or (move == "c.S" and last_hit == 1): return "blunt"
	return MOVES[move].get("surface","cut")

func can_chain(id: String) -> bool:
	if move.begins_with("j."): return false
	if not confirmed or move == SUPER or blocked_heavy(): return false
	if id in [SUPER,INSTRUCTION]: return not last_hit_blocked or move != ENDER
	if move == ENDER: return false
	if id == ENDER: return true
	if move in ["5K","2K"] and id == "2S": return true
	return (move in ["f.S","2S"] and id in ["5Hs","2Hs"]) or (
		move == "c.S" and last_hit == 2 and tick > int(MOVES["c.S"].second_hit.startup) and id == "f.S")

func start(id: String) -> bool:
	if body.down_left > 0 or body.landing_lock > 0 or air_throw_locked(): return false
	if id.begins_with("j.") != (body.air_tick >= 0): return false
	if id.begins_with("j.") and MOVES.has(id):
		if body.dash_age >= 0 and body.dash_age < body.dash_pause: return false
		if body.air_tick < Air.PREJUMP:
			jump_buffer = id
			return true
	if id == "follow.S":
		far_queued = move == "c.S" and confirmed
		return far_queued
	if not MOVES.has(id) and id != INSTRUCTION: return false
	if id in [SUPER,INSTRUCTION] and body.meter < Personal.SUPER_COST: return false
	if not move.is_empty() and not recovery_complete() and not can_chain(id):
		return false
	if id == INSTRUCTION:
		body.directions.clear()
		body.meter -= Personal.SUPER_COST
		interrupt()
		return true
	var pole: Array = frame().polearm
	starting_extended = float(pole[1][0])-float(pole[0][0]) > 130
	if id in [ENDER,SUPER]: body.directions.clear()
	if id == SUPER: body.meter -= Personal.SUPER_COST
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
	air_throw_tick = -1
	jump_buffer = ""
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

func can_air_dash() -> bool:
	return not air_throw_locked() and body.air_tick >= Air.DASH_FROM and not body.dash_used and (move.is_empty()
		or (move.begins_with("j.") and (confirmed or recovery_complete())))

func air_dash(side: int, face: int, x: float) -> bool:
	if not can_air_dash(): return false
	body.begin_dash(side, face, x, confirmed and not recovery_complete())
	interrupt()
	personal_pose("hop", "tuck")
	return true

# Tick flight and the attack together. Contact uses the drawing and altitude
# from this same tick, including the last frame before the boots land.
func advance_air() -> float:
	if air_throw_locked():
		air_throw_tick += 1
		trace_y = 0
		return -air_throw_face * Air.BACK_DISTANCE / Alloy.THROW_RELEASE
	air_throw_tick = -1
	var previous_y := body.y
	var travel_x := body.advance()
	trace_y = body.y - previous_y
	if body.air_tick < 0:
		if move.begins_with("j."):
			body.landing_lock = MOVES[move].landing
			interrupt()
		return travel_x
	if body.air_tick > Air.PREJUMP and not jump_buffer.is_empty():
		var id := jump_buffer
		jump_buffer = ""
		start(id)
	if not move.is_empty(): advance_attack()
	return travel_x

func guard_ready() -> bool:
	return air_throw_tick < 0 and move.is_empty() and body.dash_age < 0 and body.landing_lock == 0 and (
		body.air_tick < 0 or body.air_tick > Air.PREJUMP)

func advance_round_end(face: int) -> float:
	if move.is_empty() and body.air_tick < 0 and body.down_left == 0 and body.landing_pose == 0: return 0.0
	var delta := advance_fighter(0, false, 0, face)
	if move.is_empty(): step_motion(delta * face, false)
	else: trace_step = delta * face
	return delta

func advance_fighter(horizontal: int, crouched: bool, stun: int, face: int) -> float:
	if body.air_tick >= 0: return advance_air()
	trace_y = 0.0
	var down := body.down_left > 0
	var locked := body.landing_lock > 0
	var travel_x := body.advance()
	if down or locked: return travel_x
	if not move.is_empty(): return advance_attack() * face
	if stun or crouched: return 0.0
	return horizontal * (1.55 if horizontal * face > 0 else 1.10)

func step_motion(delta_x: float, crouched: bool) -> void:
	trace_from = []
	motion_clock += 1
	if air_throw_tick > 0:
		personal_pose("air-call", AIR_THROW_KEYS[air_throw_tick-1])
		return
	if body.air_tick >= 0 or (body.landing_pose > 0 and is_zero_approx(delta_x)):
		personal_pose("hop", body.hop_pose())
		return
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

func personal_pose(sheet: String, name: String) -> void:
	clip = sheet
	key = cels[sheet].names[name]

func personal_exposure(m: Dictionary, end_active: int) -> void:
	var age := tick-end_active
	if move == ENDER:
		if tick <= 3 and starting_extended: swing_pose("brake")
		elif tick <= 5: personal_pose("stride-cut","gather")
		elif tick <= 12: personal_pose("stride-cut","step")
		elif tick < m.startup: personal_pose("stride-cut","coil")
		elif age < 3: personal_pose("stride-cut","cut")
		elif age < 15: personal_pose("stride-cut","through")
		elif age < 26: personal_pose("stride-cut","withdraw")
		else: replant(age-26)
	elif move == SUPER:
		if tick <= 3: personal_pose("checks","rise_load")
		elif tick < m.startup: personal_pose("thorn","brace")
		elif age < 7: personal_pose("thorn","skewer")
		elif age < 15: personal_pose("thorn","lift")
		elif age < 30: personal_pose("thorn","lower")
		else: replant(age-30)
	elif move in ["5P","2P"]:
		if tick < m.startup or age >= 3:
			if move == "5P": personal_pose("checks","stand")
			else:
				clip = "kick"
				key = 3
		else: personal_pose("checks","jab" if move == "5P" else "duck_jab")
	else:
		var low := move == "2S"
		if tick <= 4: personal_pose("checks","low_load")
		elif tick < m.startup: personal_pose("checks","low_load" if low else "rise_load")
		elif age < 3: personal_pose("checks","low_cut" if low else "rise_cut")
		elif age < 12:
			if low: personal_pose("stride-cut","through")
			else: personal_pose("checks","rise_through")
		elif age < 19: personal_pose("stride-cut","withdraw")
		else: replant(age-19)

func advance_attack() -> float:
	if far_queued and can_chain("f.S"):
		start("f.S")
	trace_from = frame().polearm if move in ["c.S","f.S","5Hs","2S","2Hs","j.S","j.Hs",ENDER,SUPER] else []
	trace_step = 0.0
	var m: Dictionary = MOVES[move]
	tick += 1
	var end_active := end_of_strikes(m)
	if tick >= end_active + int(m.recovery):
		interrupt()
		return 0.0
	if move == "c.S": return close_exposure(m,end_active)
	if move.begins_with("j."):
		if move in ["j.S", "j.Hs"] and tick <= 3: personal_pose("hop", body.hop_pose())
		elif move == "j.Hs" and tick <= 8: personal_pose("air-billhook", "slash_load")
		elif tick < m.startup: personal_pose(m.clip, m.load)
		elif tick < end_active: personal_pose(m.clip, m.contact)
		elif tick < end_active + 5: personal_pose(m.clip, m.brake)
		else: personal_pose("hop", body.hop_pose())
		return 0.0
	match move:
		"f.S": far_exposure(m,end_active)
		"5Hs": heavy_exposure(m,end_active)
		"5K","2K": pommel_exposure(m,end_active)
		_: personal_exposure(m,end_active)
	var steps: Array = FOOTWORK.get(move,[])
	return float(steps[tick-1]) if tick <= steps.size() else 0.0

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
	var strike := world_strike(x, facing)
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

func world_strike(x: float, facing: int) -> Rect2:
	var strike := rect(frame().strike, x, facing)
	strike.position.y += body.y
	return strike

func hurtboxes(x: float, facing: int) -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	if body.down_left > 0: return boxes
	for box: Array in frame().get("hurt", GUARD_HURT):
		var hurt := rect(box, x, facing)
		hurt.position.y += body.y
		boxes.append(hurt)
	return boxes

func takes_hit(x: float, strike: Rect2, facing := 1) -> bool:
	for hurt in hurtboxes(x, facing):
		if strike.intersects(hurt): return true
	return false
