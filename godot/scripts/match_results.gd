extends Control
## The final whistle. The two columns always refer to player sides, including mirrors.

signal action_chosen(id: String)
signal sound_requested(cue: String)

const Print = preload("res://scripts/home_print.gd")
const PAINTINGS := [
	preload("res://assets/ui/victory/anvil.webp"), preload("res://assets/ui/victory/hammer.webp"),
	preload("res://assets/ui/victory/smoke.webp"), preload("res://assets/ui/victory/tapper.webp"),
	preload("res://assets/ui/victory/shark.webp"), preload("res://assets/ui/victory/fillet.webp")
]
const ART_WIDTH := 690.0
const PAPER := Color("f5ead5")
const INK := Color("151c2b")
const SLATE := Color("465064")
const LINE := Color("4a5260")
const SIDE_NAMES := ["P1", "P2"]

var motion: MenuMotion
var character := 0
var accent := Color.WHITE
var sheet := Control.new()
var ink := Node2D.new()
var illustration := Node2D.new()
var credit := Control.new()
var winner_name: Label
var winner_side: Label
var guild: Label
var mode: Label
var sides: Array[Label] = []
var scrums: Array[Label] = []
var records: Array[Label] = []
var status: Label
var actions := {}
var last_action := ""
var arrival: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sheet.size = Print.FRAME
	sheet.clip_contents = true
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)
	sheet.draw.connect(func(): sheet.draw_rect(Rect2(Vector2.ZERO, Print.FRAME), Color("111a2b")))
	sheet.add_child(illustration)
	illustration.draw.connect(draw_illustration)
	sheet.add_child(ink)
	ink.draw.connect(draw_print)
	sheet.add_child(credit)
	credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	credit.draw.connect(draw_credit)
	winner_side = lettering(credit, "", Rect2(51, 507, 95, 36), Print.HEAD, 25, INK, HORIZONTAL_ALIGNMENT_CENTER)
	guild = lettering(credit, "", Rect2(160, 510, 420, 32), Print.TYPE, 23, Print.IVORY)
	winner_name = lettering(credit, "", Rect2(45, 529, 620, 133), Print.HEAD, 118, Print.IVORY)
	lettering(sheet, "MATCH RESULT", Rect2(735, 61, 300, 64), Print.HEAD, 52, Print.IVORY)
	mode = lettering(sheet, "", Rect2(1003, 72, 226, 47), Print.TYPE, 20, Print.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	lettering(sheet, "FINAL SCORE", Rect2(757, 146, 224, 47), Print.HEAD, 35, INK)
	lettering(sheet, "FIRST TO 2 SCRUMS", Rect2(993, 152, 214, 38), Print.TYPE, 20, SLATE, HORIZONTAL_ALIGNMENT_RIGHT)
	for p in 2:
		var x := 752 + 237 * p
		sides.append(lettering(sheet, "", Rect2(x, 204, 223, 34), Print.TYPE, 22, SLATE, HORIZONTAL_ALIGNMENT_CENTER))
		scrums.append(lettering(sheet, "", Rect2(x, 218, 223, 124), Print.HEAD, 105, INK, HORIZONTAL_ALIGNMENT_CENTER))
	lettering(sheet, "MATCH RECORD", Rect2(757, 367, 193, 40), Print.HEAD, 30, Print.IVORY)
	lettering(sheet, "This matchup", Rect2(758, 402, 179, 23), Print.BODY, 19, Print.MUTED)
	for p in 2:
		var x := 966 + 137 * p
		lettering(sheet, SIDE_NAMES[p], Rect2(x, 359, 96, 24), Print.TYPE, 18, Print.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		records.append(lettering(sheet, "", Rect2(x, 380, 96, 48), Print.HEAD, 44, Print.IVORY, HORIZONTAL_ALIGNMENT_CENTER))
	status = lettering(sheet, "", Rect2(738, 437, 493, 34), Print.TYPE, 21, Print.GOLD)
	make_action("rematch", "Instant Rematch", Rect2(735, 477, 495, 63))
	make_action("results_home", "Main Menu", Rect2(735, 552, 495, 60))
	make_action("results_fighters", "Change fighters", Rect2(735, 636, 231, 42), true)
	make_action("return_lobby", "Online lobby", Rect2(735, 636, 231, 42), true)
	resized.connect(layout)
	layout()

func lettering(parent: Node, value: String, box: Rect2, font: Font, points: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	label.position = box.position
	label.size = box.size
	parent.add_child(label)
	return label

func layout() -> void:
	# The parent page sits inside 40px side margins and a 50px menu footer.
	sheet.position = Vector2(-40, -24)
	sheet.scale = (size + Vector2(80, 98)) / Print.FRAME

func make_action(id: String, caption: String, box: Rect2, minor := false) -> void:
	var button := Button.new()
	button.text = caption
	button.accessibility_name = caption
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", Print.TYPE if minor else Print.HEAD)
	button.add_theme_font_size_override("font_size", 24 if minor else 36)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		var lit: bool = state in ["hover", "hover_pressed", "pressed", "focus"]
		style.bg_color = Color.TRANSPARENT if minor else Color("202b3d")
		style.border_color = LINE
		style.set_border_width_all(0 if minor else 1)
		if lit:
			style.bg_color = Print.GOLD
			style.border_color = Print.IVORY
			style.set_border_width_all(2)
		style.set_content_margin_all(0)
		style.content_margin_left = 12 if minor else 21
		button.add_theme_stylebox_override(state, style)
		var key := "font_color" if state == "normal" else "font_%s_color" % state
		var color := INK if lit else Print.IVORY
		if state == "disabled": color = Print.MUTED
		button.add_theme_color_override(key, color)
	if not minor: button.draw.connect(draw_action.bind(button, id))
	button.position = box.position
	button.size = box.size
	sheet.add_child(button)
	button.focus_entered.connect(func():
		if last_action != "" and last_action != id: sound_requested.emit("move")
		last_action = id)
	button.mouse_entered.connect(func():
		if is_visible_in_tree() and button.is_visible_in_tree() and not button.disabled: button.grab_focus())
	button.pressed.connect(func():
		sound_requested.emit("confirm")
		action_chosen.emit(id))
	actions[id] = button

func draw_action(button: Button, id: String) -> void:
	var color := Print.IVORY
	if button.disabled: color = Print.MUTED
	elif button.has_focus() or button.is_hovered(): color = INK
	var center := Vector2(button.size.x - 36, button.size.y * 0.5)
	if id == "rematch":
		button.draw_arc(center, 10, deg_to_rad(-143), deg_to_rad(152), 30, color, 2.6, true)
		button.draw_polyline(PackedVector2Array([center+Vector2(-8,-15), center+Vector2(-8,-6), center+Vector2(1,-6)]), color, 2.6, true)
	else:
		button.draw_line(center-Vector2(10,0), center+Vector2(9,0), color, 2.6, true)
		button.draw_polyline(PackedVector2Array([center+Vector2(2,-7), center+Vector2(9,0), center+Vector2(2,7)]), color, 2.6, true)

func present(winner: int, fighters: Array, online: bool, final_score: Array, match_record: Array, colors: Array = [0, 0]) -> void:
	character = int(fighters[winner])
	illustration.material = FighterColors.material_for(character, colors[winner], FighterColors.Surface.WIN_PRINT)
	illustration.queue_redraw()
	accent = FighterSelectPortrait.COLORS[character]
	winner_name.text = CombatModel.CHARACTERS[character].to_upper()
	winner_side.text = "%s WINS" % SIDE_NAMES[winner]
	guild.text = FighterSelectPortrait.GUILDS[character]
	if colors[winner] == 1: guild.text += "  /  " + FighterColors.label(character, 1).to_upper()
	mode.text = "ONLINE VERSUS" if online else "LOCAL VERSUS"
	for p in 2:
		sides[p].text = "%s  /  %s" % [SIDE_NAMES[p], CombatModel.CHARACTERS[int(fighters[p])].to_upper()]
		scrums[p].text = str(final_score[p])
		scrums[p].add_theme_color_override("font_color", INK if p == winner else Color("596271"))
		var count := str(match_record[p])
		var font_size := 44
		while Print.HEAD.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > 92 and font_size > 14:
			font_size -= 2
		records[p].add_theme_font_size_override("font_size", font_size)
		records[p].text = count
	actions.results_fighters.visible = not online
	actions.return_lobby.visible = online
	last_action = ""
	set_rematch_state(false, false, true)
	credit.queue_redraw()
	ink.queue_redraw()

func set_rematch_state(requested: bool, offered: bool, connected: bool) -> void:
	var button: Button = actions.rematch
	button.disabled = requested or not connected
	status.text = ""
	if not connected: status.text = "Opponent left the match."
	elif requested: status.text = "Waiting for opponent…"
	elif offered: status.text = "Opponent requested a rematch."
	button.text = "Accept Rematch" if offered and not requested and connected else "Instant Rematch"
	button.accessibility_name = button.text
	button.accessibility_description = status.text
	var choices: Array = [actions.results_home, actions.return_lobby if actions.return_lobby.visible else actions.results_fighters]
	if not button.disabled: choices.push_front(button)
	for i in choices.size():
		var choice: Button = choices[i]
		var previous: NodePath = choice.get_path_to(choices[posmod(i-1, choices.size())])
		var following: NodePath = choice.get_path_to(choices[(i+1) % choices.size()])
		choice.focus_neighbor_top = previous
		choice.focus_previous = previous
		choice.focus_neighbor_bottom = following
		choice.focus_next = following
	if button.disabled and is_visible_in_tree() and (button.has_focus() or get_viewport().gui_get_focus_owner() == null):
		actions.results_home.grab_focus()

func enter() -> void:
	finish()
	if motion.instant or motion.reduced: return
	credit.position.y = 10
	credit.modulate.a = 0.0
	arrival = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	arrival.tween_property(credit, "position:y", 0.0, 0.23)
	arrival.tween_property(credit, "modulate:a", 1.0, 0.19)

func finish() -> void:
	if arrival: arrival.kill()
	credit.position = Vector2.ZERO
	credit.modulate.a = 1.0

func draw_credit() -> void:
	credit.draw_rect(Rect2(51, 508, 95, 35), accent.lightened(0.33))
	credit.draw_line(Vector2(52,667), Vector2(326,667), Color(Print.IVORY,.6), 1, true)

func draw_illustration() -> void:
	var texture: Texture2D = PAINTINGS[character]
	var region := Rect2(0, 0, texture.get_width(), texture.get_width() * 720.0 / ART_WIDTH)
	illustration.draw_texture_rect_region(texture, Rect2(0, 0, ART_WIDTH, 720), region)

func draw_print() -> void:
	var navy := Color("0b1221")
	ink.draw_polygon(PackedVector2Array([Vector2(0, 365), Vector2(ART_WIDTH, 365), Vector2(ART_WIDTH, 720), Vector2(0, 720)]),
		PackedColorArray([Color(navy,0), Color(navy,0), Color(navy,.96), Color(navy,.96)]))
	ink.draw_rect(Rect2(0, 0, 252, 73), Color("111a2bdc"))
	ink.draw_texture_rect(Print.BRAND, Rect2(43, 18, 161, 40), false)
	ink.draw_rect(Rect2(ART_WIDTH, 0, 5, 720), accent)
	ink.draw_line(Vector2(735,45), Vector2(1230,45), LINE, 1,true)
	ink.draw_rect(Rect2(735,139,495,210), PAPER)
	ink.draw_rect(Rect2(735,139,495,5), accent)
	ink.draw_line(Vector2(757,194), Vector2(1208,194), Color("b9b3a9"), 1,true)
	ink.draw_line(Vector2(982,215), Vector2(982,327), Color("c7beb0"), 1,true)
	ink.draw_rect(Rect2(735,349,495,88), Color("263248"))
	ink.draw_line(Vector2(1073,401), Vector2(1091,401), Print.MUTED, 2,true)
	ink.draw_line(Vector2(735,626), Vector2(1230,626), LINE, 1,true)
