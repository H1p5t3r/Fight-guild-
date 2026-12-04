extends Button

const Print = preload("res://scripts/home_print.gd")
var motion: MenuMotion
var selected := false
var description := ""
var lift := 0.0
var onset: Tween

func _ready() -> void:
	flat = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)
	for event in [focus_entered,focus_exited,mouse_entered,mouse_exited]:
		event.connect(queue_redraw)

func select(value: bool) -> void:
	if selected == value: return
	selected = value
	if onset: onset.kill()
	if value and not motion.reduced and not motion.instant:
		lift = 8.0
		onset = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		onset.tween_method(set_lift,lift,0.0,.13)
	else: lift = 0.0
	queue_redraw()

func set_lift(value: float) -> void:
	lift = value
	queue_redraw()

func _draw() -> void:
	if selected:
		var w := size.x
		# A notched bout ticket. The large hit target stays fixed while the print settles.
		draw_colored_polygon(PackedVector2Array([Vector2(0,3),Vector2(w,3),Vector2(w,29),Vector2(w-7,36),Vector2(w,43),Vector2(w,71),Vector2(0,71)]),Print.GOLD)
		draw_string(Print.HEAD,Vector2(16+lift,41),text,HORIZONTAL_ALIGNMENT_LEFT,-1,44,Print.NAVY)
		draw_string(Print.TYPE,Vector2(18+lift,63),description,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Print.NAVY)
		var arrow_x := w-32
		draw_polyline(PackedVector2Array([Vector2(arrow_x-5,29),Vector2(arrow_x+3,37),Vector2(arrow_x-5,45)]),Print.NAVY,2.6,true)
	else:
		var ink := Print.IVORY if has_focus() or is_hovered() else Color("e0e1df")
		draw_string(Print.HEAD,Vector2(15,49),text,HORIZONTAL_ALIGNMENT_LEFT,-1,41,ink)
		draw_line(Vector2(15,size.y-2),Vector2(size.x-16,size.y-2),Color("414655"),1,true)
