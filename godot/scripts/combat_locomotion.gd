class_name CombatLocomotion
extends RefCounted

# Visual history follows the same replay window as combat cues. Distance comes
# from resolved roots, never wall-clock time or absolute position on the stage.
# No part of this history is included in gameplay state/collision/checksums.
const HISTORY := 360
const SAMPLE_FIELDS := {0: "x", 1: "y", 2: "facing", 4: "move", 6: "stun", 7: "guarding", 12: "raw", 13: "character", 16: "faultless", 17: "blockReaction", 31: "reaction", 39: "vx", 40: "running", 41: "dashTicks", 51: "landingTime", 62: "prejumpTime", 64: "counterSlowHeld", 68: "dashKind", 69: "dashAge", 81: "stance", 91: "attackSerial", 92: "pairRecovery", 98: "displayMove", 70: "airDashUsed", 90: "dashPause", 116: "dashDirection"}
var frames := {}
var latest := -1

func reset() -> void:
	frames.clear()
	latest = -1

static func free_ground(f: Dictionary) -> bool:
	return int(f.y) == 0 and int(f.move) < 0 and int(f.get("displayMove", -1)) < 0 and int(f.stun) == 0 and int(f.reaction) == 0 and int(f.pairRecovery) == 0 and int(f.prejumpTime) == 0 and int(f.landingTime) == 0 and int(f.faultless) == 0 and not (int(f.guarding) and int(f.blockReaction)) and not (int(f.raw) & 4)

static func mode(f: Dictionary) -> String:
	if not free_ground(f) or int(f.vx) == 0: return ""
	if int(f.dashTicks) > 0: return "" # Dash drawings use their saved action age.
	var forward := int(f.vx) * int(f.facing) > 0
	if int(f.character) == 1:
		return "hammer_back" if not forward else "hammer_run" if int(f.running) else "hammer_walk"
	if int(f.character) == 3 and int(f.stance) != 0:
		return "tapper_forward" if forward else "tapper_back"
	return ""

static func stride(mode_name: String, profile: Dictionary) -> int:
	# These are distances between drawings in the registered cycles. Editing
	# travel speed must change footfall cadence, not shrink the drawn stride.
	match mode_name:
		"hammer_walk": return 1600
		"hammer_run": return 3000
		"hammer_back": return 1250
		"tapper_forward": return 600
		"tapper_back": return 500
	return maxi(1, int(profile.walkSpeed) * 5)

static func standing_clock(state: Dictionary, prior: Dictionary, frame: int, player: int) -> void:
	var catalog := PoseTransitions.catalog(int(state.character))
	var gesture_length := int(catalog.idle_break.period)
	var gesture_tick := int(prior.get("break_tick", -1))
	if gesture_tick >= 0 and gesture_tick + 1 < gesture_length:
		state.break_tick = gesture_tick + 1
		return
	var elapsed := int(prior.get("quiet_tick", -1)) + 1
	var period := int(catalog.idle.stand.period)
	if elapsed >= 3 * period and (elapsed - 3 * period) % (2 * period) == 0:
		# One reproducible draw per eligible boundary. Rewinding or rendering
		# the same tick twice must choose the same gesture for this fighter.
		if posmod(hash([frame, player, int(state.character), int(state.serial)]), 100) < 40:
			state.break_tick = 0
			return
	state.quiet_tick = elapsed

func capture(frame: int, frozen: bool, core: FightCore, previous_x: Array, profiles: Array) -> void:
	if frame <= latest:
		for key in frames.keys():
			if int(key) >= frame: frames.erase(key)
	var previous: Array = frames.get(frame - 1, [{}, {}])
	var result := []
	for player in 2:
		var f := {}
		for field in SAMPLE_FIELDS: f[SAMPLE_FIELDS[field]] = core.read_value(player, field)
		var prior: Dictionary = previous[player]
		if frozen or int(f.counterSlowHeld) != 0:
			result.append(prior.duplicate(true))
			continue
		var current := mode(f)
		var state := {"character": f.character, "mode": current, "key": 0, "distance": 0, "settle": 0}
		var compatible := int(prior.get("character", -1)) == int(f.character)
		DashEffects.capture(state, prior if compatible else {}, f, int(previous_x[player]))
		state.action = int(f.move)
		state.serial = int(f.attackSerial)
		state.chained = false
		if compatible and int(f.move)>=0:
			var same := int(prior.get("action",-1))==int(f.move) and int(prior.get("serial",-1))==int(f.attackSerial)
			state.chained = bool(prior.get("chained",false)) if same else int(prior.get("action",-1))>=0
		if not current.is_empty():
			# Enter on a grounded contact key. Subsequent keys reflect distance
			# actually covered, so acceleration and corner obstruction stay legible.
			if compatible and prior.get("mode", "") == current:
				var spacing := stride(current, profiles[player])
				var travelled := absi(int(f.x) - int(previous_x[player]))
				var distance := int(prior.distance) + travelled
				state.key = (int(prior.key) + distance / spacing) % (4 if current.begins_with("tapper") else 8)
				state.distance = distance % spacing
				if travelled == 0:
					# A wall/opponent can stop roots while requested run velocity
					# remains nonzero. Plant a contact; never freeze a flight key.
					state.key = 0 if current.begins_with("tapper") or int(state.key) < 4 else 4
					state.distance = 0
		elif compatible and free_ground(f) and int(f.dashTicks) == 0:
			if not str(prior.get("mode", "")).is_empty():
				state.settle = 2
			elif int(prior.get("settle", 0)) > 0:
				state.settle = int(prior.settle) - 1
		if free_ground(f) and int(f.vx) == 0 and int(f.dashTicks) == 0 and int(f.raw) == 0 and int(state.settle) == 0:
			if int(f.character) != 3 or int(f.stance) == 0:
				standing_clock(state, prior if compatible else {}, frame, player)
		result.append(state)
	frames[frame] = result
	frames.erase(frame - HISTORY)
	latest = frame

func at(frame: int, player: int) -> Dictionary:
	return frames.get(frame - 1, [{}, {}])[player]
