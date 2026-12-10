extends RefCounted
## The local DLC bouts run the roster's Burst and paired normal throws at 60 Hz.
const Model := preload("res://scripts/combat_model.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const Personal := preload("res://scripts/hearth_personal.gd")
const Throw := preload("res://scripts/hearth_throw.gd")
const Study := preload("res://scripts/alloy_controller.gd")
const HOLD := Throw.FINISH
const TECH := 6
const THROW_REACH := 104.0
const THROW_GAP := Throw.GAP
const THROW_DAMAGE := 9
const THROW_DOWN := 42
const BLOCK_RECOVERY := 51
const BLOCKSTUN := 6

class Fighter:
	var charge := Model.BURST_MAX
	var burst_left := 0
	var burst_age := 0
	var gold := false
	var air_blocked := false
	var push := 0.0
	var throw_age := -1
	var back := false
	var throw_face := 1
	var recovery := 0
	var throw_recovery := false
	var protection := 0
	var request := ""
	var pressed := {}

	func busy() -> bool:
		return burst_left > 0 or throw_age >= 0 or recovery > 0

	func invulnerable() -> bool:
		return burst_left > 0 and burst_age <= Model.BURST_STARTUP

var fighters: Array[Fighter] = [Fighter.new(), Fighter.new()]
var owner := -1
var tick := 0
var side := 1
var height := 0.0
var motion := Throw.new()
var throw_assist: Study

func reset(new_match: bool) -> void:
	if throw_assist: throw_assist.end_throw()
	throw_assist = null
	motion.joined = false
	owner = -1
	height = 0
	for i in 2:
		var fresh := Fighter.new()
		if not new_match: fresh.charge = fighters[i].charge
		fighters[i] = fresh

func grab_lock() -> bool:
	if owner >= 0: return true
	for f in fighters:
		if f.throw_age >= 0 or (f.throw_recovery and f.recovery > 0): return true
	return false

func locked(i: int) -> bool:
	return owner >= 0 or fighters[i].busy()

# Input events can arrive in either order before the simulation samples the chord.
func chord(i: int, button: String, down: bool, relative_direction: int) -> String:
	var held := fighters[i].pressed
	if button not in ["drive","punch","kick","Slash","Heavy","burst"]: return ""
	if not down:
		held.erase(button)
		return ""
	held[button] = true
	if button == "burst" or (held.has("drive") and (held.has("punch") or held.has("kick") or held.has("Slash") or held.has("Heavy"))):
		return "burst"
	if button in ["punch","kick"] and relative_direction != 0 and held.has("punch") and held.has("kick"):
		return "back" if relative_direction < 0 else "forward"
	return ""

func request(i: int, action: String, game) -> void:
	var f := fighters[i]
	if owner == 1-i and action in ["back","forward"] and tick < TECH:
		f.request = "tech"
		return
	if locked(i) or game.def_super_lock(): return
	if action == "burst" and (grab_lock() or f.charge < Model.BURST_MAX): return
	if action in ["forward","back"] and (game.def_body(i).air_tick >= 0 or game.def_stun(i) > 0): return
	var g: Ground = game.def_moves(i)
	if g and not g.move.is_empty() and g.tick == 0 and g.move in ["5P","2P","5K","2K","f.S","c.S","5Hs","2S","2Hs","j.P","j.K","j.S","j.Hs"]:
		g.interrupt()
	f.request = action

func cancel(i: int) -> void:
	var f := fighters[i]
	f.throw_age = -1
	f.burst_left = 0
	f.air_blocked = false
	f.recovery = 0
	f.throw_recovery = false
	f.request = ""

func begin_tick(game) -> void:
	var grab_was_locked := grab_lock()
	for i in 2:
		var f := fighters[i]
		f.recovery = maxi(0,f.recovery-1)
		f.protection = maxi(0,f.protection-1)
		if game.def_stun(i) > 0 or game.def_body(i).down_left > 0: f.protection = 5
		if f.burst_left == 0: f.charge = mini(Model.BURST_MAX,f.charge+1)
		if owner == 1-i and f.request == "tech" and tick < TECH:
			game.def_separate(owner,side,132.0)
			throw_assist = null
			owner = -1
			height = 0.0
			for slot in fighters:
				slot.recovery = 10
				slot.throw_recovery = false
				slot.protection = 6
			game.play_foley(preload("res://assets/audio/combat-v2/clash.wav"), -6)
		if not f.request.is_empty() and not locked(i) and not game.def_super_lock():
			var body: Personal = game.def_body(i)
			var neutral: bool = game.def_neutral(i)
			if f.request == "burst" and not grab_was_locked and body.down_left == 0 and f.charge == Model.BURST_MAX and (game.def_stun(i) > 0 or neutral):
				f.gold = game.def_stun(i) == 0
				game.def_interrupt(i)
				game.def_react(i,0,false)
				f.charge = 0
				f.burst_left = Model.BURST_DURATION
				f.burst_age = 0
				f.air_blocked = false
				game.play_foley(preload("res://assets/audio/combat-v2/burst_intake.wav"), -4)
			elif f.request in ["forward","back"] and neutral and game.def_stun(i) == 0 and body.air_tick < 0:
				f.throw_age = 0
				f.throw_face = 1 if game.def_x(1-i) >= game.def_x(i) else -1
				f.back = f.request == "back"
				game.def_interrupt(i)
		f.request = ""
		if f.throw_age >= 0: f.throw_age += 1
		if f.burst_left > 0: f.burst_age += 1
		if not is_zero_approx(f.push):
			var step := clampf(f.push,-35,35)
			game.def_separate(1-i,signi(roundi(step)),absf(game.def_x(i)-game.def_x(1-i))+absf(step))
			f.push -= step

func begin_pair(game, i: int) -> void:
	owner = i
	tick = 0
	side = fighters[i].throw_face
	motion.start(fighters[i].back,side,game.def_x(i),game.def_x(1-i))
	var partner: Study = game.def_assist(i)
	throw_assist = partner if partner and partner.available_for_throw() else null
	cancel(1-i)
	game.def_interrupt(1-i)
	game.def_react(1-i,0,false)
	for f in fighters: f.throw_age = -1
	game.play_foley(preload("res://assets/audio/combat-v2/armor.wav"), -6)

func advance_pair(game) -> void:
	tick += 1
	if tick == Throw.JOIN and throw_assist:
		motion.joined = throw_assist.join_throw()
	var victim := motion.victim(tick)
	var home := motion.hearth_x(tick)
	height = victim.y
	game.def_place(owner,home,victim.x,side)
	var moves: Ground = game.def_moves(owner)
	if moves:
		moves.trace_from = moves.frame().polearm if tick == Throw.LIFT else []
		moves.trace_step = (home-motion.hearth_x(tick-1))*side
		moves.trace_y = 0
		pose(moves,owner)
	if motion.joined:
		if tick == Throw.DEPART-12: throw_assist.pose = "prime"
		if tick == Throw.DEPART-3: throw_assist.pose = "release"
		if tick == Throw.DEPART:
			throw_assist.depart_throw()
			game.play_foley(preload("res://assets/entrances/pitch/smoke-in.wav"),-14)
		if tick >= Throw.ARRIVE and tick <= Throw.LEAVE:
			var partner := motion.alloy_root(tick)
			throw_assist.ax = partner.x
			throw_assist.face = motion.direction
			if tick == Throw.ARRIVE or tick == Throw.LEAVE:
				throw_assist.smoke("pitch",partner.x,"in" if tick == Throw.ARRIVE else "out",motion.direction,partner.y)
		if tick == Throw.LEAVE+3: throw_assist.end_throw()
	game.def_pair_assists()
	# A previously airborne weapon can finish its push while both bodies are captured.
	game.def_place(owner,home,victim.x,side)
	if tick == Throw.LIFT:
		game.contact_feedback(motion.contact(tick),"blunt",false,side,0,"rise")
	elif motion.joined and tick in [Throw.FIRST,Throw.LAST]:
		var last := tick == Throw.LAST
		var arc := "rise"
		if last: arc = "drop" if motion.back else ""
		game.contact_feedback(motion.contact(tick),"body",false,motion.direction,2 if last else 1,arc)
	elif motion.joined and tick == Throw.LAST-3:
		game.play_foley(preload("res://assets/audio/combat-v2/swing_body.wav"),-10)
	if tick == Throw.FLOOR_TICK: game.play_foley(preload("res://assets/audio/combat-v2/land.wav"), -4)
	if tick < HOLD: return
	var i := owner
	owner = -1
	throw_assist = null
	height = 0
	if moves: moves.interrupt()
	game.def_place(i,motion.home,motion.landing,motion.direction)
	game.def_body(1-i).knockdown(THROW_DOWN,0)
	# The receiver has already landed and skidded in the paired animation.
	game.def_body(1-i).down_length = THROW_DOWN + 16
	game.def_react(1-i,THROW_DOWN,false)
	game.def_throw_damage(i,THROW_DAMAGE)
	fighters[i].recovery = 13
	fighters[i].throw_recovery = true

func finish_tick(game, was_air: Array) -> void:
	for i in 2:
		var f := fighters[i]
		if f.burst_left > 0:
			if f.burst_age == Model.BURST_STARTUP:
				var pulse_sound := preload("res://assets/audio/combat-v2/burst_gold.wav") if f.gold else preload("res://assets/audio/combat-v2/burst_blue.wav")
				game.play_foley(pulse_sound,-3)
				f.burst_left -= 1
				burst_pulse(game,i)
			elif f.air_blocked and game.def_body(i).air_tick >= 0: pass
			elif f.air_blocked and was_air[i]: f.burst_left = Model.BURST_AIR_LANDING
			else: f.burst_left -= 1
		if f.throw_age < 0: continue
		if f.throw_age == 4:
			f.throw_age = -1
			f.recovery = 25
			f.throw_recovery = true
		elif f.throw_age in [2,3] and absf(game.def_x(i)-game.def_x(1-i)) <= THROW_REACH:
			var foe := fighters[1-i]
			if game.def_body(1-i).air_tick >= 0 or foe.protection or game.def_stun(1-i) or game.def_body(1-i).down_left or foe.invulnerable(): continue
			if foe.throw_age in [2,3]:
				for slot in fighters:
					slot.throw_age = -1
					slot.recovery = 10
					slot.throw_recovery = false
				game.def_separate(i,f.throw_face,132.0)
				game.play_foley(preload("res://assets/audio/combat-v2/clash.wav"),-6)
				return
			begin_pair(game,i)
			return

func burst_pulse(game, i: int) -> void:
	var f := fighters[i]
	var other := 1-i
	if game.def_super_lock() or grab_lock() or fighters[other].invulnerable() or game.def_body(other).down_left > 0: return
	var delta := Vector2(game.def_x(other)-game.def_x(i),game.def_body(other).y-game.def_body(i).y)
	if delta.length_squared() > 210.0 * 210.0: return
	var blocked: bool = game.def_guard(other)
	var direction := 1 if delta.x >= 0 else -1
	cancel(other)
	game.def_interrupt(other)
	game.def_react(other,BLOCKSTUN if blocked else 28,blocked)
	fighters[other].push = direction * (5.0 if blocked else 210.0)
	if blocked:
		f.air_blocked = game.def_body(i).air_tick >= 0
		f.burst_left = Model.BURST_AIR_LANDING+1 if f.air_blocked else BLOCK_RECOVERY
	elif f.gold: game.def_body(i).meter = Personal.METER_MAX
	game.stop_ticks = maxi(game.stop_ticks,5 if blocked else 8)
	game.contact_feedback(Vector2(game.def_x(other),game.def_body(other).y-82),"blunt",blocked,direction,3)

func pose(moves: Ground, i: int) -> bool:
	var f := fighters[i]
	if owner == i or f.throw_age >= 0:
		var key := motion.hearth_key(tick) if owner == i else ("reverse0" if f.back else "drive0")
		moves.personal_pose("throw-back" if f.back else "throw-forward",key)
		return true
	if f.burst_left > 0:
		var pose_id := 0 if f.burst_age <= 2 else (1 if f.burst_age <= 5 else 2)
		if f.burst_age >= Model.BURST_STARTUP: pose_id = 3 if f.burst_age <= 10 else (4 if f.burst_age <= 18 else 5)
		moves.personal_pose("burst","pose"+str(pose_id))
		return true
	return false
