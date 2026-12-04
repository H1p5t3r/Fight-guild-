extends SceneTree

var failures := 0
var checks := 0
var game: Control
const A := {"id": 3, "name": "Test controller A", "guid": "test-a"}
const B := {"id": 7, "name": "Test controller B", "guid": "test-b"}

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1; printerr(message)
func _initialize() -> void: call_deferred("run")
func key(code: int, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code; event.physical_keycode = code; event.pressed = pressed
	return event
func pad(id: int, button: int, pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = id; event.button_index = button; event.pressed = pressed
	return event
func send(event: InputEvent) -> void:
	Input.parse_input_event(event.duplicate())
	Input.flush_buffered_events()

func click(control: Control, button: MouseButton) -> void:
	var center := control.get_global_transform_with_canvas() * (control.size * .5)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.global_position = center
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.motion.instant = true
	game.finish_menu_motion()
	var controls: FighterInputs = game.fighter_inputs
	controls.refresh_devices([A, B])
	var before: Array = controls.profiles.duplicate(true)
	game.menu_action("matches")
	game.menu_action("local")
	var sides: SideSelect = game.menus.sides
	check(game.screen == "sides" and sides.ready_to_continue(), "Local path missed default side setup")
	check(sides.owners.pad3 == 0 and sides.owners.pad7 == 1, "Side screen missed controller assignments")
	send(pad(3, JOY_BUTTON_DPAD_RIGHT, true)); send(pad(3, JOY_BUTTON_DPAD_RIGHT, false))
	check(sides.owners.pad3 == -1 and sides.owners.pad7 == 1, "Controller did not move independently into neutral")
	send(pad(3, JOY_BUTTON_DPAD_RIGHT, true)); send(pad(3, JOY_BUTTON_DPAD_RIGHT, false))
	check(sides.owners.pad3 == 1 and sides.owners.pad7 == -1, "Moving into an occupied side did not return its controller to neutral")
	game.menu_back()
	check(game.screen == "matches" and controls.profiles == before and controls.assigned == [3, 7], "Canceling side selection changed live controls")
	game.menu_action("local")
	# Physical keyboard layouts can exchange sides as well.
	send(key(KEY_D, true)); send(key(KEY_D, false))
	send(key(KEY_D, true)); send(key(KEY_D, false))
	check(sides.owners.key0 == 1 and sides.owners.key1 == -1, "Keyboard layout did not move to P2")
	sides.move_source("key1", 0)
	game.confirm_sides()
	check(game.screen == "fighters" and game.selection_return == "sides", "Side confirm did not lead to fighter select")
	check(controls.profiles[1].keys[4] == KEY_J and controls.profiles[0].keys[4] == KEY_KP_1, "Swapped keyboard layouts control wrong sides")
	var picker: FighterSelect = game.menus.selection
	await process_frame
	click(picker.tiles[3], MOUSE_BUTTON_LEFT)
	click(picker.tiles[4], MOUSE_BUTTON_RIGHT)
	check(picker.chosen == [3, 4], "Left and right mouse buttons could not draft different players")
	click(picker.tiles[0], MOUSE_BUTTON_LEFT)
	click(picker.tiles[1], MOUSE_BUTTON_RIGHT)
	click(picker.slot_buttons[1], MOUSE_BUTTON_LEFT)
	check(picker.locked == [false, true], "Clicking the right ready button changed the wrong lock")
	click(picker.slot_buttons[1], MOUSE_BUTTON_LEFT)
	for pressed in [true, false]:
		send(key(KEY_DOWN, pressed))
		send(key(KEY_S, pressed))
	check(picker.chosen == [2, 3], "Two keyboard directions on the same tick did not move their assigned cursors")
	for pressed in [true, false]: send(key(KEY_A, pressed))
	check(picker.chosen == [2, 2] and picker.tiles[2].markers == [true, true], "Shared roster lost a keyboard mirror pick")
	for pressed in [true, false]: send(key(KEY_KP_1, pressed))
	for pressed in [true, false]:
		send(key(KEY_UP, pressed))
		send(key(KEY_D, pressed))
	check(picker.locked == [true, false] and picker.chosen == [2, 3] and picker.start_button.disabled, "One keyboard locked the second player's cursor or launched early")
	for pressed in [true, false]: send(key(KEY_J, pressed))
	check(picker.locked == [true, true] and picker.start_button.has_focus() and not picker.start_button.disabled, "Both ready did not enable match setup")
	for pressed in [true, false]: send(key(KEY_A, pressed))
	for pressed in [true, false]: send(key(KEY_J, pressed))
	await process_frame
	check(picker.music_choice.get_popup().visible, "Assigned Punch could not open the shared music picker")
	for pressed in [true, false]: send(key(KEY_S, pressed))
	for pressed in [true, false]: send(key(KEY_J, pressed))
	await process_frame
	check(not picker.music_choice.get_popup().visible and picker.music_choice.selected == 1, "Custom roster controls could not select music inside the popup")
	for pressed in [true, false]: send(key(KEY_K, pressed))
	check(picker.locked == [true, false] and picker.start_button.disabled, "Undo changed the other player's lock")
	game.menu_back()
	game.confirm_sides()
	check(controls.profiles[1].keys[4] == KEY_J, "Back/confirm swapped the keyboard a second time")
	game.menu_back()
	sides.move_source("key0", -1); sides.move_source("key1", -1)
	controls.refresh_devices([B])
	check(not sides.owners.has("pad3") and not sides.ready_to_continue() and sides.continue_button.disabled, "Disconnected side could still confirm")
	var replug := A.duplicate(); replug.id = 11
	controls.refresh_devices([B, replug])
	check(sides.owners.pad11 == -1, "New side-select controller joined a side without choosing")
	var axis := InputEventJoypadMotion.new()
	axis.device = 11; axis.axis = JOY_AXIS_LEFT_X; axis.axis_value = -0.9
	send(axis)
	check(sides.owners.pad11 == 0 and sides.ready_to_continue(), "Stick failed to choose a side")
	for tick in 5: send(axis)
	check(sides.owners.pad11 == 0, "Held side-select stick repeated")
	axis.axis_value = 0; send(axis)
	send(pad(11, JOY_BUTTON_START, true)); send(pad(11, JOY_BUTTON_START, false))
	check(game.screen == "fighters" and controls.assigned == [11, 7] and not controls.profiles[0].keyboard and not controls.profiles[1].keyboard, "Start did not apply two independent controller-only sides")
	picker.choose_fighter(0, 0)
	picker.choose_fighter(1, 1)
	for pressed in [true, false]:
		send(pad(11, JOY_BUTTON_DPAD_DOWN, pressed))
		send(pad(7, JOY_BUTTON_DPAD_LEFT, pressed))
	check(picker.chosen == [2, 0], "Two controller events in one tick moved the same cursor")
	var previous_colors := picker.colors.duplicate()
	for pressed in [true, false]:
		send(pad(11, JOY_BUTTON_Y, pressed))
		send(pad(7, JOY_BUTTON_Y, pressed))
	check(picker.colors == [1 - int(previous_colors[0]), 1 - int(previous_colors[1])], "Both pads could not change their own colors in the same tick")
	send(pad(3, JOY_BUTTON_START, true))
	send(pad(3, JOY_BUTTON_DPAD_RIGHT, true))
	send(pad(3, JOY_BUTTON_DPAD_RIGHT, false))
	send(pad(3, JOY_BUTTON_START, false))
	check(game.screen == "fighters" and picker.chosen == [2, 0], "An unassigned controller interfered with fighter select")
	axis.axis = JOY_AXIS_LEFT_Y
	axis.axis_value = .8
	send(axis)
	send(axis)
	check(picker.chosen == [4, 0], "A held stick repeated or moved the opponent")
	axis.axis_value = 0
	send(axis)
	for pressed in [true, false]: send(pad(7, JOY_BUTTON_A, pressed))
	for pressed in [true, false]: send(pad(11, JOY_BUTTON_A, pressed))
	check(picker.locked == [true, true], "Controller-only players could not confirm independently")
	game.confirm_selection()
	await process_frame
	game.release_focus_from_ui()
	game._physics_process(1.0 / 60)
	send(pad(11, JOY_BUTTON_X, true))
	check(game.read_input(0) == 32 and game.read_input(1) == 0, "Assigned controller did not reach the correct fighter")
	send(pad(11, JOY_BUTTON_X, false))
	send(pad(3, JOY_BUTTON_X, true))
	check(game.read_input(0) == 0 and game.read_input(1) == 0, "Unassigned controller controlled a fighter")
	send(pad(3, JOY_BUTTON_X, false))
	var frame: int = game.model.frame()
	controls.refresh_devices([B])
	check(game.screen == "pause" and controls.assigned[1] == 7 and game.menus.pause_note.text.contains("disconnected"), "Disconnected controller did not pause offline safely")
	game._physics_process(1.0 / 60)
	check(game.model.frame() == frame, "Disconnected offline match advanced")
	controls.refresh_devices([B, replug])
	check(controls.assigned == [11, 7], "Reconnecting controller moved the opponent")
	game.menu_action("resume")
	game._physics_process(1.0 / 60)
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	send(pad(11, JOY_BUTTON_A, true))
	check(game.read_input(0) == 0 and game.screen == "pause", "Background window still accepted combat input")
	game._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	game.menu_action("resume")
	check(game.read_input(0) == 0 and game.input_release_required, "Held button leaked across focus/resume")
	send(pad(11, JOY_BUTTON_A, false))
	game._physics_process(1.0 / 60)
	game.show_controls()
	await process_frame
	var dialog: AcceptDialog
	for child in game.get_children():
		if child.has_method("begin_binding"): dialog = child
	check(dialog != null, "Controls settings failed to open")
	if dialog != null:
		dialog.begin_binding("keys", 4)
		send(key(KEY_F, true)); send(key(KEY_F, false))
		check(controls.profiles[0].keys[4] == KEY_F and dialog.listening.is_empty(), "Capture did not apply keyboard remap")
		dialog.begin_binding("pad", 4)
		dialog.capture(pad(7, JOY_BUTTON_X, true))
		check(dialog.listening == "pad", "Other player's pad captured a binding")
		dialog.capture(pad(11, JOY_BUTTON_X, true))
		check(controls.profiles[0].pad[4] == JOY_BUTTON_X and controls.profiles[0].pad[5] == JOY_BUTTON_A, "Pad remap did not swap duplicate")
		dialog.begin_binding("keys", 5)
		dialog.capture(key(KEY_ESCAPE, true))
		check(dialog.visible and dialog.listening.is_empty(), "Cancel binding closed settings")
		dialog.test_button.pressed.emit()
		dialog._input(pad(11, JOY_BUTTON_B, true))
		check(dialog.visible and dialog.testing, "Input test treated Hs as Back")
		dialog._input(pad(11, JOY_BUTTON_START, true))
		check(not dialog.testing and dialog.visible, "Start did not leave input test safely")
		send(pad(11, JOY_BUTTON_X, true))
		check(game.read_input(0) == 0, "Settings leaked controller input into game")
		dialog.confirmed.emit()
		await process_frame; await process_frame
		check(game.input_release_required and game.read_input(0) == 0, "Remap confirmation leaked held button")
		send(pad(11, JOY_BUTTON_X, false))
		game._physics_process(1.0 / 60)
		send(pad(11, JOY_BUTTON_X, true))
		check(game.read_input(0) == 16, "Remapped physical controller failed in live game")
		send(pad(11, JOY_BUTTON_X, false))
		var raw_device := {"id": 12, "name": "Generic leverless", "guid": "unmapped-pad", "mapped": false}
		controls.refresh_devices([B, replug, raw_device])
		game.show_controls()
		await process_frame
		for child in game.get_children():
			if child.has_method("begin_binding"): dialog = child
		dialog.begin_identifying()
		send(pad(12, 23, true)); send(pad(12, 23, false))
		check(controls.assigned[0] == 12, "Raw button did not identify the leverless device")
		dialog.begin_remap("pad")
		var lever := InputEventJoypadMotion.new()
		lever.device = 12; lever.axis = JOY_AXIS_RIGHT_X; lever.axis_value = -0.95
		send(lever)
		check(dialog.listening_action == 1 and controls.profiles[0].pad[0] == FighterInputs.AXIS_BINDING + JOY_AXIS_RIGHT_X * 2,
			"Signed raw axis did not capture as Left")
		send(lever)
		check(dialog.listening_action == 1, "A held axis advanced twice")
		lever.axis_value = 0; send(lever)
		lever.axis_value = 0.95; send(lever)
		check(dialog.listening_action == 2, "The opposite side of a recentered axis did not capture")
		lever.axis_value = 0; send(lever)
		dialog.end_capture()
		dialog.begin_binding("pad", 4)
		send(pad(12, 23, true)); send(pad(12, 23, false))
		check(dialog.listening.is_empty() and controls.profiles[0].pad[4] == FighterInputs.RAW_BUTTON + 23,
			"The remapper rejected a button outside the standard controller layout")
		dialog.confirmed.emit()
		await process_frame
		game._physics_process(1.0 / 60)
		send(pad(12, 23, true))
		check(controls.sample(0, {}) & 16 == 16, "Raw leverless button did not reach the fight sampler")
		send(pad(12, 23, false))
		game.open_pause()
		game.menu_action("change_fighters")
		game.confirm_sides()
		picker.choose_fighter(0, 1)
		lever.axis_value = -.95
		send(lever)
		send(lever)
		lever.axis_value = 0
		send(lever)
		for pressed in [true, false]: send(pad(12, 23, pressed))
		check(game.screen == "fighters" and picker.chosen[0] == 0 and picker.locked == [true, false], "A remapped raw axis and button did not move and lock their own roster cursor")
	if OS.get_cmdline_user_args().has("--screenshots"):
		game.go_home()
		controls.profiles = [FighterInputs.defaults(0), FighterInputs.defaults(1)]
		controls.assigned = [-1, -1]
		controls.reservations = ["", ""]
		controls.refresh_devices([A, B])
		game.menu_action("matches"); game.menu_action("local")
		for tick in 12: await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_visible_rect().encloses(sides.continue_button.get_global_rect()), "Side select overflows the viewport")
		check(root.get_texture().get_image().save_png("/tmp/fg-side-select.png") == OK, "Side-select screenshot failed")
		game.show_controls()
		for tick in 12: await process_frame
		await RenderingServer.frame_post_draw
		for child in game.get_children():
			if child.has_method("begin_binding"):
				check(root.get_visible_rect().encloses(Rect2(Vector2(child.position), Vector2(child.size))), "Controls window overflows the viewport")
		check(root.get_texture().get_image().save_png("/tmp/fg-control-settings.png") == OK, "Controls screenshot failed")
	game.queue_free()
	await process_frame
	await create_timer(0.5).timeout
	print("Native controls and side-select menus: %d failures; %d checks; local flow, remap capture, hotplug, focus and held-input isolation" % [failures, checks])
	quit(1 if failures else 0)
