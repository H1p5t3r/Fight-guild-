extends MenuButton

signal featured_chosen(index: int)

const Print = preload("res://scripts/home_print.gd")
var fighter_names: Array
var guild_names: Array
var featured := 5

func _ready() -> void:
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var menu := get_popup()
	menu.prefer_native_menu = false
	menu.hide_on_checkable_item_selection = true
	menu.add_theme_font_override("font", Print.TYPE)
	menu.add_theme_font_size_override("font_size",23)
	menu.add_theme_color_override("font_color", Print.IVORY)
	menu.add_theme_color_override("font_hover_color",Print.NAVY)
	menu.add_theme_constant_override("v_separation",9)
	menu.add_theme_constant_override("item_start_padding",13)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("141d30")
	background.set_border_width_all(1)
	background.border_color = Color("677387")
	background.content_margin_top = 10
	background.content_margin_bottom = 10
	menu.add_theme_stylebox_override("panel",background)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Print.GOLD
	menu.add_theme_stylebox_override("hover",hover)
	for i in fighter_names.size():
		menu.add_radio_check_item("%s    /    %s" % [fighter_names[i],String(guild_names[i]).capitalize()],i)
	menu.id_pressed.connect(func(id: int):
		featured_chosen.emit(id)
		menu.hide()
		grab_focus())
	menu.popup_hide.connect(queue_redraw)
	for e in [focus_entered,focus_exited,mouse_entered,mouse_exited,pressed]: e.connect(queue_redraw)
	present(featured)

func present(index: int) -> void:
	featured = index
	var menu := get_popup()
	for i in menu.item_count: menu.set_item_checked(i,i==index)
	accessibility_name = "Featured bout: %s versus %s. Change featured fighter." % [fighter_names[index],fighter_names[Print.RIVAL[index]]]
	tooltip_text = "Change the featured fighter"
	queue_redraw()

func _draw() -> void:
	var focused := has_focus() or is_hovered() or get_popup().visible
	var ink := Print.GOLD if focused else Print.IVORY
	var base := 63.0
	var name_a := String(fighter_names[featured]).to_upper()
	var name_b := String(fighter_names[Print.RIVAL[featured]]).to_upper()
	var a := Print.HEAD.get_string_size(name_a,HORIZONTAL_ALIGNMENT_LEFT,-1,47).x
	var b := Print.HEAD.get_string_size(name_b,HORIZONTAL_ALIGNMENT_LEFT,-1,47).x
	var start := size.x-a-b-86
	draw_line(Vector2(start,14),Vector2(start+28,14),Print.GOLD,2.7,true)
	draw_string(Print.TYPE,Vector2(start+40,20),"FEATURED BOUT",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Print.IVORY)
	draw_string(Print.HEAD,Vector2(start,base),name_a,HORIZONTAL_ALIGNMENT_LEFT,-1,47,ink)
	draw_string(Print.BODY,Vector2(start+a+11,base-2),"vs.",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Print.GOLD)
	draw_string(Print.HEAD,Vector2(start+a+46,base),name_b,HORIZONTAL_ALIGNMENT_LEFT,-1,47,ink)
	var center := Vector2(size.x-17,base-16)
	draw_circle(center,14,Color("182339"),true,-1,true)
	draw_arc(center,14,0,TAU,40,ink,1.3,true)
	draw_polyline(PackedVector2Array([center+Vector2(-5,-2),center+Vector2(0,3),center+Vector2(5,-2)]),ink,1.8,true)
	if focused: draw_line(Vector2(start,73),Vector2(size.x-2,73),Print.GOLD,2,true)
