extends SceneTree

var game: Control
var failures := 0
var output := ""

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		printerr("Color selection: " + message)

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)

func capture(file: String) -> void:
	if output.is_empty(): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(file + ".png")) == OK, "capture " + file)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--output"):
		output = args[args.find("--output") + 1]
		DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.motion.instant = true
	game.finish_menu_motion()
	game.choose_activity("local")
	game.confirm_sides()
	var picker: FighterSelect = game.menus.selection
	check(game.screen == "fighters" and picker.simultaneous, "local setup")
	for fighter in 6:
		picker.configure("local", [fighter, fighter], -1, [0, 0])
		check(picker.colors == [0, 1], "mirror defaults " + str(fighter))
		key(game.fighter_inputs.profiles[1].keys[6])
		check(picker.colors == [1, 0], "P2’s independent color key")
		key(game.fighter_inputs.profiles[0].keys[4])
		key(game.fighter_inputs.profiles[1].keys[6])
		check(picker.colors == [1, 0] and picker.color_buttons[1].disabled, "locked P1 lost the alternate")
		picker.choose_fighter(1, (fighter + 1) % 6)
		picker.choose_color(1, 1)
		check(picker.colors == [1, 1], "different fighters could not both wear alternate")
		picker.choose_fighter(1, fighter)
		check(picker.colors == [1, 0], "joining a reserved mirror")
		picker.set_locked(0, false)
		picker.color_buttons[0].pressed.emit()
		check(picker.colors == [0, 1], "mouse could not swap a free mirror")
		picker.set_locked(1, true)
		picker.choose_color(0, 1)
		check(picker.colors == [0, 1], "locked P2 lost the alternate")
		check(picker.portraits[1].artwork_layers[1].material == FighterColors.material_for(fighter, 1), "preview did not show the chosen color")
	picker.configure("training", [5, 5], -1, [1, 1])
	check(picker.colors == [1, 1], "training dummy should have an independent palette")
	picker.configure("online", [4, 4], -1, [1, 1])
	check(not picker.color_buttons[1].visible and picker.colors[0] == 1, "online selector")
	picker.configure("local", [5, 5])
	check(picker.colors == [0, 1], "reopening a new draft")
	await capture("select")
	for p in 2: picker.set_locked(p, true)
	game.motion.instant = false
	game.confirm_selection()
	check(game.arena.colors == [0, 1] and game.match_entry.entrance.colors == [0, 1], "color lost at match entry")
	check(game.match_entry.sprites[1].material == FighterColors.material_for(5, 1), "loading portrait")
	while game.match_entry.phase == "loading": await process_frame
	check(game.screen == "entry" and game.match_entry.phase == "intro", "entrance was skipped")
	var entrance: FighterEntrance = game.match_entry.entrance
	check(entrance.actor_layers[0].material == null and entrance.actor_layers[1].material == FighterColors.material_for(5, 1), "paired entrance colors")
	game.match_entry.elapsed = float(entrance.speech_ticks[2]) / 60.0
	entrance.advance(game.match_entry.elapsed)
	await capture("entrance")
	game.motion.instant = true
	game.cancel_match_entry()
	check(game.screen == "fighters" and picker.colors == [0, 1], "canceling entry lost the picks")
	game.show_screen("play", true)
	game.finish_menu_motion()
	for fighter in 6:
		game.model.reset([fighter, fighter])
		game.model.step(0, 0)
		game._process(0)
		var body: Sprite2D = game.arena.sprites[1]
		var brush: ShaderMaterial = body.material
		check(brush != null and brush.get_shader_parameter("alternate_fighter") == fighter, "live idle palette")
		check(game.arena.hud_faces[1].material == FighterColors.material_for(fighter, 1), "HUD portrait")
		await capture("fight-%d" % fighter)
		game.model.core.preview_begin(1, 0)
		for tick in 8: game.model.step(0, 0)
		var before: PackedByteArray = game.model.core.snapshot()
		game.arena.refresh(game.model, game.model.state(), false, false)
		brush = body.material
		check(brush != null and brush.get_shader_parameter("alternate_fighter") == fighter and game.model.core.snapshot() == before, "attack palette or simulation")
		var victory: Dictionary = game.model.state()
		victory.merge({"winner":1, "victoryPhase":RoundVictory.PERFORMING, "victoryTake":0, "victoryTick":60}, true)
		game.arena.refresh(game.model, victory, false, false)
		check(body.get_meta("phase") == "round_victory" and body.material == FighterColors.material_for(fighter, 1), "alternate round victory")
		game.super_freeze.present(fighter, -1, 8, 42, "", 1)
		check(game.super_freeze.tear_material.get_shader_parameter("alternate_fighter") == fighter, "super portrait")
		game.super_freeze.clear()
		game.menus.configure_results(1, [fighter, fighter], false, [1, 2], [0, 1], [0, 1])
		check(game.menus.results.illustration.material == FighterColors.material_for(fighter, 1, FighterColors.Surface.WIN_PRINT), "winning painting")
		if fighter == 1 and not output.is_empty():
			game.show_screen("results", true)
			await capture("winner")
			game.show_screen("play", true)
	picker.configure("local", [4, 5], -1, [1, 1])
	game.confirm_selection()
	game.cancel_match_entry()
	game.match_score.record(0)
	game.match_score.record(0)
	game.show_screen("results", true)
	game.menu_action("rematch")
	check(game.screen == "play" and game.arena.colors == [1, 1], "instant rematch lost both alternates")
	var peer := NativePeer.new()
	peer.model = game.model
	peer.phase = "connecting"
	var hello := {"type":"hello", "protocol":NativePeer.PROTOCOL, "fingerprint":game.model.fingerprint(), "character":4, "color":2}
	peer.handle_message(hello)
	check(peer.error == "Invalid fighter color.", "invalid network color accepted")
	peer.phase = "connecting"
	peer.local_character = 4
	peer.local_color = 1
	hello.color = 1
	peer.handle_message(hello)
	peer.handle_message({"type":"start", "characters":[4, 4], "colors":[1, 1], "intro_variant":0, "pitch":0})
	check(peer.error == "Match colors do not match the handshake.", "duplicate network reservation accepted")
	peer.free()
	print("Fighter colors: %d failures" % failures)
	await game.quit_game(1 if failures else 0)
