extends SceneTree

const Bout := preload("res://scripts/hearth_bout.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1

func press(bout: Bout, code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	bout._input(event)

func ticks(bout: Bout, count: int) -> void:
	for i in count: bout._physics_process(0)

func geometry(g: Ground) -> void:
	for id: String in Ground.MOVES:
		var m: Dictionary = Ground.MOVES[id]
		var blade := id in ["f.S","5Hs"]
		g.interrupt()
		g.start(id)
		for t in range(1, int(m.startup) + int(m.active) + int(m.recovery)):
			g.advance_attack()
			var active: bool = t >= m.startup and t < int(m.startup)+int(m.active)
			for facing in [-1,1]:
				var near_x: float = 80 * facing
				var far_x: float = (202 if blade else 108) * facing
				check(g.hits_rival(0,near_x,"ready",0,facing) == (active and not blade), id+" inner edge")
				check(g.hits_rival(0,far_x,"ready",0,facing) == active, id+" active-only contact")
				check(not g.hits_rival(0,350*facing,"ready",0,facing), id+" beyond tip")
			if t == m.startup:
				var smear := g.frame()
				var solid: Dictionary = g.cels[g.clip].frames[m.keys[2]]
				check(smear.pivot == solid.pivot and smear.strike == solid.strike and smear.hurt == solid.hurt, id+" held endpoint")
		check(g.recovery_complete() and g.start(id), id+" next actionable tick")
	var heavy: Array = g.cels.heavy.frames
	check(heavy[2].strike[1] > heavy[1].strike[1] and heavy[2].strike != heavy[1].strike, "Heavy lower active key")

func pad_inputs(bout: Bout) -> void:
	bout.reset_round(false)
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 0.85
	bout._input(trigger)
	check(bout.ground.move == "f.S", "Left trigger selects far Slash")
	bout.ground.interrupt()
	bout._input(trigger)
	check(bout.ground.move.is_empty(), "Held trigger cannot repeat an attack")
	trigger.axis_value = 0
	bout._input(trigger)
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 0.9
	bout._input(trigger)
	check(bout.ground.move == "5Hs", "Right trigger selects heavy")
	bout.ground.interrupt()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	bout._input(pad)
	check(bout.ground.move == "5K", "A selects standing pommel in a fight")

func contact(bout: Bout, id: String, code: Key, distance: int, shield := false) -> void:
	bout.reset_round(false)
	bout.calls.foe_x = bout.calls.hearth_x + distance
	bout.attack_age = 60 if shield else 0
	if id == "2K": press(bout, KEY_DOWN)
	press(bout, code)
	var m: Dictionary = Ground.MOVES[id]
	ticks(bout, m.startup)
	var blocked := shield and id != "2K"
	check(bout.ground.confirmed and bout.blocked == blocked, id+" confirmed and guard resolved")
	check(bout.rival_hp == (100 if blocked else 100 - int(m.damage)), id+" damage")
	var clock := bout.calls.clock
	var key := bout.ground.key
	ticks(bout,m.stop)
	check(bout.calls.clock == clock and bout.ground.key == key and bout.ground.tick == m.startup, id+" frozen contact")
	ticks(bout,1)
	check(bout.ground.key == m.keys[2], id+" clean contact after hitstop")

func run() -> void:
	var bout := Bout.new()
	bout.size = Vector2(1280,720)
	root.add_child(bout)
	bout.set_physics_process(false)
	geometry(bout.ground)
	pad_inputs(bout)
	contact(bout,"5K",KEY_K,100)
	contact(bout,"2K",KEY_K,100,true)
	contact(bout,"5K",KEY_K,100,true)
	contact(bout,"5Hs",KEY_I,208)
	contact(bout,"f.S",KEY_L,208,true)
	press(bout,KEY_I)
	ticks(bout,1)
	check(bout.ground.move == "5Hs" and bout.ground.tick == 1, "Confirmed f.S cancels into heavy on block")
	bout.reset_round(false)
	bout.attack_age = 0
	bout.calls.foe_x = bout.calls.hearth_x+205
	press(bout,KEY_L)
	ticks(bout,10)
	press(bout,KEY_1)
	ticks(bout,5)
	check(bout.ground.move == "" and bout.calls.phase == "action" and bout.sample.stock.daggers == 1,
		"Hitstop-buffered Use This releases Hearth and spends one weapon")
	bout.reset_round(false)
	bout.attack_age = 0
	bout.calls.foe_x = bout.calls.hearth_x+82
	press(bout,KEY_L)
	ticks(bout,12)
	press(bout,KEY_1)
	press(bout,KEY_I)
	check(bout.ground.move == "f.S" and not bout.ground.confirmed and bout.calls.phase == "perch", "Shaft whiff locks recovery")
	bout.reset_round(false)
	ticks(bout,113)
	check(bout.ground.clip == "neutral" and bout.ground.key == 4, "Idle break flexes the upper hand")
	var x := bout.calls.hearth_x
	bout.calls.foe_x = x + 245
	press(bout,KEY_LEFT)
	ticks(bout,24)
	check(bout.calls.hearth_x < x and bout.ground.clip == "retreat" and bout.ground.key != 0, "Retreat interrupts idle break")
	press(bout,KEY_LEFT,false)
	press(bout,KEY_RIGHT)
	ticks(bout,16)
	check(bout.ground.clip == "walk" and bout.ground.key != 0, "Forward step advances by distance")
	press(bout,KEY_2)
	var origin: float = bout.calls.pending.origin
	ticks(bout,4)
	check(bout.calls.pending.origin == origin and bout.calls.hearth_x != origin, "Released weapon keeps its cast origin")
	press(bout,KEY_RIGHT,false)
	press(bout,KEY_LEFT)
	var delivered := false
	for t in 580:
		ticks(bout,1)
		if bout.calls.deliveries > 0:
			delivered = true
			break
	check(delivered and bout.sample.stock.scythe == 1, "Delivery finds the moving rack")
	check(bout.calls.hearth_x >= 60 and bout.calls.foe_x >= bout.calls.hearth_x+80, "Wall and pushbox limits")
	print("Hearth ground: %d failures" % failures)
	quit(1 if failures else 0)

func _initialize() -> void:
	run.call_deferred()
