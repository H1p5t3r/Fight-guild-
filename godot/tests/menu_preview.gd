extends SceneTree

# Native stills with --screenshot PATH and a roster walkthrough with --select-tour.
var game: Control

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.has("--select-tour"):
		quit(0 if await select_tour() else 1)
		return
	if args.has("--tour"):
		await tour()
		quit()
		return
	if args.has("--fighters") or args.has("--online") or args.has("--training") or args.has("--mirror"):
		game.choose_activity("online" if args.has("--online") else "training" if args.has("--training") else "local")
		if game.screen == "sides": game.confirm_sides()
		game.menus.selection.choose_fighter(0, 0)
		game.menus.selection.choose_fighter(1, 0 if args.has("--mirror") else 4)
	for p in 2:
		var flag := "--p" + str(p + 1)
		if args.has(flag): game.menus.selection.choose_fighter(p, int(args[args.find(flag) + 1]))
	await game.wait_for_menu_motion()
	await process_frame
	if args.has("--layout"): dump(game.menus, 0)
	if args.has("--screenshot"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[args.find("--screenshot") + 1])
	quit()

func select_tour() -> bool:
	game.motion.instant = true
	game.finish_menu_motion()
	game.choose_activity("local")
	game.confirm_sides()
	var picker: FighterSelect = game.menus.selection
	picker.choose_fighter(0, 5)
	picker.choose_fighter(1, 4)
	picker.focus_selection()
	game.finish_menu_motion()
	game.motion.instant = false
	await create_timer(1.15).timeout
	await tap([KEY_A])
	if picker.chosen != [4, 4]: return false
	await create_timer(.95).timeout
	# Both players move on the same tick, then lock independently.
	for pair in [[KEY_W, KEY_RIGHT], [KEY_W, KEY_UP]]:
		await tap(pair)
		await create_timer(.9).timeout
	await tap([KEY_J])
	await create_timer(.55).timeout
	await tap([KEY_UP])
	await create_timer(.72).timeout
	await tap([KEY_KP_1])
	if picker.chosen != [0, 1] or picker.locked != [true, true]: return false
	await create_timer(.85).timeout
	for code in [KEY_LEFT, KEY_LEFT, KEY_ENTER]: await tap([code])
	if not picker.pitch_choice.get_popup().visible: return false
	await create_timer(.7).timeout
	await tap([KEY_DOWN])
	await create_timer(.38).timeout
	await tap([KEY_ENTER])
	if picker.pitch_choice.selected != 1 or picker.loaded_pitch != 1: return false
	await create_timer(.7).timeout
	for code in [KEY_RIGHT, KEY_ENTER]: await tap([code])
	if not picker.music_choice.get_popup().visible: return false
	await create_timer(.95).timeout
	for i in 5:
		await tap([KEY_DOWN])
		await create_timer(.12).timeout
	await tap([KEY_ENTER])
	if picker.music_choice.selected != 5: return false
	await create_timer(.85).timeout
	await tap([KEY_RIGHT])
	await create_timer(1.15).timeout
	return picker.start_button.has_focus()

func tap(keys: Array) -> void:
	for down in [true, false]:
		for code in keys:
			var event := InputEventKey.new()
			event.keycode = code
			event.physical_keycode = code
			event.pressed = down
			Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func dump(node: Node, level: int) -> void:
	if node is Control and node.is_visible_in_tree(): print("  ".repeat(level), node.get_class(), " ", node.size, " at=", node.position, " min=", node.get_combined_minimum_size())
	if level < 10:
		for child in node.get_children(): dump(child, level + 1)

func tour() -> void:
	# --write-movie PATH.avi --fixed-fps 60 records these real native transitions.
	await create_timer(0.8).timeout
	game.menu_action("matches")
	await game.wait_for_menu_motion()
	await create_timer(0.35).timeout
	game.menu_action("local")
	game.confirm_sides()
	await game.wait_for_menu_motion()
	await create_timer(0.45).timeout
	game.menus.selection.choose_fighter(0, 2)
	await game.wait_for_menu_motion()
	await create_timer(0.35).timeout
	game.menus.selection.choose_fighter(0, 4)
	await game.wait_for_menu_motion()
	await create_timer(0.35).timeout
	game.menus.selection.choose_fighter(1, 5)
	game.menus.selection.set_locked(0, true)
	game.menus.selection.set_locked(1, true)
	await game.wait_for_menu_motion()
	await create_timer(0.45).timeout
	game.confirm_selection()
	await game.wait_for_match_entry()
	await create_timer(0.8).timeout
	game.open_pause()
	await game.wait_for_menu_motion()
	await create_timer(0.35).timeout
	game.go_home()
	await game.wait_for_menu_motion()
	await create_timer(0.35).timeout
