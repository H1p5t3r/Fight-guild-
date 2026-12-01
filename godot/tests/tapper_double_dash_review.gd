extends SceneTree

# Real Workshop inputs. The last take holds each dash drawing for four display frames.
const TAKES := [
	{"name": "Collar Break", "entry": 256, "side": 1, "plus": 4, "follow": 37, "button": 64},
	{"name": "Forward throw", "entry": 48, "side": -1, "plus": 36, "follow": 38, "button": 128},
	{"name": "Back throw", "entry": 48, "side": 1, "plus": 36, "follow": 36, "button": 32},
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
	var dash_start := -1
	var heading := 0
	var origin := 0
	var advantage := -1
	var pose_keys := {}
	var follow_blocked := false
	audio.silence()
	caption.text = "%s\nTwo forward steps" % take.name
	for tick in 182:
		var state := model.state()
		var p: Dictionary = state.players[0]
		var other: Dictionary = state.players[1]
		var button := 0
		if tick == 12:
			button = int(take.entry)
			if index == 1: button |= forward
			if index == 2: button |= 3 - forward
		if dash_start < 0 and int(p.stance) and int(p.move) < 0 and int(state.hitstop) == 0 and int(p.pairRecovery) == 0:
			dash_start = tick
			heading = int(p.facing)
			origin = int(p.x)
		var age := tick - dash_start if dash_start >= 0 else -1
		if age == 0: button = 512
		if index == 1:
			if age in [3, 6]: button = 1 if heading > 0 else 2
		elif age == 6: button = 512
		if age == 8:
			check(int(p.x) == origin + heading * 10800 and int(p.facing) == -heading, "First step failed to cross")
		if age == 16:
			check(int(p.x) == origin and int(p.facing) == heading and int(p.dashTicks) == 0, "Second step failed to return")
			check(first_punch(0) == 0, "Tapper could not act immediately after the second step")
			advantage = first_punch(1)
			check(advantage == int(take.plus), "%s measured %+d" % [take.name, advantage])
		if age >= 16 and advantage >= 0:
			caption.text = "%s\n+%d after two steps" % [take.name, advantage]
			var startup := int(model.move(3, int(take.follow)).startup)
			if age == 16 + advantage - startup + 1: button = int(take.button)
		elif age >= 0 and index == 2:
			caption.text = "%s\nDouble dash  /  ¼ speed" % take.name
		var guard := 0
		if age >= 16:
			guard = 2 if int(other.x) > int(p.x) else 1
			if index == 2: guard |= 4
		model.step(button, guard)
		state = model.state()
		p = state.players[0]
		arena.refresh(model, state, false, false)
		audio.consume(model, model.frame() - 1, DisplayServer.get_name() != "headless")
		if int(p.move) == int(take.follow) and int(p.contact) and int(state.players[1].guarding): follow_blocked = true
		if age >= 0 and age < 16 and int(p.dashTicks) > 0:
			var selected := CombatMovement.selection(p, model.movement(3))
			var key := int(selected.get("key", -1))
			check(selected.get("sheet") == "tapper_dash" and key >= 0 and key < 4, "Dash lost its forward drawings")
			var sprite: Sprite2D = arena.sprites[0]
			check(signf(sprite.scale.x) == signf(float(p.dashDirection)), "Dash drawing flipped mid-step")
			pose_keys[key] = true
		for repeat_frame in (4 if index == 2 and age >= 0 and age < 16 else 1):
			await process_frame
	check(pose_keys.size() == 4 and follow_blocked and advantage == int(take.plus), "Incomplete take: " + str(take.name))
	print(take.name, " / first action +", advantage)
