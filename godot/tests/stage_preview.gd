extends SceneTree

# Both captains actually walk to each wall, splat, and breach it. The only
# preview tuning is the lower wall pool so the six routes fit into one reel.
const MATCHUPS := [[1, 3], [5, 2], [4, 0]]
var game
var capture_dir := ""
var quick := false
var verify_visibility := false

func _initialize() -> void: call_deferred("run")

func frame() -> void:
	game._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw

func idle(ticks: int) -> void:
	for tick in ticks:
		game.model.step(0, 0)
		if not quick or tick == ticks - 1: await frame()

func capture(name: String) -> void:
	if not capture_dir.is_empty():
		root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png"))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	quick = args.has("--quick")
	verify_visibility = args.has("--verify-visibility")
	if args.has("--captures"): capture_dir = args[args.find("--captures") + 1]
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.motion.instant = true
	game.motion.reduced = args.has("--reduced")
	var data: Dictionary = game.model.data()
	data.recoveryRules.wallThreshold = 100
	if not game.model.load_data(data).is_empty(): quit(1); return
	for pitch in ArenaStage.PITCHES.size():
		var venue: Dictionary = ArenaStage.PITCHES[pitch]
		game.choose_activity("local")
		game.confirm_sides()
		var picker: FighterSelect = game.menus.selection
		for p in 2: picker.choose_fighter(p, MATCHUPS[pitch][p])
		picker.pitch_choice.select(pitch)
		picker.pitch_choice.item_selected.emit(pitch)
		await frame()
		capture(venue.id + "-select")
		game.confirm_selection()
		await game.wait_for_match_entry()
		if game.model.state().stage != pitch * CombatModel.AREAS_PER_PITCH:
			printerr("Selection did not reach the match"); quit(1); return
		print("Center frame ", pitch, " ", Engine.get_frames_drawn())
		await idle(32)
		capture(venue.id + "-center")
		for side in [-1, 1]:
			game.reset_round()
			if not await show_break(pitch, side):
				printerr("Failed wall route ", venue.id, " ", side); quit(1); return
			if args.has("--all-routes"):
				var at_end: PackedByteArray = game.model.core.snapshot()
				for exit_side in [side, -side]:
					if not game.model.core.restore(at_end) or not await show_break(pitch, exit_side):
						printerr("Failed exit from ", venue.id, " district ", side, " heading ", exit_side); quit(1); return
	game.queue_free()
	await process_frame
	await process_frame
	quit()

func show_break(pitch: int, side: int) -> bool:
	var venue: Dictionary = ArenaStage.PITCHES[pitch]
	var source: int = game.model.state().stage
	var area: int = source % CombatModel.AREAS_PER_PITCH
	var end_area := 1 if side > 0 else 2
	var target := pitch * CombatModel.AREAS_PER_PITCH + (end_area if area == 0 or area == end_area else 0)
	var district: String = venue.left if side < 0 else venue.right
	if area != 0: district = ArenaStage.wall_guild(source, side) + ("-outer" if source == target else "-return")
	var advance := 2 if side > 0 else 1
	var actor := int(side < 0)
	# The opposite wall is farther after a quarter-field restart. Walk the pair
	# into range before recording any attacks, regardless of their walk speeds.
	for tick in 700:
		game.model.step(advance, advance)
		if tick < 219: continue
		var rear_x: int = game.model.core.read_value(actor, 0)
		var front_x: int = game.model.core.read_value(1 - actor, 0)
		var wall_x := 100000 if side > 0 else 0
		if absi(front_x - wall_x) < 5000 and absi(front_x - rear_x) < 7500: break
	# Save the last impact and the lead-in without showing the entire setup.
	var history: Array[PackedByteArray] = []
	var inputs: Array[int] = []
	for tick in 200:
		history.append(game.model.core.snapshot())
		var punch := tick % 30 == 3
		var attack := advance | 16 if punch else advance
		if pitch == 0 and side < 0 and punch: attack = 16
		inputs.append(attack)
		game.model.step(attack if actor == 0 else 0, attack if actor == 1 else 0)
		if game.model.core.read_value(-1, 4) > 0: break
	if game.model.core.read_value(-1, 4) == 0: return false
	var start := maxi(0, history.size() - 40)
	if not game.model.core.restore(history[start]): return false
	game.model.cues.reset()
	game.model.locomotion.reset()
	print("Route frame ", district, " ", Engine.get_frames_drawn())
	for tick in range(start, history.size()):
		var attack := inputs[tick]
		game.model.step(attack if actor == 0 else 0, attack if actor == 1 else 0)
		if not quick or tick == start: await frame()
		if tick == start: capture(district + "-wall")
	var duration: int = game.model.core.read_value(-1, 8)
	var markers := [0, 8, 13, 19, 28, 36, 42, 47, 48, 54, 55, 64, 71, 82, 83, 90, 95]
	for tick in duration:
		if not quick or verify_visibility or tick in markers:
			await frame()
			if verify_visibility and not scenery_visible():
				printerr("Scenery disappeared in ", district, " on travel tick ", tick)
				return false
			if tick in markers: capture("%s-break-%02d" % [district, tick])
		game.model.step(0, 0)
	await idle(32)
	capture(district + "-end")
	print("End frame ", district, " ", Engine.get_frames_drawn())
	print("Breach verified: ", ArenaStage.area_name(source), " → ", ArenaStage.area_name(game.model.state().stage))
	return game.model.state().stage == target

# Sample the live world below the banner and above the bottom HUD. A covered
# frame loses both lit scenery and detail, even if the health bars remain lit.
func scenery_visible() -> bool:
	var image := root.get_texture().get_image()
	var size := image.get_size()
	var field := image.get_region(Rect2i(Vector2i(size.x * 0.035, size.y * 0.38), Vector2i(size.x * 0.93, size.y * 0.44)))
	field.resize(48, 24, Image.INTERPOLATE_BILINEAR)
	var lit := 0
	var edges := 0
	for y in 24:
		var previous := field.get_pixel(0, y)
		for x in range(1, 48):
			var color := field.get_pixel(x, y)
			if color.v > 0.19: lit += 1
			if absf(color.r - previous.r) + absf(color.g - previous.g) + absf(color.b - previous.b) > 0.08: edges += 1
			previous = color
	return lit > 225 and edges > 95
