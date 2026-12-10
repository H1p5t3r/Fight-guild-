extends SceneTree

const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Bout := preload("res://scripts/hearth_bout.gd")
const Ground := Bout.Ground
const Probe := preload("res://tests/hearth_smoke_probe.gd")
var failures := 0
var checks := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(why)

func key(b: Bout, code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	b._input(event)

func step(b: Bout, ticks := 1) -> void:
	for t in ticks: b._physics_process(1.0 / 60)

func place(m: Mirror, gap: float, facing: int) -> void:
	m.reset_round(false, facing)
	for i in 2:
		var sim := m.teams[i].assist
		sim.hearth_x = 500 + (i - .5) * gap * facing
		sim.foe_x = 1000 - sim.hearth_x

func movement(b: Bout, face: int, back: bool, double_tap: bool) -> void:
	b.reset_round(false, face)
	b.calls.hearth_x = 350 if face > 0 else 650
	b.calls.foe_x = b.calls.hearth_x + 400 * face
	var g := b.ground
	var body := g.body
	key(b, KEY_UP)
	step(b, 4)
	check(is_zero_approx(body.y) and not g.can_air_dash(), "Four planted prejump frames")
	step(b, 17)
	check(is_equal_approx(body.y, -84.0), "Hop apex")
	var start := b.calls.hearth_x
	var side := -face if back else face
	var arrow := KEY_RIGHT if side > 0 else KEY_LEFT
	if double_tap:
		key(b, arrow)
		key(b, arrow, false)
		key(b, arrow)
	else:
		if back: key(b, arrow)
		key(b, KEY_SPACE)
	key(b, arrow, false)
	var pause := 8 if back else 10
	check(body.dash_age == 0 and body.dash_pause == pause and body.dash_side == side, "Relative dash via button or double tap")
	step(b, pause)
	check(is_equal_approx(b.calls.hearth_x, start) and is_equal_approx(body.y, -84), "Stationary startup")
	step(b, 4 if back else 5)
	check(is_equal_approx((b.calls.hearth_x-start)*side, 24.0 if back else 36.0), "Very short dash distance")
	var bottom := -INF
	for box in g.hurtboxes(b.calls.hearth_x, face): bottom = maxf(bottom, box.end.y)
	check(-bottom > 150.0 and -bottom < 156.0, "Tucked boots barely clear the 150-unit pillar")
	key(b, KEY_SPACE)
	check(not g.can_air_dash(), "Forward and back spend the same charge")
	step(b, 28)
	check(body.air_tick < 0 and body.y == 0 and not body.dash_used, "Landing restores the air step")

func jumping_heavy_vs_anvil(b: Bout, face: int, block: bool) -> void:
	b.reset_round(false, face)
	b.calls.hearth_x = 400 if face > 0 else 600
	b.calls.foe_x = b.calls.hearth_x + face * 166
	b.attack_age = 45 if block else 60
	key(b, KEY_UP)
	key(b, KEY_I)
	step(b, 4 + 17)
	check(b.ground.confirmed and b.ground.last_hit_blocked == block and b.rival_hp == (1000 if block else 870),
		"Jumping Heavy connects against Anvil and respects his guard")
	key(b, KEY_SPACE)
	step(b, b.stop_ticks + 1)
	check(b.ground.body.dash_age == 1 and b.ground.body.dash_pause == 5,
		"Buffered forward cancel works in the CPU bout")

func normal(m: Mirror, id: String, owner: int, face: int, block: bool) -> void:
	var data: Dictionary = Ground.MOVES[id]
	var index := ["j.P","j.K","j.S","j.Hs"].find(id)
	var gap: float = [99,92,201,166][index]
	place(m, gap, face if owner == 0 else -face)
	var p := m.teams[owner]
	var foe := m.teams[1-owner]
	key(m, KEY_UP if owner == 0 else KEY_W)
	if index in [0,2]: key(m, KEY_W if owner == 0 else KEY_UP)
	var buttons := [KEY_J,KEY_K,KEY_L,KEY_I] if owner==0 else [KEY_V,KEY_F,KEY_G,KEY_H]
	key(m, buttons[index])
	step(m, Ground.Air.PREJUMP + int(data.startup)-1)
	check(p.moves.move == id and p.moves.tick == data.startup-1 and foe.health == 1000, id+" buffered from prejump")
	if block:
		var away := KEY_D if face>0 else KEY_A
		if owner == 1: away = KEY_RIGHT if face>0 else KEY_LEFT
		key(m, away)
	step(m)
	var label := "%s P%d facing %d block %s" % [id, owner+1, face, block]
	check(p.moves.confirmed and p.moves.last_hit_blocked == block and foe.health == 1000-(0 if block else int(data.damage)*10), label+" active contact")
	if not p.moves.confirmed: return
	var ex := p.moves.frame()
	var at := p.assist.hearth_x
	var height := p.moves.body.y
	var frozen := m.stop_ticks
	var side := -face if block else face
	if block:
		var back := KEY_LEFT if face > 0 else KEY_RIGHT
		if owner == 1: back = KEY_A if face > 0 else KEY_D
		key(m, back)
	key(m, KEY_SPACE if owner == 0 else KEY_E)
	step(m, frozen)
	check(ex == p.moves.frame() and p.moves.body.y == height and not p.moves.body.dash_used, label+" hitstop hold")
	var pause := 4 if block else 5
	step(m, pause)
	check(p.moves.move.is_empty() and p.moves.body.dash_age == pause and p.moves.body.dash_pause == pause and is_equal_approx(p.assist.hearth_x,at), label+" half startup")
	step(m)
	check((p.assist.hearth_x-at)*side > 0, label+" first travel frame")

func smoke_trial(track: Array, origin: float, facing: int, dash: int, side: int, cast_at: int) -> Dictionary:
	var g := Ground.new()
	var x := origin if facing > 0 else 1000-origin
	g.body.jump(0)
	var hit := false
	var passed_above := false
	for tick in cast_at + track.size():
		if tick == dash: check(g.air_dash(facing*side, facing, x), "Matchup dash input")
		var delta := g.advance_fighter(0,false,0,facing)
		x += delta
		g.step_motion(delta*facing, false)
		if tick < cast_at: continue
		for hazard: Rect2 in track[tick-cast_at]:
			var hurts := g.hurtboxes(x, facing)
			check(not hurts.is_empty(), "No projectile immunity")
			for hurt in hurts:
				if hurt.intersects(hazard): hit = true
				if hurt.end.x > hazard.position.x and hurt.position.x < hazard.end.x and hurt.end.y <= hazard.position.y:
					passed_above = true
	return {"hit":hit,"above":passed_above,"landed":g.body.air_tick < 0}

func commitments(m: Mirror) -> void:
	place(m, 370, 1)
	var p := m.teams[0]
	key(m, KEY_UP)
	key(m, KEY_I)
	step(m, 4 + int(Ground.MOVES["j.Hs"].startup))
	key(m, KEY_SPACE)
	check(p.moves.move == "j.Hs" and not p.moves.body.dash_used, "A missed billhook cannot cancel")
	key(m, KEY_1)
	check(p.assist.rack.stock("daggers") == 2, "A whiffed jumping Heavy cannot cancel into Use This!")
	while p.moves.body.air_tick >= 0: step(m)
	check(p.moves.move.is_empty() and p.moves.body.landing_lock == 6, "Touchdown ends the attack on the floor")
	for i in 6:
		key(m,KEY_J)
		check(p.moves.move.is_empty(), "Heavy landing recovery")
		step(m)
	key(m,KEY_J)
	check(p.moves.move == "5P", "Normal control returns after six ticks")
	place(m, 300, -1)
	var q := m.teams[1]
	m.pads = [20, 21]
	var button := InputEventJoypadButton.new()
	button.device = 21
	button.pressed = true
	button.button_index = JOY_BUTTON_DPAD_UP
	m._input(button)
	step(m, 16)
	button.button_index = JOY_BUTTON_LEFT_STICK
	m._input(button)
	check(q.moves.body.forward_dash and q.moves.body.dash_age == 0 and not p.moves.body.dash_used, "P2 pad owns its air step")
	key(m, KEY_G)
	check(q.moves.move.is_empty(), "Dash windup is committed")
	step(m, q.moves.body.dash_pause)
	key(m, KEY_G)
	step(m)
	check(q.moves.move == "j.S" and q.moves.body.dash_used, "Attack as the travel begins")
	q.moves.body.knockdown(20,-1)
	check(q.moves.body.dash_age < 0 and q.moves.body.air_tick < 0, "A knockdown clears dash travel")

func smoke() -> void:
	var native := Probe.new()
	check(native.load_error.is_empty(), "Load current Smoke moves")
	for face in [-1,1]:
		for row in [[Probe.Cast.CLOSE_OBSIDIAN,592,23,1], [Probe.Cast.FAR_OBSIDIAN,284,8,-1],
				[Probe.Cast.VENOM_SABRE,480,20,1], [Probe.Cast.FURNACE_CLEAVER,362,5,-1]]:
			native.reset(face)
			check(native.cast(row[0]), "Native Smoke cast")
			var track := []
			for tick in 155:
				native.model.step(0,0)
				track.append(native.attack_boxes())
			var timed := smoke_trial(track,row[1],face,21,row[3],row[2])
			var plain := smoke_trial(track,row[1],face,-1,row[3],row[2])
			var late := smoke_trial(track,row[1],face,27,row[3],row[2])
			var label := "Smoke slot %d facing %d" % [row[0], face]
			check(not timed.hit and timed.above and timed.landed, label+" clears the active move and lands safely")
			check(plain.hit and late.hit, label+" catches an empty hop and a late dash")

func aerial_takeout(m: Mirror) -> void:
	place(m, 201, 1)
	m.teams[1].health = 1
	key(m, KEY_UP)
	key(m, KEY_W)
	key(m, KEY_L)
	step(m, Ground.Air.PREJUMP + int(Ground.MOVES["j.S"].startup))
	var height := m.teams[0].moves.body.y
	check(m.phase == "takeout" and height < 0, "Air-to-air Slash can take the round")
	step(m, 2)
	check(m.teams[0].moves.body.y == height, "Final aerial holds through the slow-motion frame")
	step(m, 1)
	check(m.teams[0].moves.body.y != height, "The winner keeps moving on the slow-motion clock")
	step(m, Bout.TAKEOUT_TICKS + Bout.FALL_TICKS + Bout.DOWN_HOLD - 3)
	check(m.phase == "victory" and m.teams[0].moves.body.y == 0 and m.teams[1].moves.body.y == 0,
		"Both captains land before the victory performance")

func aerial_art(m: Mirror) -> void:
	var g := m.ground
	for clip in ["hop", "air-checks", "air-billhook"]:
		var sheet: Dictionary = g.cels[clip]
		for frame: Dictionary in sheet.frames:
			var ends: Array = frame.polearm
			var length := Bout.Study.xy(ends[0]).distance_to(Bout.Study.xy(ends[1]))
			check(absf(length - 222.0) < .02, "Billhook keeps its full length in "+clip)
			check(maxf(ends[0][1],ends[1][1]) <= 1.25, "The pole stays above the pitch in "+clip)
			check(frame.pivot[1]/sheet.units <= Bout.AIR_HEADROOM, "The overhead camera allowance includes "+clip)
	for button in [KEY_L, KEY_I]:
		place(m, 80, 1)
		key(m, KEY_UP)
		key(m, KEY_W)
		key(m, button)
		step(m, 4 + (13 if button == KEY_L else 17))
		check(g.world_strike(m.calls.hearth_x, 1).position.x > m.calls.hearth_x + 80 and not g.confirmed,
			"A point-blank opponent stays inside the gap in the shaft")
	place(m, 92, 1)
	key(m, KEY_S)
	key(m, KEY_UP)
	key(m, KEY_K)
	step(m, 4 + 8)
	check(g.confirmed and not g.last_hit_blocked and m.teams[1].health == 940, "Standing-height jump-in beats low guard")

func run() -> void:
	var b := Bout.new()
	root.add_child(b)
	b.size = Vector2(1280,720)
	b.set_physics_process(false)
	for face in [-1,1]:
		for back: bool in [false,true]:
			for taps: bool in [false,true]: movement(b, face, back, taps)
		for block: bool in [false,true]: jumping_heavy_vs_anvil(b, face, block)
	b.free()
	var m := Mirror.new()
	root.add_child(m)
	m.size = Vector2(1280,720)
	m.set_physics_process(false)
	for player in 2:
		for face in [-1,1]:
			for block: bool in [false,true]:
				for id in ["j.P","j.K","j.S","j.Hs"]: normal(m, id, player, face, block)
	commitments(m)
	aerial_art(m)
	aerial_takeout(m)
	m.free()
	smoke()
	print("Hearth aerial kit: %d failures / %d checks" % [failures,checks])
	quit(1 if failures else 0)
