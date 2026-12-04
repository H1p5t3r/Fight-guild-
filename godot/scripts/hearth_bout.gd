extends Control
## Local DLC bout on Tideforge. Acting and weapon calls share the pitch and clock.

signal finished
const Study := preload("res://scripts/alloy_controller.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const FieldArt := preload("res://scripts/hearth_field_art.gd")
const WEAPONS := ["daggers", "scythe", "hatchet", "broadsword"]
const DAMAGE := [16, 21, 24, 27]
const MAX_HP := 100
const AREA := Study.AREA
const ANVIL_REACH := 110.0
const STRIDE := [0, 7, 14, 22, 29, 36]
const HANDOFF := [44, 51, 58, 68, 78, 180]
const LOSS := [0, 10, 19, 31, 41, 50, 74, 92]
const CATCH := [0, 14, 23, 32, 41, 56, 72, 90]
const TURN := [0, 14, 26, 44]
const CHECK := [52, 62, 76, 99]

var ground := Ground.new()
var left := false
var right := false
var stop_ticks := 0
var normal_stun := 0
var blocked := false
var buffered := ""
var triggers := {}
var recoil := "chest"
var stun_duration := 0
var art := FieldArt.new()
var calls: Study
var sample: Dictionary
var anvil := Sprite2D.new()
var phase := "arrival"
var age := 0
var hp := MAX_HP
var rival_hp := MAX_HP
var effects_gain := 0.65
var foley := AudioStreamPlayer.new()
var guard := false
var attack_age := -1
var score := MatchScore.new()
var caption := Label.new()
var hint := Label.new()
var bars: Array[ProgressBar] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(foley)
	art.canvas = self
	art.load_match_art()
	add_child(anvil)
	anvil.hide() # Draw the current rival cel between the gameplay layers.
	for side in 2:
		var bar := ProgressBar.new()
		bar.position = Vector2(52 + side * 674, 50)
		bar.size = Vector2(500, 19)
		bar.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("ef832e") if side == 0 else Color("d2bd86")
		bar.add_theme_stylebox_override("fill", fill)
		var track := StyleBoxFlat.new()
		track.bg_color = Color("252735")
		bar.add_theme_stylebox_override("background", track)
		bars.append(bar)
		add_child(bar)
		var nameplate := Label.new()
		add_child(nameplate)
		nameplate.position = Vector2(bar.position.x, 15)
		nameplate.add_theme_constant_override("outline_size", 4)
		nameplate.text = "Hearth" if side == 0 else "Anvil"
		nameplate.add_theme_font_override("font", GuildTheme.SEMIBOLD)
		nameplate.add_theme_font_size_override("font_size", 26)
	caption.add_theme_constant_override("outline_size", 5)
	add_child(caption)
	caption.position = Vector2(70, 88)
	caption.size = Vector2(1140, 44)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 30)
	hint.add_theme_constant_override("outline_size", 4)
	add_child(hint)
	hint.position = Vector2(52, 645)
	hint.add_theme_font_size_override("font_size", 20)
	get_window().focus_exited.connect(release_directions)
	reset_round(true)

func release_directions() -> void:
	left = false
	right = false
	guard = false
	triggers.clear()

func reset_round(entrance: bool) -> void:
	calls = Study.new(art.data, AREA)
	art.study = calls
	sample = calls.next_frame()
	hp = MAX_HP
	rival_hp = MAX_HP
	release_directions()
	stop_ticks = 0
	normal_stun = 0
	blocked = false
	buffered = ""
	ground.interrupt()
	attack_age = -1
	age = 0
	phase = "arrival" if entrance else "fight"
	update_hud()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finished.emit()
		return
	if phase == "fight" and event.is_action("ui_left"):
		left = event.is_pressed()
	if phase == "fight" and event.is_action("ui_right"):
		right = event.is_pressed()
	if event.is_action("ui_down"):
		guard = event.is_pressed()
	if phase == "fight" and event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var held: bool = event.axis_value > 0.5
		if held and not triggers.get(event.axis, false):
			request_normal("Slash" if event.axis == JOY_AXIS_TRIGGER_LEFT else "5Hs")
		triggers[event.axis] = held
		get_viewport().set_input_as_handled()
		return
	if event.is_echo() or not event.is_pressed(): return
	if phase == "fight":
		var normal := ""
		if event is InputEventKey:
			normal = {KEY_K:"2K" if guard else "5K", KEY_L:"Slash", KEY_I:"5Hs"}.get(event.keycode, "")
		elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
			normal = "2K" if guard else "5K"
		if not normal.is_empty():
			request_normal(normal)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_accept"):
		if phase == "arrival":
			start_fighting()
		elif phase in ["loss", "catch", "turn"] and age >= 118:
			var rematch := score.finished()
			if rematch: score.reset()
			reset_round(rematch)
		get_viewport().set_input_as_handled()
		return
	if phase != "fight": return
	var index := -1
	if event is InputEventKey:
		index = event.keycode - KEY_1
	elif event is InputEventJoypadButton:
		index = [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER].find(event.button_index)
	if index >= 0 and index < WEAPONS.size():
		if ground.move.is_empty() or ground.recovery_complete() or ground.confirmed:
			if stop_ticks > 0:
				buffered = WEAPONS[index]
			else:
				call_weapon(WEAPONS[index])
		get_viewport().set_input_as_handled()

func request_normal(id: String) -> void:
	if id == "Slash":
		if ground.move == "c.S" and ground.confirmed and not ground.recovery_complete():
			ground.far_queued = true
			return
		id = "c.S" if calls.foe_x - calls.hearth_x <= Ground.CLOSE_RANGE else "f.S"
	if stop_ticks == 0:
		ground.start(id)
	elif ground.can_chain(id):
		buffered = id

func call_weapon(id: String) -> void:
	if calls.use_this(id, calls.foe_x):
		ground.interrupt()

func start_fighting() -> void:
	phase = "fight"
	age = 0
	update_hud()
	queue_redraw()

func _physics_process(_delta: float) -> void:
	if phase == "fight" and stop_ticks > 0:
		stop_ticks -= 1
		return
	age += 1
	if phase == "arrival" and age == 190:
		play_foley(preload("res://assets/audio/victories/tap.wav"))
	if (phase == "loss" and age == 31) or (phase == "catch" and age == 23) or (phase == "turn" and age == 52):
		play_foley(preload("res://assets/entrances/pitch/smoke-in.wav"))
	if phase == "arrival" and age >= 226:
		start_fighting()
	elif phase == "fight":
		fight_tick()
	update_hud()
	queue_redraw()

func play_foley(sound: AudioStream) -> void:
	if effects_gain <= 0: return
	foley.stream = sound
	foley.volume_db = linear_to_db(effects_gain)
	foley.play()

func step_hearth(distance: float) -> void:
	calls.hearth_x = clampf(calls.hearth_x + distance, 60, minf(850, calls.foe_x - 80))

func fight_tick() -> void:
	if ground.recovery_complete(): ground.interrupt()
	if not buffered.is_empty():
		if Ground.MOVES.has(buffered):
			ground.start(buffered)
		else:
			call_weapon(buffered)
		buffered = ""
	if ground.move.is_empty():
		var drive := int(right) - int(left)
		var previous := calls.hearth_x
		if not guard:
			var stride := 1.55 if drive > 0 else 1.10
			step_hearth(drive * stride)
		ground.step_motion(calls.hearth_x - previous, guard)
	else:
		var before := calls.hearth_x
		var step := ground.advance_attack()
		step_hearth(step)
		ground.trace_step = calls.hearth_x - before
		if step < 0 and ground.confirmed:
			# At Hearth's wall the catching opponent absorbs unused recoil.
			var remainder := calls.hearth_x - before - step
			calls.foe_x = minf(975, calls.foe_x + remainder)
	var post_hit := calls.clock - calls.contact_at
	if normal_stun > 0:
		normal_stun -= 1
	elif post_hit >= 12:
		calls.pushed = false
		if attack_age < 0:
			calls.foe_x = move_toward(calls.foe_x, calls.hearth_x + 94, 1.35)
			if calls.foe_x <= calls.hearth_x + 95: attack_age = 0
		else:
			attack_age += 1
	# Resolve the fixed swing against the opponent's position on its contact tick.
	if calls.active != null and calls.clock - calls.strike_start == calls.beat(calls.active.kind, "contact"):
		var distance := (calls.foe_x - calls.ax) * calls.face
		calls.outcome = "whiff"
		if distance >= 22 and distance <= 128:
			calls.outcome = "block" if rival_stance()[0] == "block" else "hit"
	sample = calls.next_frame()
	# Anvil's grounded pushbox keeps his place on the far side of Hearth.
	calls.foe_x = clampf(calls.foe_x, calls.hearth_x + 80, 975)
	if calls.contact_at == calls.clock - 1:
		rival_hp = maxi(0, rival_hp - DAMAGE[WEAPONS.find(sample.attack)])
		attack_age = -1
		if rival_hp == 0:
			end_round(true)
			return
	if not ground.move.is_empty():
		var stance := rival_stance()
		if ground.hits_rival(calls.hearth_x, calls.foe_x, stance[0], stance[1]):
			var move_data := ground.confirm_contact()
			blocked = stance[0] == "block" and ground.move != "2K"
			stop_ticks = move_data.stop
			normal_stun = int(move_data.get("blockstun",7)) if blocked else int(move_data.stun)
			stun_duration = normal_stun
			recoil = "legs" if ground.move == "2K" else "chest"
			if not blocked: rival_hp = maxi(0, rival_hp - int(move_data.damage))
			attack_age = -1
			if rival_hp == 0:
				end_round(true)
				return
	if attack_age == 32:
		# One swing hits the first exposed body in front of Anvil.
		var reach := calls.foe_x - float(sample.x)
		if sample.vulnerable and reach >= 0 and reach <= ANVIL_REACH and sample.x >= calls.hearth_x:
			calls.confirm_opponent_hit(sample)
		elif calls.foe_x - calls.hearth_x <= ANVIL_REACH and ground.takes_hit(calls.hearth_x,
				Rect2(calls.foe_x - ANVIL_REACH, -105, ANVIL_REACH, 84)):
			var guarding := guard and ground.move.is_empty()
			hp = maxi(0, hp - (2 if guarding else 10))
			ground.interrupt()
		if hp == 0:
			end_round(false)
			return
	if attack_age >= 86: attack_age = -1

func end_round(won: bool) -> void:
	score.record(0 if won else 1)
	phase = ("catch" if hp * 2 <= MAX_HP else "turn") if won else "loss"
	age = 0
	update_hud()

func update_hud() -> void:
	bars[0].value = hp
	bars[1].value = rival_hp
	if phase == "arrival":
		caption.text = ""
		if age >= HANDOFF[4] and age < 123: caption.text = "Hearth: Give me my pole, lad."
		if age >= 123 and age < 180: caption.text = "Anvil: Take your time, Hearth."
		hint.text = "Enter / A   Skip entrance"
	elif phase == "fight":
		caption.text = "Scrum %d" % score.next_number() if age < 50 else ""
		if sample.down_age >= 0:
			var ticks_left := Study.KNOCKDOWN_TICKS - int(sample.down_age)
			caption.text = "Alloy down   %.1f s" % (ceilf(ticks_left / 6.0) / 10.0)
		hint.text = "← →  Walk     ↓  Guard / low Kick     K / A  Kick     L / LT  Slash     I / RT  Heavy     1–4 / X, Y, LB, RB  Call     Esc  Leave\nRack"
		for i in WEAPONS.size(): hint.text += "     %s ×%d" % [WEAPONS[i].capitalize(), sample.stock[WEAPONS[i]]]
	else:
		caption.text = "%s wins   ·   %d – %d" % ["Anvil" if phase == "loss" else "Hearth", score.wins[0], score.wins[1]]
		hint.text = ""
		if age >= 118: hint.text = "Enter / A   " + ("Rematch" if score.finished() else "Next scrum") + "       Esc   Leave"

func key(starts: Array, t: int) -> int:
	return maxi(0, starts.bsearch(t, false) - 1)

func _draw() -> void:
	if sample.is_empty(): return
	var rival_x := calls.foe_x
	if phase in ["turn", "catch", "loss"]:
		# Carry the last recoil into an open mark so Alloy can guard or kneel
		# at the opponent’s wrist even after a close-range finishing hit.
		var clearance := 296.0 if phase == "turn" else 224.0
		rival_x = lerpf(rival_x, maxf(rival_x, calls.hearth_x + clearance), smoothstep(0, 30, age))
	var camera := ArenaStage.camera({"players":[{"x":calls.hearth_x * 100},{"x":rival_x * 100}]}, size)
	if phase in ["turn", "catch", "loss"]:
		camera.zoom *= lerpf(1.0, 0.87, smoothstep(0, 30, age))
	var units := size.x * float(camera.zoom) / 1000.0
	var zero := Vector2(size.x * (0.5 - camera.center * camera.zoom), ArenaStage.floor_line(size))
	var hearth := zero + Vector2.RIGHT * calls.hearth_x * units
	var rival := zero + Vector2.RIGHT * rival_x * units
	var seat := Study.perch_projection(art.standby, AREA, size, camera)
	ArenaStage.draw(self, false, AREA, camera.center, camera.zoom)
	if phase == "fight":
		draw_play(hearth, rival, zero, units, seat, Study.rear_offset(size, camera))
	else:
		draw_rival(rival, units)
		if phase != "arrival":
			var departure: int = {"catch":23, "turn":52, "loss":31}[phase]
			var lane := Study.rear_offset(size, camera)
			if age < departure and sample.plane == "seat":
				art.show_perch(sample, seat)
			if age >= departure and age < departure+12 and sample.plane != "hidden":
				art.smoke_cel({"age":age-departure, "x":sample.x, "kind":"out", "direction":sample.face, "plane":sample.plane}, seat, zero, units, lane)
		match phase:
			"arrival":
				if age < HANDOFF[0]:
					var walk_x := lerpf(-100, 0, float(age) / HANDOFF[0])
					art.acting_cel("stride", key(STRIDE, age), hearth + Vector2.RIGHT * walk_x*units, units)
				elif age < 190:
					art.acting_cel("handoff", key(HANDOFF, age), hearth, units)
				else:
					art.acting_cel("stacked-polearm", 0, hearth, units)
					if age < 206:
						art.smoke_cel({"age":age-190, "x":calls.hearth_x-55, "kind":"out", "direction":1, "plane":"pitch"}, seat, zero, units)
					if age >= 202: art.show_perch(sample, seat)
			"loss": art.acting_cel(phase, key(LOSS, age), hearth, units)
			"catch": art.acting_cel(phase, key(CATCH, age), hearth, units)
			"turn":
				art.acting_cel(phase, key(TURN, age), hearth, units)
				if age >= CHECK[0]:
					var check_key := 6 if age >= 112 else 4 + key(CHECK, age)
					art.acting_cel(phase, check_key, rival-Vector2.RIGHT*132*units, units)

func rival_stance() -> Array:
	if normal_stun > 0:
		return ["block" if blocked else "ready", 0]
	if attack_age >= 60:
		return ["block", 0]
	if attack_age >= 0 and attack_age < 48:
		return ["windup" if attack_age < 32 else "active", 0]
	if attack_age < 0:
		return ["walk", (age / 9) % FighterArt.sheet(0,"walk").frames.size()]
	return ["idle", 0]

func draw_rival(at: Vector2, units: float) -> void:
	if phase in ["turn","catch"]:
		FighterArt.apply(anvil, 0, "knockdown", 0, units, -1)
	elif phase == "fight" and normal_stun > 0 and not blocked:
		CombatReactions.apply_frame(anvil, 0, recoil, stun_duration-normal_stun, units, -1)
	elif phase == "fight" and sample.reaction >= 0:
		CombatReactions.apply_frame(anvil, 0, "chest", sample.reaction, units, -1)
	elif phase == "fight":
		var stance := rival_stance()
		FighterArt.apply(anvil, 0, stance[0], stance[1], units, -1)
	else:
		PoseTransitions.idle(anvil, 0, "stand", age, units, -1)
	draw_set_transform(at, 0, anvil.scale)
	draw_texture_rect(anvil.texture, Rect2(anvil.offset, anvil.texture.get_size()), false)
	draw_set_transform(Vector2.ZERO)

func draw_play(hearth: Vector2, rival: Vector2, zero: Vector2, units: float, seat: Dictionary, lane: Vector2) -> void:
	art.show_perch(sample, seat)
	if sample.plane == "rear": art.draw_retriever(sample, zero, units, lane)
	for fx: Dictionary in sample.smoke:
		if fx.plane != "seat": art.smoke_cel(fx, seat, zero, units, lane)
	draw_rival(rival, units)
	if sample.cast and ground.move.is_empty():
		art.hearth_actor(sample, hearth, units)
	else:
		art.ground_actor(ground, sample.stock, hearth, units)
	for prop: Dictionary in sample.props:
		art.weapon(prop, zero + Vector2(lane.x * float(prop.rear_parallax), 0), units, zero.y)
	art.show_alloy(sample, zero + Vector2.RIGHT * calls.ax * units, units)
	if not sample.throw.is_empty(): art.weapon(sample.throw, zero, units)
