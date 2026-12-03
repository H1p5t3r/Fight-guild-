extends SceneTree
## Render all six scorecards or record two decisive Scrums and an instant rematch.
## -- --test --output DIR [--tour]

var game: Control
var output: String
var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("Win screen: " + message)

func wait_frames(count: int) -> void:
	for i in count: await process_frame

func choose_pair(a: int, b: int) -> void:
	game.motion.instant = true
	game.go_home()
	game.choose_activity("local")
	game.confirm_sides()
	game.menus.selection.choose_fighter(0, a)
	game.menus.selection.choose_fighter(1, b)
	game.confirm_selection()

func win_scrum(side: int) -> void:
	# The lifecycle fixture delivers an actual knockout through the native simulator.
	for tick in 5: game.model.step(16 if side == 0 else 0, 16 if side == 1 else 0)
	for tick in 400:
		if game.model.core.read_value(-1, 41): break
		game.model.step(0, 0)
	game._process(0.0)

func save_screen(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	check(shot.save_png(output.path_join(file_name + ".png")) == OK, "Could not save " + file_name)

func press_key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[args.find("--output") + 1] if args.has("--output") else OS.get_temp_dir()
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	root.grab_focus()
	await process_frame
	game.finish_menu_motion()
	var fixture = load("res://scripts/match_entry_verification.gd").new()
	game.model.load_data(fixture.knockout_data(game.model, range(6)))
	if args.has("--tour"):
		await tour()
	else:
		await gallery()
	print("Native win screen review: ", failures, " failures")
	await game.quit_game(failures)

func gallery() -> void:
	var rivals := [4, 3, 5, 1, 0, 2]
	for fighter in 6:
		var side := fighter % 2
		choose_pair(fighter if side == 0 else rivals[fighter], rivals[fighter] if side == 0 else fighter)
		win_scrum(side)
		win_scrum(1-side)
		win_scrum(side)
		await wait_frames(3)
		var results = game.menus.results
		check(game.screen == "results" and results.character == fighter and results.winner_side.text == "P%d WINS" % (side+1), "Incorrect winner or portrait")
		check(game.menus.buttons.rematch.has_focus(), "Instant Rematch lost default focus")
		for button in results.actions.values():
			if button.visible: check(game.get_viewport_rect().grow(1).encloses(button.get_global_rect()), "Clipped results button")
		await save_screen(CombatModel.CHARACTERS[fighter].to_lower())
	choose_pair(4, 4)
	win_scrum(1)
	win_scrum(1)
	await wait_frames(2)
	check(game.menus.results.winner_side.text == "P2 WINS" and game.match_score.match_wins == [0, 1], "Mirror match lost player identity")
	game.motion.instant = false
	game.motion.reduced = true
	game.menus.results.enter()
	check(not game.menus.results.arrival or not game.menus.results.arrival.is_running(), "Reduced motion animated the result")
	await save_screen("shark-mirror")

func tour() -> void:
	choose_pair(3, 5)
	win_scrum(1)
	win_scrum(0)
	await wait_frames(3)
	win_scrum(0)
	await wait_frames(150)
	await press_key(KEY_ENTER)
	check(game.screen == "play" and game.model.frame() == 0 and game.match_score.match_wins == [1, 0], "Keyboard instant rematch failed")
	for tick in 64:
		game.model.step(0, 0)
		await process_frame
	win_scrum(1)
	game.motion.instant = false
	win_scrum(1)
	await game.wait_for_menu_motion()
	await wait_frames(150)
	check(game.menus.results.records[0].text == "1" and game.menus.results.records[1].text == "1", "Split set missing from the second card")
	await press_key(KEY_DOWN)
	check(game.menus.buttons.results_home.has_focus(), "Main Menu is not one navigation step from Rematch")
	await wait_frames(37)
	await press_key(KEY_ENTER)
	await game.wait_for_menu_motion()
	check(game.screen == "home", "Main Menu did not return home")
	await wait_frames(42)
