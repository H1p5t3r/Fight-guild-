extends SceneTree

# One display frame per simulation tick. Both the dash button and double taps are exercised.
const STEP_FRAMES := 20
const BOTH_STEPS := 2 * STEP_FRAMES
const TAKES := [
	{"name": "Collar Break", "entry": "5D", "side": 1, "plus": 4, "follow": 37, "button": 64},
	{"name": "Forward throw", "entry": "6P+K", "side": -1, "plus": 36, "follow": 38, "button": 128},
	{"name": "Back throw", "entry": "4P+K", "side": 1, "plus": 36, "follow": 36, "button": 32},
	{"name": "Running tackle", "entry": "st.236D", "side": 1, "plus": 30, "follow": 37, "button": 64},
]
var model := CombatModel.new()
var arena: Control
var caption := Label.new()
var audio := CombatAudio.new()
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func _initialize() -> void:
	call_deferred("run")

# Try an actual punch from each successive wake-up tick in the identical saved state.
func first_punch(player: int) -> int:
	var c := model.core
	var initial := c.snapshot()
	for delay in 90:
		var before := c.snapshot()
		c.step(16 if player == 0 else 0, 16 if player == 1 else 0, false)
		if c.read_value(player, 4) == (35 if player == 0 else 0):
			c.restore(initial)
			return delay
		c.restore(before)
		c.step(0, 0, false)
	c.restore(initial)
	return -1

func run() -> void:
	var batch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	var error := model.load_file("res://data/workshop/" + str(batch.file))
	if not error.is_empty():
		printerr(error)
		quit(1)
		return
	root.size = Vector2i(960, 540)
	arena = preload("res://scripts/arena.gd").new()
	root.add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arena.diagnostics = false
	root.add_child(audio)
	caption.position = Vector2(25, 108)
	caption.add_theme_font_override("font", CombatTypography.FONT)
	caption.add_theme_font_size_override("font_size", 23)
	caption.add_theme_constant_override("outline_size", 7)
	root.add_child(caption)
	await process_frame
	for index in TAKES.size(): await play_take(index)
	audio.silence()
	arena.queue_free()
	caption.queue_free()
	audio.queue_free()
	await process_frame
	print("Tapper double dash: %d failures" % failures)
	quit(1 if failures else 0)

func play_take(index: int) -> void:
	var take: Dictionary = TAKES[index]
	var side := int(take.side)
	var forward := 2 if side > 0 else 1
	model.reset([3, 4])
	model.core.preview_place(0, 50000 - side * 3500, 0, 0)
	model.core.preview_place(1, 50000 + side * 3500, 0, 0)
	if take.entry == "st.236D":
		model.step(256, 0)
		for t in 180: model.step(0, 0)
		check(int(model.state().players[0].stance) == 1, "Collar Break setup failed to earn stance")
		model.core.preview_place(0, 50000 - side * 3500, 0, 0)
		model.core.preview_place(1, 50000 + side * 3500, 0, 0)
		model.cues.reset()
	var starting_health := int(model.state().players[1].health)
	var dash_start := -1
	var heading := 0
	var origin := 0
	var advantage := -1
	var pose_keys := {}
	var follow_blocked := false
	audio.silence()
	caption.text = "%s\nTwo %d-frame steps" % [take.name, STEP_FRAMES]
	for tick in 214:
		var state := model.state()
		var p: Dictionary = state.players[0]
		var other: Dictionary = state.players[1]
		var button := 0
		if take.entry == "st.236D" and tick in [10, 11]:
			button = 4 if tick == 10 else 4 | forward
		elif tick == 12:
			match take.entry:
				"5D": button = 256
				"6P+K": button = 48 | forward
				"4P+K": button = 48 | (3 - forward)
				"st.236D": button = 256 | forward
		if dash_start < 0 and int(other.health) < starting_health and int(p.stance) and int(p.move) < 0 and int(state.hitstop) == 0 and int(p.pairRecovery) == 0:
			dash_start = tick
			heading = int(p.facing)
			origin = int(p.x)
		var age := tick - dash_start if dash_start >= 0 else -1
		if age == 0: button = 512
		if take.entry == "6P+K":
			if age in [STEP_FRAMES - 6, STEP_FRAMES - 2]: button = 1 if heading > 0 else 2
		elif age == STEP_FRAMES - 2: button = 512
		if age == 10 or age == STEP_FRAMES + 10:
			var offset := 7700 if age == 10 else 10800 - 7700
			check(int(p.x) == origin + heading * offset, "Step did not cover 77 px in its first ten ticks")
		if age in [18, 19, STEP_FRAMES + 18, STEP_FRAMES + 19]:
			var planted_at := origin + heading * 10800 if age < STEP_FRAMES else origin
			check(int(p.x) == planted_at and int(p.dashTicks) > 0, "Step slid after planting")
		if age == STEP_FRAMES:
			check(int(p.x) == origin + heading * 10800 and int(p.facing) == -heading, "First step failed to cross")
		if age == BOTH_STEPS:
			check(int(p.x) == origin and int(p.facing) == heading and int(p.dashTicks) == 0, "Second step failed to return")
			check(first_punch(0) == 0, "Tapper could not act immediately after the second step")
			advantage = first_punch(1)
			check(advantage == int(take.plus), "%s measured %+d" % [take.name, advantage])
		if age >= BOTH_STEPS and advantage >= 0:
			caption.text = "%s\n+%d after two steps" % [take.name, advantage]
			var startup := int(model.move(3, int(take.follow)).startup)
			if age == BOTH_STEPS + advantage - startup + 1: button = int(take.button)
		var guard := 0
		if age >= BOTH_STEPS:
			guard = 2 if int(other.x) > int(p.x) else 1
			if take.entry == "4P+K": guard |= 4
		model.step(button, guard)
		state = model.state()
		p = state.players[0]
		arena.refresh(model, state, false, false)
		audio.consume(model, model.frame() - 1, DisplayServer.get_name() != "headless")
		if int(p.move) == int(take.follow) and int(p.contact) and int(state.players[1].guarding): follow_blocked = true
		if age >= 0 and age < BOTH_STEPS and int(p.dashTicks) > 0:
			var selected := CombatMovement.selection(p, model.movement(3))
			var key := int(selected.get("key", -1))
			check(selected.get("sheet") == "tapper_dash" and key >= 0 and key < 4, "Dash lost its forward drawings")
			var sprite: Sprite2D = arena.sprites[0]
			check(signf(sprite.scale.x) == signf(float(p.dashDirection)), "Dash drawing flipped mid-step")
			pose_keys[key] = true
		await process_frame
	check(pose_keys.size() == 4 and follow_blocked and advantage == int(take.plus), "Incomplete take: " + str(take.name))
	print(take.name, " / first action +", advantage)
