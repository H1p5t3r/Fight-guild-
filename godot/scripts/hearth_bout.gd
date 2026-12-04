extends Control
## Local DLC bout on Tideforge. Acting and weapon calls share the pitch and clock.

signal finished
const Study := preload("res://scripts/alloy_controller.gd")
const FieldArt := preload("res://scripts/hearth_field_art.gd")
const WEAPONS := ["daggers", "scythe", "hatchet", "broadsword"]
const DAMAGE := [16, 21, 24, 27]
const MAX_HP := 100
const AREA := Study.AREA
const CELS := "res://assets/fighters/hearth/"
const STRIDE := [0, 7, 14, 22, 29, 36]
const HANDOFF := [44, 51, 58, 68, 78, 180]
const LOSS := [0, 10, 19, 31, 41, 50, 74, 92]
const CATCH := [0, 14, 23, 32, 41, 56, 72, 90]
const TURN := [0, 14, 26, 44]
const CHECK := [52, 62, 76, 99]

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
var sheets := {}
var frames: Dictionary
var caption := Label.new()
var hint := Label.new()
var bars: Array[ProgressBar] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(foley)
	art.canvas = self
	art.load_match_art()
	frames = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_acting.json"))
	for clip: String in frames:
		sheets[clip] = load(CELS + clip + ".webp")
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
		nameplate.text = "Hearth & Alloy" if side == 0 else "Anvil"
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
	hint.position = Vector2(52, 678)
	hint.add_theme_font_size_override("font_size", 20)
	reset_round(true)

func reset_round(entrance: bool) -> void:
	calls = Study.new(art.data, AREA)
	art.study = calls
	sample = calls.next_frame()
	hp = MAX_HP
	rival_hp = MAX_HP
	guard = false
	attack_age = -1
	age = 0
	phase = "arrival" if entrance else "fight"
	update_hud()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finished.emit()
		return
	if event.is_action("ui_down"):
		guard = event.is_pressed()
	if event.is_echo() or not event.is_pressed(): return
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
		calls.use_this(WEAPONS[index], calls.foe_x)
		get_viewport().set_input_as_handled()

func start_fighting() -> void:
	phase = "fight"
	age = 0
	update_hud()
	queue_redraw()

func _physics_process(_delta: float) -> void:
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

func fight_tick() -> void:
	var post_hit := calls.clock - calls.contact_at
	if post_hit >= 12:
		calls.pushed = false
		if attack_age < 0:
			calls.foe_x = move_toward(calls.foe_x, Study.HEARTH_X + 94, 1.35)
			if calls.foe_x <= Study.HEARTH_X + 95: attack_age = 0
		else:
			attack_age += 1
	# Resolve the fixed swing against the opponent's position on its contact tick.
	if calls.active != null and calls.clock - calls.strike_start == calls.beat(calls.active.kind, "contact"):
		var distance := (calls.foe_x - calls.ax) * calls.face
		calls.outcome = "hit" if distance >= 22 and distance <= 128 else "whiff"
	sample = calls.next_frame()
	# Anvil's grounded pushbox keeps his place on the far side of Hearth.
	calls.foe_x = maxf(Study.HEARTH_X + 80, calls.foe_x)
	if calls.contact_at == calls.clock - 1:
		rival_hp = maxi(0, rival_hp - DAMAGE[WEAPONS.find(sample.attack)])
		attack_age = -1
		if rival_hp == 0:
			end_round(true)
			return
	if attack_age == 32:
		hp = maxi(0, hp - (2 if guard else 10))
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
		hint.text = "1–4 / X, Y, LB, RB   Call weapon     ↓   Guard     Esc   Leave"
		for i in WEAPONS.size(): hint.text += "     %s ×%d" % [WEAPONS[i].capitalize(), sample.stock[WEAPONS[i]]]
	else:
		caption.text = "%s wins   ·   %d – %d" % ["Anvil" if phase == "loss" else "Hearth", score.wins[0], score.wins[1]]
		hint.text = ""
		if age >= 118: hint.text = "Enter / A   " + ("Rematch" if score.finished() else "Next scrum") + "       Esc   Leave"

func key(starts: Array, t: int) -> int:
	return maxi(0, starts.bsearch(t, false) - 1)

func cel(clip: String, index: int, foot: Vector2, units: float) -> void:
	var frame: Array = frames[clip][index]
	var region := Rect2(frame[0], frame[1], frame[2], frame[3])
	var scale_factor := units / float(frame[6])
	draw_texture_rect_region(sheets[clip], Rect2(foot - Vector2(frame[4],frame[5])*scale_factor, region.size*scale_factor), region)

func _draw() -> void:
	if sample.is_empty(): return
	var rival_x := calls.foe_x
	if phase in ["turn", "catch", "loss"]:
		# Carry the last recoil into an open mark so Alloy can guard or kneel
		# at the opponent’s wrist even after a close-range finishing hit.
		var clearance := 296.0 if phase == "turn" else 224.0
		rival_x = lerpf(rival_x, maxf(rival_x, Study.HEARTH_X + clearance), smoothstep(0, 30, age))
	var camera := ArenaStage.camera({"players":[{"x":Study.HEARTH_X * 100},{"x":rival_x * 100}]}, size)
	if phase in ["turn", "catch", "loss"]:
		camera.zoom *= lerpf(1.0, 0.87, smoothstep(0, 30, age))
	var units := size.x * float(camera.zoom) / 1000.0
	var zero := Vector2(size.x * (0.5 - camera.center * camera.zoom), ArenaStage.floor_line(size))
	var hearth := zero + Vector2.RIGHT * Study.HEARTH_X * units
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
					cel("stride", key(STRIDE, age), hearth + Vector2.RIGHT * walk_x*units, units)
				elif age < 190:
					cel("handoff", key(HANDOFF, age), hearth, units)
				else:
					art.actor(art.pair.guard.hearth, hearth, units)
					if age < 206:
						art.smoke_cel({"age":age-190, "x":Study.HEARTH_X-55, "kind":"out", "direction":1, "plane":"pitch"}, seat, zero, units)
					if age >= 202: art.show_perch(sample, seat)
			"loss": cel(phase, key(LOSS, age), hearth, units)
			"catch": cel(phase, key(CATCH, age), hearth, units)
			"turn":
				cel(phase, key(TURN, age), hearth, units)
				if age >= CHECK[0]:
					var check_key := 6 if age >= 112 else 4 + key(CHECK, age)
					cel(phase, check_key, rival-Vector2.RIGHT*132*units, units)

func draw_rival(at: Vector2, units: float) -> void:
	if phase in ["turn","catch"]:
		FighterArt.apply(anvil, 0, "knockdown", 0, units, -1)
	elif phase == "fight" and sample.reaction >= 0:
		CombatReactions.apply_frame(anvil, 0, "chest", sample.reaction, units, -1)
	elif phase == "fight" and attack_age >= 0 and attack_age < 48:
		FighterArt.apply(anvil, 0, "windup" if attack_age < 32 else "active", 0, units, -1)
	elif phase == "fight" and attack_age < 0:
		FighterArt.apply(anvil, 0, "walk", (age / 9) % FighterArt.sheet(0,"walk").frames.size(), units, -1)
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
	art.hearth_actor(sample, hearth, units)
	for prop: Dictionary in sample.props:
		art.weapon(prop, zero + Vector2(lane.x * float(prop.rear_parallax), 0), units, zero.y)
	art.show_alloy(sample, zero + Vector2.RIGHT * calls.ax * units, units)
	if not sample.throw.is_empty(): art.weapon(sample.throw, zero, units)
