class_name FighterSelect
extends Control

signal confirmed
signal back_requested
signal matchup_changed(chosen: Array, player: int, online: bool)

const Print = preload("res://scripts/home_print.gd")
const FIELD := Rect2(0, 78, 1280, 390)
const PLATE := Vector2(480, 523)
const DARK := Color("101a2a")
const RULE := Color("47576a")
const SOFT := Color("c0c8d1")

var motion := MenuMotion.new()
var palette := MenuPalette.new()
var chosen := [5, 4]
var preferred_colors := [0, 0]
var colors := [0, 0]
var color_buttons: Array[Button] = []
var active_player := 0
var online := false
var simultaneous := false
var locked := [false, false]
var roster_pads := [false, false]
var axis_latches := {}
var controls: FighterInputs
var music: FighterMusic
var sheet := Control.new()
var spine := Control.new()
var portraits: Array[FighterSelectPortrait] = []
var hero_panels: Array[FighterSelectPortrait]:
	get: return portraits
var tiles: Array[FighterRosterTile] = []
var slot_buttons: Array[Button] = []
var pitch_choice := OptionButton.new()
var pitch_caption: Label
var pitch_thumb := TextureRect.new()
var music_choice := OptionButton.new()
var music_caption: Label
var venue_name: Label
var venue_role: Label
var field_textures: Array[Texture2D] = []
var start_button := Button.new()
var back := Button.new()
var context: Label
var roster_heading: Label
var instruction: Label
var selection_guard := false
var pad_hints := false
var loaded_pitch := -1
var entry_error := ""

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sheet.size = Print.FRAME
	sheet.clip_contents = true
	add_child(sheet)
	sheet.draw.connect(draw_programme)
	for p in 2:
		var portrait := FighterSelectPortrait.new()
		portrait.player = p
		portrait.motion = motion
		sheet.add_child(portrait)
		portrait.position = Vector2(0 if p == 0 else Print.FRAME.x - PLATE.x, FIELD.position.y)
		portrait.size = PLATE
		portraits.append(portrait)
		var color_button := Button.new()
		style_button(color_button, Print.TYPE, 18, false)
		place(color_button, Rect2(40 if p == 0 else 988, 94, 252, 58))
		color_button.draw.connect(draw_color_choice.bind(p))
		color_button.pressed.connect(func(): choose_color(p, 1 - int(colors[p])))
		color_buttons.append(color_button)
	venue_role = lettering("IF YOU HOST", Print.TYPE, 19, Print.GOLD, Rect2(823, 483, 416, 32), HORIZONTAL_ALIGNMENT_RIGHT)
	venue_name = lettering("", Print.HEAD, 54, Print.IVORY, Rect2(817, 517, 423, 70), HORIZONTAL_ALIGNMENT_RIGHT)
	spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spine.size = Print.FRAME
	sheet.add_child(spine)
	spine.draw.connect(draw_spine)
	lettering("FIGHTER SELECT", Print.HEAD, 38, Print.IVORY, Rect2(234, 12, 411, 55))
	context = lettering("", Print.TYPE, 22, SOFT, Rect2(740, 18, 360, 42), HORIZONTAL_ALIGNMENT_RIGHT)
	style_button(back, Print.TYPE, 23, false)
	back.text = "‹  Back"
	back.accessibility_name = "Back"
	place(back, Rect2(1133, 14, 109, 48))
	back.pressed.connect(func(): back_requested.emit())

	roster_heading = lettering("", Print.TYPE, 18, SOFT, Rect2(498, 90, 284, 29), HORIZONTAL_ALIGNMENT_CENTER)
	for p in 2:
		var slot := Button.new()
		style_button(slot, Print.HEAD, 22, false, FighterSelectPortrait.PLAYER_COLORS[p])
		slot.toggle_mode = true
		place(slot, Rect2(490 + 153*p, 123, 147, 41))
		slot.pressed.connect(func():
			if simultaneous:
				set_locked(p, not locked[p])
			else:
				set_active_player(p)
				focus_selection())
		slot_buttons.append(slot)
	for index in CombatModel.CHARACTERS.size():
		var tile := FighterRosterTile.new()
		tile.character = index
		place(tile, Rect2(490 + (index % 2) * 153, 180 + floori(index / 2.0) * 121, 147, 111))
		tile.focus_entered.connect(func(): if not simultaneous and not selection_guard: choose_fighter(active_player, index))
		tile.pressed.connect(func(): if not simultaneous: choose_fighter(active_player, index))
		tile.gui_input.connect(func(event: InputEvent):
			if simultaneous and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				var owner := 0 if event.button_index == MOUSE_BUTTON_LEFT else 1
				if not locked[owner]: choose_fighter(owner, index)
				tile.accept_event())
		tiles.append(tile)

	pitch_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pitch_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pitch_thumb.mouse_filter = Control.MOUSE_FILTER_STOP
	pitch_thumb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pitch_thumb.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			pitch_choice.grab_focus()
			pitch_choice.show_popup()
			pitch_thumb.accept_event())
	place(pitch_thumb, Rect2(42, 626, 110, 60))
	pitch_caption = lettering("", Print.TYPE, 17, SOFT, Rect2(167, 616, 318, 28))
	style_button(pitch_choice, Print.HEAD, 27, false)
	pitch_choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pitch_choice.add_theme_constant_override("icon_max_width", 42)
	place(pitch_choice, Rect2(161, 644, 282, 46))
	for pitch in ArenaStage.PITCHES:
		var picture := ArenaStage.texture(ArenaStage.PITCH_DIR + str(pitch.id) + "-preview.webp")
		pitch_choice.add_icon_item(picture, pitch.name)
		pitch_choice.get_popup().set_item_icon_max_width(pitch_choice.item_count - 1, 84)
	pitch_choice.item_selected.connect(update_pitch)
	music_caption = lettering("MATCH MUSIC", Print.TYPE, 17, SOFT, Rect2(487, 616, 364, 28))
	style_button(music_choice, Print.HEAD, 25, false)
	music_choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
	music_choice.fit_to_longest_item = false
	music_choice.clip_text = true
	music_choice.add_item("Use Sound settings")
	place(music_choice, Rect2(481, 644, 368, 46))
	music_choice.item_selected.connect(update_music_caption)
	var menu_theme := Theme.new()
	menu_theme.set_font("font", "PopupMenu", Print.TYPE)
	menu_theme.set_font_size("font_size", "PopupMenu", 22)
	menu_theme.set_color("font_color", "PopupMenu", Print.IVORY)
	menu_theme.set_color("font_hover_color", "PopupMenu", Print.NAVY)
	menu_theme.set_constant("v_separation", "PopupMenu", 9)
	var paper := StyleBoxFlat.new()
	paper.bg_color = DARK
	paper.border_color = RULE
	paper.set_border_width_all(1)
	paper.set_content_margin_all(8)
	menu_theme.set_stylebox("panel", "PopupMenu", paper)
	var highlight := StyleBoxFlat.new()
	highlight.bg_color = Print.GOLD
	menu_theme.set_stylebox("hover", "PopupMenu", highlight)
	for picker: OptionButton in [pitch_choice, music_choice]:
		picker.get_popup().theme = menu_theme
		picker.get_popup().window_input.connect(option_input.bind(picker))
	instruction = lettering("", Print.TYPE, 18, SOFT, Rect2(475, 537, 330, 59), HORIZONTAL_ALIGNMENT_CENTER)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	style_button(start_button, Print.HEAD, 32, true)
	place(start_button, Rect2(887, 627, 350, 63))
	start_button.draw.connect(draw_ticket)
	start_button.pressed.connect(func(): confirmed.emit())
	resized.connect(layout)
	visibility_changed.connect(sync_field)
	layout()
	configure("local", chosen)

func bind_services(inputs: FighterInputs, themes: FighterMusic) -> void:
	controls = inputs
	music = themes
	music.add_source_items(music_choice)
	controls.devices_changed.connect(func():
		axis_latches.clear()
		for p in 2:
			if controls.assigned[p] < 0: roster_pads[p] = false
		refresh_colors()
		refresh_hint())
	update_music_caption(0)
	refresh_hint()

func update_music_caption(index: int) -> void:
	if music == null: return
	var saved := music.source
	var rule := "FOLLOWS P%d" % (saved + 1) if saved < 2 else str(music.track(saved - 2).fighter).to_upper()
	music_caption.text = "MATCH MUSIC  ·  " + (rule if index == 0 else "THIS SET")
	music_choice.accessibility_name = "Match music, " + music_choice.get_item_text(index)
	music_choice.tooltip_text = "Uses your current Sound setting." if index == 0 else "Play this selection for the set and its rematches."

func place(item: Control, box: Rect2) -> void:
	sheet.add_child(item)
	item.position = box.position
	item.size = box.size

func lettering(value: String, font: Font, points: int, color: Color, box: Rect2, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return FighterSelectPortrait.label_on(sheet, value, font, points, color, box, align)

func style_button(button: Button, font: Font, points: int, ticket: bool, selected_color := Print.GOLD) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", points)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		var selected := state in ["pressed", "hover_pressed"]
		var hover := state == "hover"
		box.bg_color = selected_color if ticket or selected else Color("29374a") if hover else Color("172437")
		if ticket and state == "disabled": box.bg_color = Color("45556a")
		box.border_color = Print.IVORY if hover or selected else RULE
		box.set_border_width_all(0 if ticket else 1)
		if state == "focus":
			box.draw_center = false
			box.border_color = Color.WHITE
			box.set_border_width_all(3)
		box.set_content_margin_all(0)
		box.content_margin_left = 10 if button is OptionButton else 0
		box.content_margin_right = 10 if button is OptionButton else 0
		button.add_theme_stylebox_override(state,box)
		var key := "font_color" if state == "normal" else "font_%s_color" % state
		button.add_theme_color_override(key, SOFT if ticket and state == "disabled" else Print.NAVY if ticket or selected else Print.IVORY)

func layout() -> void:
	var canvas := size + Vector2(80,98)
	var unit := minf(canvas.x / Print.FRAME.x, canvas.y / Print.FRAME.y)
	sheet.scale = Vector2.ONE * unit
	sheet.position = (canvas - Print.FRAME * unit)*.5 - Vector2(40,24)

func configure(activity: String, characters: Array, match_source := -1, choices: Array = [0, 0]) -> void:
	entry_error = ""
	online = activity == "online"
	simultaneous = activity == "local"
	locked = [false, false]
	for p in 2:
		chosen[p] = clampi(int(characters[p]), 0, CombatModel.CHARACTERS.size() - 1)
	preferred_colors = choices.duplicate()
	colors = FighterColors.versus(chosen, preferred_colors) if simultaneous else preferred_colors.duplicate()
	axis_latches.clear()
	music_choice.select(match_source + 1)
	update_music_caption(music_choice.selected)
	var practice := activity in ["training", "development"]
	context.text = {"local":"LOCAL VERSUS", "online":"ONLINE VERSUS", "training":"TRAINING", "development":"COMBAT LAB"}[activity]
	roster_heading.text = "BOTH PLAYERS SELECT" if simultaneous else "SELECTING FOR"
	portraits[1].visible = not online
	venue_role.visible = online
	venue_name.visible = online
	slot_buttons[1].visible = not online
	slot_buttons[0].size.x = 300 if online else 147
	update_pitch(pitch_choice.selected)
	for p in 2:
		roster_pads[p] = controls != null and controls.assigned[p] >= 0
		portraits[p].role.text = "DUMMY" if practice and p == 1 else "P%d" % (p+1)
		portraits[p].layout()
		slot_buttons[p].text = "DUMMY" if practice and p == 1 else "PLAYER %d" % (p+1)
		slot_buttons[p].accessibility_name = "Choose fighter for " + slot_buttons[p].text.to_lower()
		slot_buttons[p].tooltip_text = slot_buttons[p].accessibility_name
		color_buttons[p].visible = not online or p == 0
		portraits[p].present(chosen[p], colors[p])
	set_active_player(0)
	start_button.text = {"local":"LET’S FIGHT", "online":"CONTINUE", "training":"START TRAINING", "development":"OPEN COMBAT LAB"}[activity]
	start_button.accessibility_name = start_button.text.capitalize()
	refresh_locks()
	refresh_hint()
	sheet.queue_redraw()

func set_pad_hints(value: bool) -> void:
	if pad_hints != value:
		pad_hints = value
		refresh_hint()
		refresh_colors()

func show_entry_error(message: String) -> void:
	entry_error = message
	refresh_hint()

func refresh_hint() -> void:
	if not entry_error.is_empty():
		instruction.text = entry_error
		return
	if simultaneous:
		if false not in locked:
			instruction.text = "Choose the pitch and music\nPunch   Select     Kick   Unlock"
		elif controls != null:
			var hints := PackedStringArray()
			for p in 2:
				var profile: Dictionary = controls.profiles[p]
				var movement := "D-pad / stick"
				var action := "undo" if locked[p] else "ready"
				var button := "Kick" if locked[p] else "Punch"
				if profile.keyboard and not roster_pads[p]:
					var keys: Array = profile.keys.slice(0, 4)
					movement = "WASD" if keys == FighterInputs.KEYS[0].slice(0, 4) else "Arrows" if keys == FighterInputs.KEYS[1].slice(0, 4) else "Move keys"
					button = FighterInputs.binding_name("keys", int(profile.keys[5 if locked[p] else 4])).replace("Kp ", "Num ")
				hints.append("P%d   %s   ·   %s %s" % [p + 1, movement, button, action])
			instruction.text = "\n".join(hints)
		return
	instruction.text = "D-pad   Move     South   Select" if pad_hints else "Arrows   Move     Enter   Select"
	if online: instruction.text += "\nHost keeps color on a mirror clash."

func refresh_locks() -> void:
	refresh_colors()
	start_button.disabled = simultaneous and false in locked
	if not simultaneous: return
	for p in 2:
		var slot := slot_buttons[p]
		slot.text = "P%d   %s" % [p + 1, "READY" if locked[p] else "PICKING"]
		slot.set_pressed_no_signal(locked[p])
		slot.accessibility_name = "Unlock Player %d" % (p + 1) if locked[p] else "Ready Player %d" % (p + 1)
		slot.tooltip_text = slot.accessibility_name
	refresh_hint()

func set_locked(player: int, value: bool) -> void:
	locked[player] = value
	refresh_locks()
	if false not in locked: start_button.grab_focus()
	elif not value: focus_selection()

func handle_roster_input(event: InputEvent) -> bool:
	if controls == null: return false
	var joy := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if pitch_choice.get_popup().visible or music_choice.get_popup().visible: return false
	if not simultaneous:
		if controls.roster_action(0, event, axis_latches) != 6: return false
		choose_color(active_player, 1 - int(colors[active_player]))
		return true
	if joy and event.device not in controls.assigned: return true
	if joy and FighterInputs.is_menu_start(event, controls.is_mapped(event.device)):
		if false not in locked: confirmed.emit()
		return true
	for p in 2:
		var action := controls.roster_action(p, event, axis_latches)
		if action < 0: continue
		if roster_pads[p] != joy:
			roster_pads[p] = joy
			refresh_hint()
			color_buttons[p].queue_redraw()
		if action == 6:
			choose_color(p, 1 - int(colors[p]))
		elif action == 5:
			if locked[p]: set_locked(p, false)
			elif event.is_action_pressed("ui_cancel"): back_requested.emit()
		elif false not in locked:
			navigate_match_options(action)
		elif action == 4:
			set_locked(p, true)
		elif not locked[p]:
			var index: int = chosen[p]
			if action < 2: index = index ^ 1
			elif action == 2 and index + 2 < tiles.size(): index += 2
			elif action == 3 and index >= 2: index -= 2
			if index != chosen[p]: choose_fighter(p, index)
		return true
	# Owned card inputs may also map to Godot's single shared GUI cursor.
	# Keep their releases and repeats away from focused buttons during picking.
	if joy: return true
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		for profile in controls.profiles:
			if profile.keyboard and code in profile.keys.slice(0, 7): return true
	return false

func navigate_match_options(action: int) -> void:
	var options: Array[Button] = [pitch_choice, music_choice, start_button]
	var index := options.find(get_viewport().gui_get_focus_owner())
	if index < 0: index = 2
	if action == 4:
		var target := options[index]
		if target is OptionButton: target.show_popup()
		else: confirmed.emit()
	else:
		var step := -1 if action in [0, 3] else 1
		options[posmod(index + step, options.size())].grab_focus()

# Embedded option lists receive input in their own window. Forward custom
# controls there too, so a remapped pad can operate the entire setup screen.
func option_input(event: InputEvent, picker: OptionButton) -> void:
	if not simultaneous or controls == null: return
	var popup := picker.get_popup()
	if (event is InputEventJoypadMotion or event is InputEventJoypadButton) and event.device not in controls.assigned:
		popup.set_input_as_handled()
		return
	for p in 2:
		var action := controls.roster_action(p, event, axis_latches)
		if action < 0: continue
		if action == 6:
			popup.set_input_as_handled()
			return
		var native: StringName = [&"ui_up", &"ui_down", &"ui_down", &"ui_up", &"ui_accept", &"ui_cancel"][action]
		if event.is_action_pressed(native): return
		popup.set_input_as_handled()
		var row := maxi(0, popup.get_focused_item())
		if action == 5:
			popup.hide()
		elif action == 4:
			picker.select(row)
			picker.item_selected.emit(row)
			popup.hide()
		else:
			popup.set_focused_item(posmod(row + (-1 if action in [0, 3] else 1), picker.item_count))
		return

func update_pitch(index: int) -> void:
	var pitch: Dictionary = ArenaStage.PITCHES[index]
	var pairing := "%s / %s" % [ArenaStage.GUILDS[pitch.left].name, ArenaStage.GUILDS[pitch.right].name]
	pitch_choice.icon = null # The selected pitch has its own larger print beside the control.
	pitch_caption.text = ("%s  ·  %s" % ["HOST PITCH" if online else "PITCH", pairing]).to_upper()
	pitch_choice.tooltip_text = "%s · %s. Left end: %s. Right end: %s." % [pitch.name, pitch.terrain, ArenaStage.GUILDS[pitch.left].end, ArenaStage.GUILDS[pitch.right].end]
	pitch_choice.accessibility_name = ("Host pitch, " if online else "Pitch, ") + str(pitch.name)
	venue_name.text = str(pitch.name).to_upper()
	pitch_thumb.texture = ArenaStage.texture(ArenaStage.PITCH_DIR + str(pitch.id) + "-preview.webp")
	sync_field()
	sheet.queue_redraw()

func sync_field() -> void:
	if not is_visible_in_tree() or pitch_choice.selected < 0 or loaded_pitch == pitch_choice.selected: return
	loaded_pitch = pitch_choice.selected
	field_textures.clear()
	for layer in ArenaStage.LAYERS.size():
		field_textures.append(ArenaStage.texture(ArenaStage.plane_file(loaded_pitch * CombatModel.AREAS_PER_PITCH, layer)))
	sheet.queue_redraw()

func choose_fighter(player: int, index: int) -> void:
	if simultaneous and locked[player]: return
	chosen[player] = clampi(index, 0, CombatModel.CHARACTERS.size() - 1)
	var other := 1 - player
	var requests := preferred_colors.duplicate()
	if simultaneous and (chosen[player] == chosen[other] or locked[other]):
		requests[other] = colors[other]
	colors = FighterColors.versus(chosen, requests, other) if simultaneous else requests
	refresh_colors()
	if player == active_player: palette.set_fighter(chosen[player])
	matchup_changed.emit(chosen, active_player, online)
	refresh_roster()
	spine.queue_redraw()

func choose_color(player: int, choice: int) -> void:
	if choice not in [0, 1] or (online and player == 1) or (simultaneous and locked[player]): return
	var other := 1 - player
	if simultaneous and chosen[player] == chosen[other] and locked[other] and colors[other] == choice: return
	preferred_colors[player] = choice
	var requests := colors.duplicate()
	requests[player] = choice
	colors = FighterColors.versus(chosen, requests, player) if simultaneous else requests
	refresh_colors()

func refresh_colors() -> void:
	for p in color_buttons.size():
		var other := 1 - p
		var button := color_buttons[p]
		var reserved: bool = simultaneous and chosen[p] == chosen[other] and locked[other]
		button.disabled = simultaneous and (locked[p] or reserved)
		button.accessibility_name = "Player %d color %d, %s" % [p + 1, colors[p] + 1, FighterColors.label(chosen[p], colors[p])]
		button.tooltip_text = "Change Player %d’s color" % (p + 1)
		if locked[p]: button.tooltip_text = "Unlock Player %d to change color" % (p + 1)
		elif reserved: button.tooltip_text = "P%d has reserved the other color" % (other + 1)
		button.queue_redraw()
		portraits[p].present(chosen[p], colors[p])

func draw_color_choice(player: int) -> void:
	var button := color_buttons[player]
	var fighter: int = chosen[player]
	var choice: int = colors[player]
	var shortcut := "Slash"
	var owner := player if simultaneous else 0
	if controls:
		var use_pad: bool = roster_pads[owner] if simultaneous else pad_hints
		var source := "keys" if controls.profiles[owner].keyboard and not use_pad else "pad"
		shortcut = FighterInputs.binding_name(source, int(controls.profiles[owner][source][6])).replace("Kp ", "Num ")
	var detail := shortcut.to_upper()
	if locked[player]: detail = "READY"
	elif button.disabled: detail = "P%d HAS %02d" % [2 - player, 2 - choice]
	var role := portraits[player].role.text
	button.draw_string(Print.TYPE, Vector2(13, 21), "%s COLOR   ·   %s" % [role, detail], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, SOFT)
	button.draw_string(Print.HEAD, Vector2(13, 46), "%02d   %s" % [choice + 1, FighterColors.label(fighter, choice).to_upper()], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Print.IVORY)
	for i in 2:
		var chip := Rect2(190 + i * 26, 18, 21, 19)
		button.draw_rect(chip, FighterColors.swatch(fighter, i))
		if choice == i: button.draw_rect(Rect2(chip.position.x, 41, chip.size.x, 3), Print.IVORY)

func set_active_player(player: int) -> void:
	active_player = 0 if online else player
	palette.set_fighter(chosen[active_player])
	matchup_changed.emit(chosen, active_player, online)
	if not simultaneous:
		for p in 2: slot_buttons[p].set_pressed_no_signal(p == active_player)
	refresh_roster()
	spine.queue_redraw()

func refresh_roster() -> void:
	for index in tiles.size():
		var tile := tiles[index]
		tile.markers = [chosen[0] == index, not online and chosen[1] == index]
		tile.simultaneous = simultaneous
		tile.selecting = true in tile.markers if simultaneous else chosen[active_player] == index
		tile.player = tile.markers.find(true) if simultaneous and tile.selecting else active_player
		tile.accessibility_description = "Selected for both players" if tile.markers[0] and tile.markers[1] else "Player 1" if tile.markers[0] else "Player 2" if tile.markers[1] else ""
		tile.tooltip_text = tile.accessibility_name + ("\nLeft click for P1 · Right click for P2" if simultaneous else "")
		tile.queue_redraw()
		var neighbour := index + 1 if index % 2 == 0 else index - 1
		tile.focus_neighbor_left = tile.get_path_to(tiles[neighbour])
		tile.focus_neighbor_right = tile.get_path_to(tiles[neighbour])
		tile.focus_neighbor_top = tile.get_path_to(tiles[index - 2] if index >= 2 else slot_buttons[active_player])
		tile.focus_neighbor_bottom = tile.get_path_to(tiles[index + 2] if index < 4 else pitch_choice if index == 4 else start_button)
	for p in 2:
		var slot := slot_buttons[p]
		slot.focus_neighbor_bottom = slot.get_path_to(tiles[chosen[active_player]])
		var color := color_buttons[p]
		slot.focus_neighbor_top = slot.get_path_to(back if simultaneous else color)
		color.focus_neighbor_bottom = color.get_path_to(slot)
		color.focus_neighbor_top = color.get_path_to(back)
		color.focus_neighbor_left = color.get_path_to(color if online else color_buttons[1 - p])
		color.focus_neighbor_right = color.focus_neighbor_left
		slot.focus_neighbor_left = slot.get_path_to(slot if online else slot_buttons[1-p])
		slot.focus_neighbor_right = slot.focus_neighbor_left
	pitch_choice.focus_neighbor_top = pitch_choice.get_path_to(tiles[4])
	pitch_choice.focus_neighbor_right = pitch_choice.get_path_to(music_choice)
	music_choice.focus_neighbor_left = music_choice.get_path_to(pitch_choice)
	music_choice.focus_neighbor_right = music_choice.get_path_to(start_button)
	music_choice.focus_neighbor_top = music_choice.get_path_to(tiles[chosen[active_player]])
	start_button.focus_neighbor_left = start_button.get_path_to(music_choice)
	start_button.focus_neighbor_top = start_button.get_path_to(tiles[chosen[active_player]])
	back.focus_neighbor_bottom = back.get_path_to(slot_buttons[active_player])

func focus_selection() -> void:
	selection_guard = true
	tiles[chosen[active_player]].grab_focus()
	selection_guard = false

func is_animating() -> bool:
	return portraits[0].is_animating() or portraits[1].is_animating()

func finish_motion() -> void:
	for portrait in portraits: portrait.finish_motion()

func draw_programme() -> void:
	sheet.draw_rect(Rect2(Vector2.ZERO, Print.FRAME), DARK)
	# These three registered planes are the actual selected midfield.
	for texture in field_textures:
		var source := Rect2(0, 298, texture.get_width(), texture.get_width() / FIELD.size.aspect())
		sheet.draw_texture_rect_region(texture, FIELD, source)
	sheet.draw_rect(FIELD, Color("10192b99"))
	var base := FIELD.end.y
	sheet.draw_rect(Rect2(0,base,1280,601-base), Color("131f2f"))
	sheet.draw_texture_rect(Print.BRAND, Rect2(40,17,165,42), false)
	sheet.draw_line(Vector2(219,23), Vector2(219,55), RULE, 1,true)
	sheet.draw_line(Vector2(0,77), Vector2(1280,77), Color("6e7985"), 1,true)
	sheet.draw_rect(Rect2(0,601,1280,119), Color("0e1828"))
	sheet.draw_line(Vector2(0,601), Vector2(1280,601), RULE, 1,true)
	sheet.draw_rect(Rect2(40,624,114,64), RULE)
	sheet.draw_line(Vector2(467,627), Vector2(467,688), RULE, 1,true)
	if online:
		sheet.draw_line(Vector2(845,base+1), Vector2(1280,base+1), Print.GOLD, 2,true)

func draw_spine() -> void:
	var points := PackedVector2Array([Vector2(472,78),Vector2(808,78),Vector2(828,601),Vector2(452,601)])
	spine.draw_colored_polygon(points, Color("142033"))
	for side in 2:
		var a := points[0 if side == 0 else 1]
		var b := points[3 if side == 0 else 2]
		spine.draw_line(a,b, RULE, 2,true)
		var col: Color = FighterSelectPortrait.PLAYER_COLORS[side] if simultaneous or side == active_player else RULE
		spine.draw_line(a,a.lerp(b,.12),col,3,true)
	spine.draw_line(Vector2(493,105),Vector2(551,105),RULE,1,true)
	spine.draw_line(Vector2(729,105),Vector2(787,105),RULE,1,true)

func draw_ticket() -> void:
	var mid := start_button.size.y * .5
	for x in [0.0, start_button.size.x]: start_button.draw_circle(Vector2(x,mid),5,Color("0e1828"),true,-1,true)
	var x := start_button.size.x - 32
	start_button.draw_polyline(PackedVector2Array([Vector2(x-4,mid-7),Vector2(x+3,mid),Vector2(x-4,mid+7)]), Print.NAVY, 2.5, true)
