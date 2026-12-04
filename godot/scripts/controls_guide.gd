extends AcceptDialog

var controls: FighterInputs
var accent := FighterSelectPortrait.COLORS[5]
var tabs: Array[Button] = []
var bindings: VBoxContainer
var headings := ["Player 1", "Player 2", "Guide"]
var selected := 0
var listening := ""
var listening_action := -1
var testing := false
var identifying := false
var map_after_assignment := false
var remap_queue: Array[int] = []
var captured_axes := {}
var status_label: Label
var live_label: Label
var test_button: Button
var reset_button: Button
var clear_button: Button
var cancel_button: Button
var skip_button: Button
var binding_buttons := {}

func _ready() -> void:
	title = "Project G · Controls"
	theme = InkMenu.theme(accent)
	ok_button_text = "Close"
	dialog_close_on_escape = false
	get_ok_button().hide()
	var layout := VBoxContainer.new()
	add_child(layout)
	var heading := label(layout, "CONTROLS", 30, InkMenu.PAPER)
	heading.add_theme_font_override("font", InkMenu.FONT)
	label(layout, "Bindings save on this computer.", 18, InkMenu.MUTED)
	var navigation := HBoxContainer.new()
	layout.add_child(navigation)
	var group := ButtonGroup.new()
	for i in headings.size():
		var tab := Button.new()
		tab.text = headings[i]
		tab.theme_type_variation = "SettingsTab"
		tab.toggle_mode = true
		tab.button_group = group
		tab.custom_minimum_size.y = 40
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(func(): show_bindings(i))
		navigation.add_child(tab)
		tabs.append(tab)
	var scroll := ScrollContainer.new()
	scroll.name = "ControlsBody"
	scroll.custom_minimum_size = Vector2(760, 310)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	bindings = VBoxContainer.new()
	bindings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bindings.add_theme_constant_override("separation", 10)
	scroll.add_child(bindings)
	status_label = label(layout, "", 17, InkMenu.PAPER)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Give the wrapping label a width before popup minimum-size measurement.
	# A zero-width first layout can otherwise grow AcceptDialog past the screen.
	status_label.custom_minimum_size = Vector2(760, 44)
	status_label.size.x = 760
	var footer := HBoxContainer.new()
	layout.add_child(footer)
	cancel_button = make_button(footer, "Cancel capture", end_capture)
	clear_button = make_button(footer, "Clear binding", func(): finish_binding(-1))
	skip_button = make_button(footer, "Skip", advance_remap)
	reset_button = make_button(footer, "Reset this player", func():
		controls.reset_player(selected)
		show_bindings(selected)
		status_label.text = "Defaults restored. Keys used by the other player stay unbound." if controls.status.is_empty() else controls.status)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(space)
	var close := make_button(footer, "Close", func(): confirmed.emit())
	close.name = "CloseAction"
	controls.devices_changed.connect(func():
		if selected < 2 and listening.is_empty() and not testing and not identifying: show_bindings(selected))
	show_bindings(0)
	visibility_changed.connect(func(): if visible: tabs[0].grab_focus.call_deferred())

func label(parent: Node, value: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	parent.add_child(result)
	return result

func make_button(parent: Node, value: String, callback: Callable) -> Button:
	var result := Button.new()
	result.text = value
	result.custom_minimum_size.y = 40
	result.add_theme_stylebox_override("normal", InkMenu.panel(Color("191b23"), Color("41434c"), 1, 8))
	result.pressed.connect(callback)
	parent.add_child(result)
	return result

func set_status() -> void:
	status_label.text = controls.status if not controls.status.is_empty() else "Choose a binding, or map all controls in order."

func show_capture_actions() -> void:
	cancel_button.visible = identifying or not listening.is_empty()
	clear_button.visible = not listening.is_empty()
	skip_button.visible = not remap_queue.is_empty()

func end_capture() -> void:
	identifying = false
	listening = ""
	remap_queue.clear()
	show_capture_actions()
	set_status()

func show_bindings(scheme: int) -> void:
	selected = scheme
	listening = ""
	testing = false
	identifying = false
	remap_queue.clear()
	show_capture_actions()
	binding_buttons.clear()
	live_label = null
	tabs[scheme].set_pressed_no_signal(true)
	reset_button.visible = scheme < 2
	for child in bindings.get_children():
		bindings.remove_child(child)
		child.queue_free()
	set_status()
	if scheme == 2:
		var note := label(bindings, "Numpad notation faces right: 5 neutral, 2 down, 4 back, 6 forward; mirror left/right when facing left. j. means airborne.\n\nSpecials and supers use motion inputs. Each fighter has two supers costing two Momentum segments. Most use 236236S / 214214Hs; Anvil uses 63214Hs / 63214S. Tapper's Whiskey Chaser requires Dempsey stance. Development shows the current mapping.\n\n66 or Dash begins forward movement. Hold forward or Dash to run; 4 + Dash goes backward. Air dashes depend on the character.\n\n2S is a hard-knockdown sweep. 4P+K / 6P+K throws; + means simultaneous. Hold away to block; hold down-away against lows.\n\nAway + Faultless Defense spends Momentum to prevent chip and add pushback. Away + two of P/K/S/Hs also works, except grounded 4P+K (back throw). Guard break removes backdash and blockstun grab protection.\n\nBurst requires a full gauge. Press D plus P, K, S or Hs to escape hitstun or blockstun. In neutral, a clean Gold Burst fills Momentum. Supers, wall stick, wall break and all grabs lock Burst for both players.\n\nCombined controller mode prioritizes digital directions over the left stick. Opposite directions neutralize. Stick and trigger values must cross their threshold to activate, then fall below 80% of it to release.\n\nA disconnected controller never transfers the other player's controls. Reconnect it, or assign a replacement here. Identical controllers can require manual assignment after restarting.\n\nOnline uses Player 1 controls on each computer. Menus keep their own arrows / D-pad, Enter / A, Esc / B navigation. Test inputs captures these buttons until Esc / Start. Release controls after closing settings before returning to combat.", 19, InkMenu.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	var profile: Dictionary = controls.profiles[scheme]
	var sources := HBoxContainer.new()
	bindings.add_child(sources)
	var keyboard := CheckBox.new()
	keyboard.text = "Keyboard enabled"
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		keyboard.add_theme_color_override(state, InkMenu.PAPER)
	keyboard.button_pressed = profile.keyboard
	keyboard.custom_minimum_size.y = 40
	sources.add_child(keyboard)
	keyboard.toggled.connect(func(value: bool): controls.set_option(selected, "keyboard", value); set_status())
	var device := OptionButton.new()
	device.name = "ControllerAssignment"
	device.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	device.custom_minimum_size.y = 40
	device.add_item("Automatic controller")
	device.set_item_metadata(0, -2)
	device.add_item("No controller")
	device.set_item_metadata(1, -1)
	device.select(0 if profile.device == "auto" else 1)
	for item in controls.devices:
		var mode_label := "" if item.get("mapped", true) else " · raw inputs"
		device.add_item("%s · #%d%s%s" % [item.name, int(item.id) + 1, mode_label, " (other player)" if controls.assigned[1-selected] == item.id else ""])
		device.set_item_metadata(device.item_count - 1, int(item.id))
		if controls.assigned[selected] == item.id and profile.device != "auto": device.select(device.item_count - 1)
	if controls.assigned[selected] < 0 and profile.device not in ["auto", "none"]:
		device.add_item("Disconnected · reconnect saved controller")
		device.set_item_metadata(device.item_count - 1, -3)
		device.set_item_disabled(device.item_count - 1, true)
		device.select(device.item_count - 1)
	sources.add_child(device)
	device.item_selected.connect(func(index: int): controls.assign_device(selected, int(device.get_item_metadata(index))); set_status())
	var quick := HBoxContainer.new()
	bindings.add_child(quick)
	make_button(quick, "Identify controller", begin_identifying)
	make_button(quick, "Map keyboard", func(): begin_remap("keys"))
	make_button(quick, "Map controller", func(): begin_remap("pad"))
	var tuning := HBoxContainer.new()
	make_button(quick, "Controller options", func(): tuning.visible = not tuning.visible)
	tuning.hide()
	bindings.add_child(tuning)
	for field in ["deadzone", "trigger"]:
		var column := VBoxContainer.new()
		tuning.add_child(column)
		label(column, "Stick deadzone" if field == "deadzone" else "Trigger threshold", 17, InkMenu.MUTED)
		var spinner := SpinBox.new()
		spinner.name = "StickDeadzone" if field == "deadzone" else "TriggerThreshold"
		spinner.min_value = 10
		spinner.max_value = 90
		spinner.step = 1
		spinner.suffix = "%"
		spinner.value = profile[field] * 100
		spinner.custom_minimum_size = Vector2(160, 40)
		column.add_child(spinner)
		spinner.value_changed.connect(func(value: float): controls.set_option(selected, field, value / 100.0); set_status())
	var input_mode := VBoxContainer.new()
	tuning.add_child(input_mode)
	input_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(input_mode, "Controller directions", 17, InkMenu.MUTED)
	var direction := OptionButton.new()
	for item in ["D-pad + stick", "D-pad only", "Stick only"]: direction.add_item(item)
	direction.select(int(profile.stick_mode))
	direction.custom_minimum_size.y = 40
	input_mode.add_child(direction)
	direction.item_selected.connect(func(index: int): controls.set_option(selected, "stick_mode", index); set_status())
	var live := HBoxContainer.new()
	bindings.add_child(live)
	live_label = label(live, "5", 19, InkMenu.PAPER)
	live_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	test_button = make_button(live, "Test inputs", func():
		testing = not testing
		test_button.text = "Stop testing" if testing else "Test inputs"
		status_label.text = "Press your controls. Esc / Start ends the test; no combat runs here." if testing else "Test ended."
		if testing: get_viewport().gui_release_focus())
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	bindings.add_child(grid)
	for title_text in ["ACTION", "KEYBOARD", "CONTROLLER"]: label(grid, title_text, 17, accent)
	for action in [4, 5, 6, 7, 8, 9, 10, 11, 0, 1, 2, 3]:
		if action == 10: continue # Retired modifier slot in old saved bindings.
		var caption := label(grid, FighterInputs.ACTIONS[action], 20, InkMenu.PAPER)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for kind in ["keys", "pad"]:
			var binding := make_button(grid, FighterInputs.binding_name(kind, int(profile[kind][action])), func():
				end_capture()
				begin_binding(kind, action))
			binding.custom_minimum_size.x = 240
			binding.accessibility_name = "%s %s binding" % [FighterInputs.ACTIONS[action], "keyboard" if kind == "keys" else "controller"]
			binding_buttons["%s%d" % [kind, action]] = binding

func begin_identifying(start_mapping: bool = false) -> void:
	end_capture()
	identifying = true
	map_after_assignment = start_mapping
	testing = false
	show_capture_actions()
	status_label.text = "Press a button on the controller for %s." % headings[selected] if not controls.devices.is_empty() else "Waiting for the system to detect a controller. Connect it, then press a button."

func begin_remap(kind: String) -> void:
	end_capture()
	if kind == "pad" and controls.assigned[selected] < 0:
		begin_identifying(true)
		return
	remap_queue.assign([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11])
	begin_binding(kind, remap_queue[0])

func advance_remap() -> void:
	var kind := listening
	remap_queue.pop_front()
	if remap_queue.is_empty():
		end_capture()
		status_label.text = "Mapping complete. Use Test inputs to check the layout."
	else:
		begin_binding(kind, remap_queue[0])

func begin_binding(kind: String, action: int) -> void:
	testing = false
	if kind == "pad" and controls.assigned[selected] < 0:
		status_label.text = "Assign a connected controller above first."
		return
	listening = kind
	listening_action = action
	show_capture_actions()
	if remap_queue.size() == 11 or remap_queue.is_empty():
		captured_axes.clear()
		var id: int = controls.assigned[selected]
		if kind == "pad" and id >= 0:
			for axis in JOY_AXIS_MAX:
				if absf(Input.get_joy_axis(id, axis)) > 0.45: captured_axes[axis] = true
	var prefix := "" if remap_queue.is_empty() else "%d / 11 · " % (12 - remap_queue.size())
	status_label.text = prefix + "Press %s for %s. Esc cancels." % ["a key" if kind == "keys" else "a button or direction on the assigned controller", FighterInputs.ACTIONS[action]]

func capture(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		if code == KEY_ESCAPE:
			end_capture()
			return
		if code == KEY_BACKSPACE: finish_binding(-1)
		elif listening == "keys": finish_binding(code)
	elif listening == "pad" and event.device == controls.assigned[selected]:
		var mapped := controls.is_mapped(event.device)
		if FighterInputs.is_menu_start(event, mapped):
			end_capture()
			return
		if event is InputEventJoypadMotion:
			if absf(event.axis_value) < 0.45: captured_axes.erase(event.axis)
			if captured_axes.has(event.axis): return
		var binding := FighterInputs.pad_binding(event, mapped)
		if binding >= 0:
			if event is InputEventJoypadMotion: captured_axes[event.axis] = true
			finish_binding(binding)

func finish_binding(code: int) -> void:
	if listening.is_empty(): return
	var kind := listening
	var action := listening_action
	var error := controls.bind(selected, kind, action, code)
	if not error.is_empty():
		status_label.text = error
		return
	for i in 12:
		var key_name := "%s%d" % [kind, i]
		if binding_buttons.has(key_name):
			binding_buttons[key_name].text = FighterInputs.binding_name(kind, int(controls.profiles[selected][kind][i]))
	if not remap_queue.is_empty():
		advance_remap()
	else:
		end_capture()
		status_label.text = "%s → %s" % [FighterInputs.ACTIONS[action], FighterInputs.binding_name(kind, code)] if controls.status.is_empty() else controls.status
		focus_binding.call_deferred("%s%d" % [kind, action])

func focus_binding(key_name: String) -> void:
	if visible and binding_buttons.has(key_name) and binding_buttons[key_name].is_inside_tree(): binding_buttons[key_name].grab_focus()

func _input(event: InputEvent) -> void:
	if not visible: return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion): return
	if identifying:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			end_capture()
		elif event is InputEventJoypadButton and event.pressed:
			for device in controls.devices:
				if int(device.id) == event.device:
					var start_mapping := map_after_assignment
					identifying = false
					controls.assign_device(selected, event.device)
					if start_mapping:
						begin_remap("pad")
					else:
						status_label.text = "%s assigned. Choose Map controller or edit individual bindings." % device.name
					break
		get_viewport().set_input_as_handled()
		return
	if not listening.is_empty():
		capture(event)
		get_viewport().set_input_as_handled()
	elif testing:
		if (event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)) or FighterInputs.is_menu_start(event, controls.is_mapped(event.device)):
			testing = false
			test_button.text = "Test inputs"
			test_button.grab_focus()
			set_status()
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion: get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		canceled.emit()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(live_label): return
	var raw := controls.sample(selected, controls.physical_keys())
	var id: int = controls.assigned[selected]
	var axis := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y)) if id >= 0 else Vector2.ZERO
	live_label.text = "%s · %s" % [FighterInputs.notation(raw), controls.device_name(selected)]
	if testing: live_label.text += " · stick %.2f, %.2f" % [axis.x, axis.y]
