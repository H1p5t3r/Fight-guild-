extends Control
## The native home screen keeps the same actions, bindings and saved featured fighter as the game.

signal command_focused(index: int)
signal command_chosen(index: int)
signal guild_chosen(index: int)
signal utility_chosen(id: String)

const Director = preload("res://scripts/home_print.gd")
const Command = preload("res://scripts/home_command.gd")
const MatchCard = preload("res://scripts/home_match_card.gd")
const UTILS := ["controls","sound","motion","quit"]
const LABELS := ["Controls","Sound","Motion: Full","Quit"]
var motion := MenuMotion.new()
var guild_names: Array
var guild_colors: Array
var fighter_names: Array
var director := Director.new()
var face := Control.new()
var instruments := Control.new()
var imprint := Node2D.new()
var utilities := HBoxContainer.new()
var match_card := MatchCard.new()
var commands: Array[Button] = []
var utility_buttons := {}
var selected := 0
var gamepad := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.accessibility_name = "Project G main menu"
	face.size = Director.FRAME
	add_child(face)
	director.motion = motion
	face.add_child(director)
	director.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.add_child(instruments)
	instruments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	instruments.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	instruments.add_child(imprint)
	imprint.draw.connect(print_programme)
	build_commands()
	match_card.fighter_names = fighter_names
	match_card.guild_names = guild_names
	match_card.position = Vector2(688,536)
	match_card.size = Vector2(534,82)
	instruments.add_child(match_card)
	match_card.featured_chosen.connect(func(index: int): guild_chosen.emit(index))
	build_utilities()
	wire_navigation()
	director.opening_started.connect(func(): commands[0].grab_focus())
	director.command_reveal.connect(reveal)
	resized.connect(layout)
	layout()

func layout() -> void:
	var unit := size/Vector2(1200,622)
	face.scale = unit
	face.position = Vector2(-40,-24)*unit

func reveal(amount: float) -> void:
	instruments.modulate.a = amount
	instruments.position.y = 7*(1.0-amount)

func print_programme() -> void:
	imprint.draw_texture_rect(Director.BRAND,Rect2(61,45,325,82.5),false)
	imprint.draw_string(Director.TYPE,Vector2(66,173),"MAIN MENU",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("ccd0db"))
	imprint.draw_line(Vector2(157,166),Vector2(389,166),Color("535967"),1,true)
	imprint.draw_rect(Rect2(0,630,1280,90),Color("0c1323"))
	imprint.draw_line(Vector2(58,630),Vector2(1222,630),Color("596276"),1.25,true)
	draw_hint(Vector2(854,677),"D-pad" if gamepad else "Arrows","Move")
	draw_hint(Vector2(1033,677),"South" if gamepad else "Enter","Select")

func draw_hint(pos: Vector2, key: String, meaning: String) -> void:
	var w := Director.TYPE.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+18
	var box := Rect2(pos.x,pos.y-18,w,26)
	imprint.draw_rect(box,Color("242d40"))
	imprint.draw_rect(box,Color("858d9c"),false,1,true)
	imprint.draw_string(Director.TYPE,Vector2(pos.x,pos.y+2),key,HORIZONTAL_ALIGNMENT_CENTER,w,19,Director.IVORY)
	imprint.draw_string(Director.BODY,Vector2(box.end.x+9,pos.y+2),meaning,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Director.MUTED)

func build_commands() -> void:
	for i in Director.COMMANDS.size():
		var button := Command.new()
		button.motion = motion
		button.text = Director.COMMANDS[i]
		button.description = Director.DESCRIPTIONS[i]
		button.accessibility_name = button.text
		button.accessibility_description = button.description
		button.position = Vector2(59,188+78*i)
		button.size = Vector2(342,76)
		instruments.add_child(button)
		commands.append(button)
		button.focus_entered.connect(func(): select_command(i))
		button.mouse_entered.connect(func():
			if not director.title_card.visible and is_visible_in_tree(): button.grab_focus())
		button.pressed.connect(func(): command_chosen.emit(i))
	select_command(0)

func build_utilities() -> void:
	instruments.add_child(utilities)
	utilities.position = Vector2(55,651)
	utilities.size = Vector2(655,44)
	utilities.add_theme_constant_override("separation",18)
	for i in UTILS.size():
		var button := Button.new()
		button.text = LABELS[i]
		button.flat = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font",Director.TYPE)
		button.add_theme_font_size_override("font_size",22)
		button.add_theme_color_override("font_color",Director.MUTED)
		for color in ["font_focus_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]:
			button.add_theme_color_override(color,Director.IVORY)
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("222b3d") if state not in ["normal","focus"] else Color.TRANSPARENT
			style.content_margin_left = 10
			style.content_margin_right = 10
			if state == "focus":
				style.border_width_bottom = 2
				style.border_color = Director.GOLD
			button.add_theme_stylebox_override(state,style)
		utilities.add_child(button)
		utility_buttons[UTILS[i]] = button
		button.pressed.connect(func(): utility_chosen.emit(UTILS[i]))

func wire_navigation() -> void:
	for i in commands.size():
		var b := commands[i]
		b.focus_neighbor_top = b.get_path_to(commands[i-1] if i>0 else utility_buttons.controls)
		b.focus_neighbor_bottom = b.get_path_to(commands[i+1] if i+1<commands.size() else utility_buttons.controls)
		b.focus_neighbor_right = b.get_path_to(match_card)
		b.focus_neighbor_left = b.get_path_to(match_card)
	match_card.focus_neighbor_left = match_card.get_path_to(commands[0])
	match_card.focus_neighbor_right = match_card.get_path_to(commands[0])
	match_card.focus_neighbor_bottom = match_card.get_path_to(utility_buttons.quit)
	match_card.focus_neighbor_top = match_card.get_path_to(commands[0])
	for i in UTILS.size():
		var b: Button = utility_buttons[UTILS[i]]
		b.focus_neighbor_top = b.get_path_to(commands[3])
		b.focus_neighbor_bottom = b.get_path_to(commands[0])
		b.focus_neighbor_left = b.get_path_to(utility_buttons[UTILS[i-1]] if i>0 else match_card)
		b.focus_neighbor_right = b.get_path_to(utility_buttons[UTILS[i+1]] if i+1<UTILS.size() else match_card)

func select_command(index: int) -> void:
	selected = index
	director.set_mode(index)
	for i in commands.size(): commands[i].select(i==index)
	command_focused.emit(index)

func present(index: int) -> void:
	director.present(index,guild_colors[index])
	match_card.present(index)

func _input(event: InputEvent) -> void:
	var previous := gamepad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>.62): gamepad=true
	elif event is InputEventKey and event.is_pressed(): gamepad=false
	if previous != gamepad: imprint.queue_redraw()
