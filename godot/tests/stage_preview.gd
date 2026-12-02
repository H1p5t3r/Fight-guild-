extends SceneTree

# Both captains actually walk to each wall, splat, and breach it. The only
# preview tuning is the lower wall pool so the six routes fit into one reel.
const MATCHUPS := [[1, 3], [5, 2], [4, 0]]
var game
var capture_dir := ""
var quick := false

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
	game.queue_free()
	await process_frame
	await process_frame
	quit()

func show_break(pitch: int, side: int) -> bool:
	var venue: Dictionary = ArenaStage.PITCHES[pitch]
	var district: String = venue.left if side < 0 else venue.right
	var advance := 2 if side > 0 else 1
	var actor := int(side < 0)
	for tick in 220:
		game.model.step(advance, advance)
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
	for tick in duration:
		if not quick or tick in [0, 19, 79]:
			await frame()
			if tick in [19, 79]: capture("%s-break-%02d" % [district, tick])
		game.model.step(0, 0)
	await idle(32)
	capture(district + "-end")
	print("End frame ", district, " ", Engine.get_frames_drawn())
	print("Breach verified: ", venue.name, " → ", ArenaStage.area_name(game.model.state().stage))
	return game.model.state().stage == pitch * 3 + (1 if side > 0 else 2)
