extends Control
## Second page of the fight programme. The choices are normal, focusable game buttons.

signal action_chosen(id: String)
signal choice_focused

const Print = preload("res://scripts/home_print.gd")
const Command = preload("res://scripts/home_command.gd")
var motion := MenuMotion.new()
var character := 5
var online := false
var selected_choice := 0
var sheet := Control.new()
var art := TextureRect.new()
var ink := Node2D.new()
var choices: Array[Button] = []
var back := Button.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.size = Print.FRAME
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.clip_contents = true
	add_child(sheet)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var varnish := ShaderMaterial.new()
	varnish.shader = preload("res://assets/ui/main-event/poster.gdshader")
	varnish.set_shader_parameter("push", .12)
	art.material = varnish
	sheet.add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.add_child(ink)
	ink.draw.connect(draw_page)
	for i in 3:
		var button := Command.new()
		button.motion = motion
		button.text = ["LOCAL VERSUS", "ONLINE VERSUS", "HEARTH & ALLOY"][i]
		button.description = ["Two players on this device", "Host a match or join a friend", "Play the DLC bout against Anvil"][i]
		button.accessibility_name = button.text
		button.accessibility_description = button.description
		button.position = Vector2(59,262+i*83)
		button.size = Vector2(370,76)
		sheet.add_child(button)
		choices.append(button)
		button.focus_entered.connect(focus_choice.bind(i))
		button.mouse_entered.connect(func():
			if button.is_visible_in_tree(): button.grab_focus())
		button.pressed.connect(func(): action_chosen.emit(["local", "online", "hearth_bout"][i]))
	back.text = "‹   Back"
	back.accessibility_name = "Back to main menu"
	back.flat = true
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.add_theme_font_override("font",Print.TYPE)
	back.add_theme_font_size_override("font_size",24)
	back.add_theme_color_override("font_color",Print.IVORY)
	back.add_theme_color_override("font_focus_color",Print.GOLD)
	back.add_theme_color_override("font_hover_color",Print.GOLD)
	for state in ["normal","hover","focus","pressed","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color.TRANSPARENT
		if state == "focus":
			style.border_width_bottom = 2
			style.border_color = Print.GOLD
		back.add_theme_stylebox_override(state,style)
	back.position = Vector2(53,649)
	back.size = Vector2(98,46)
	sheet.add_child(back)
	back.pressed.connect(func(): action_chosen.emit("back"))
	for i in 2:
		var other := choices[1-i]
		choices[i].focus_neighbor_left = choices[i].get_path_to(other)
		choices[i].focus_neighbor_right = choices[i].get_path_to(other)
	choices[0].focus_neighbor_bottom = choices[0].get_path_to(choices[1])
	choices[0].focus_neighbor_top = choices[0].get_path_to(back)
	choices[1].focus_neighbor_top = choices[1].get_path_to(choices[0])
	choices[1].focus_neighbor_bottom = choices[1].get_path_to(choices[2])
	choices[2].focus_neighbor_top = choices[2].get_path_to(choices[1])
	choices[2].focus_neighbor_bottom = choices[2].get_path_to(back)
	back.focus_neighbor_top = back.get_path_to(choices[2])
	back.focus_neighbor_bottom = back.get_path_to(choices[0])
	resized.connect(layout)
	present(character)
	set_online(false)
	layout()

func present(index: int) -> void:
	character = index
	art.texture = Print.POSTERS[Print.CARD_FOR[index]]

func set_online(value: bool) -> void:
	focus_choice(1 if value else 0)

func focus_choice(index: int) -> void:
	if selected_choice != index: choice_focused.emit()
	selected_choice = index
	online = index == 1
	for i in choices.size(): choices[i].select(i == index)
	ink.queue_redraw()

func layout() -> void:
	var unit := size / Vector2(1200,622)
	sheet.scale = unit
	sheet.position = Vector2(-40,-24)*unit

func draw_page() -> void:
	ink.draw_texture_rect(Print.BRAND,Rect2(63,48,253,64),false)
	ink.draw_string(Print.TYPE,Vector2(65,168),"MATCH SETUP",HORIZONTAL_ALIGNMENT_LEFT,-1,19,Print.MUTED)
	ink.draw_line(Vector2(166,161),Vector2(425,161),Color("596276"),1,true)
	ink.draw_string(Print.HEAD,Vector2(61,241),"VERSUS",HORIZONTAL_ALIGNMENT_LEFT,-1,81,Print.IVORY)
	ink.draw_rect(Rect2(0,630,1280,90),Color("0c1323"))
	ink.draw_line(Vector2(58,630),Vector2(1222,630),Color("596276"),1.25,true)
	var note := "Both players need the same build and move data." if online else "Share a keyboard or connect two controllers."
	if selected_choice == 2: note = "Tideforge Quay  ·  First to two scrums"
	ink.draw_string(Print.BODY,Vector2(468,678),note,HORIZONTAL_ALIGNMENT_RIGHT,751,22,Print.MUTED)
