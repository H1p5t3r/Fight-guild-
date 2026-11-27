extends Control

var palette := MenuPalette.new()
var motion := MenuMotion.new()
var fighters := [5, 4]
var dominant_player := 0
var online := false
var contest := 0.0:
	set(value):
		contest = value
		queue_redraw()
var surge := 0.0:
	set(value):
		surge = value
		queue_redraw()
var clash_tween: Tween
var page := "home"
var travel := Vector2.ZERO:
	set(value):
		travel = value
		queue_redraw()
var display_accent := FighterSelectPortrait.COLORS[5]:
	set(value):
		display_accent = value
		queue_redraw()
var clash_amount := 0.0:
	set(value):
		clash_amount = value
		queue_redraw()
var side_darkness := 0.0:
	set(value):
		side_darkness = value
		queue_redraw()
var scene_tween: Tween
var color_tween: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	palette.changed.connect(retint)
	display_accent = palette.accent

func retint() -> void:
	if color_tween: color_tween.kill()
	if motion.instant or motion.reduced:
		display_accent = palette.accent
		return
	color_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	color_tween.tween_property(self, "display_accent", palette.accent, motion.duration(0.30))

func set_page(value: String, fresh: bool = false) -> void:
	page = value
	if scene_tween: scene_tween.kill()
	if fresh or motion.instant or motion.reduced:
		clash_amount = 1.0 if page == "fighters" else 0.0
		side_darkness = 1.0 if page == "sides" else 0.0
		return
	scene_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	scene_tween.tween_property(self, "clash_amount", 1.0 if page == "fighters" else 0.0, motion.duration(0.38))
	scene_tween.tween_property(self, "side_darkness", 1.0 if page == "sides" else 0.0, motion.duration(0.38))

func set_matchup(chosen: Array, player: int, remote: bool) -> void:
	var changed: bool = fighters != chosen or dominant_player != player or online != remote
	fighters = chosen.duplicate()
	dominant_player = player
	online = remote
	if not changed: return
	if clash_tween: clash_tween.kill()
	var target := 0.065 if player == 0 else -0.065
	if motion.instant or motion.reduced or not is_visible_in_tree():
		contest = target
		surge = 0.0
		return
	surge = 1.0
	clash_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	clash_tween.tween_property(self, "contest", target, motion.duration(0.28))
	clash_tween.tween_property(self, "surge", 0.0, motion.duration(0.28))

func finish_motion() -> void:
	if scene_tween: scene_tween.kill()
	if color_tween: color_tween.kill()
	display_accent = palette.accent
	clash_amount = 1.0 if page == "fighters" else 0.0
	side_darkness = 1.0 if page == "sides" else 0.0
	if clash_tween: clash_tween.kill()
	contest = 0.065 if dominant_player == 0 else -0.065
	surge = 0.0

func is_animating() -> bool:
	return (clash_tween != null and clash_tween.is_running()) or (scene_tween != null and scene_tween.is_running()) or (color_tween != null and color_tween.is_running())

func clash_color(color: Color) -> Color:
	return Color(color, color.a * clash_amount)

func draw_clash(w: float, h: float) -> void:
	var left: Color = FighterSelectPortrait.COLORS[fighters[0]].darkened(0.83)
	var right: Color = FighterSelectPortrait.COLORS[fighters[1]].darkened(0.83) if not online else InkMenu.INK
	draw_rect(Rect2(Vector2.ZERO, size), clash_color(right))
	var split := w * (0.50 + contest * 0.5)
	InkMenu.fill(self, PackedVector2Array([Vector2.ZERO, Vector2(split + 108.0, 0), Vector2(split - 108.0, h), Vector2(0, h)]), clash_color(left))
	draw_line(Vector2(split + 108.0, 0), Vector2(split - 108.0, h), clash_color(Color("242a36")), 2.0, true)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var pan := travel * Vector2(w * 0.13, h * 0.10)
	draw_rect(Rect2(Vector2.ZERO, size), display_accent)
	# The same pitch-long ink planes remain in view as the menu camera travels.
	# Their slower parallax, shared dot field and white rail expose the route between pages.
	InkMenu.fill(self, PackedVector2Array([Vector2(0, 0), Vector2(w * 0.49 - pan.x * 0.20, 0), Vector2(w * 0.31 - pan.x * 0.20, h * 0.68), Vector2(w * 0.38 - pan.x * 0.20, h), Vector2(0, h)]), InkMenu.INK)
	if side_darkness > 0.0:
		InkMenu.fill(self, PackedVector2Array([Vector2(0, h * 0.17), Vector2(w, h * 0.11), Vector2(w, h * 0.88), Vector2(0, h * 0.94)]), Color(display_accent.darkened(0.83), side_darkness))
	for row in range(-4, 38):
		for column in range(0, 66):
			var point := Vector2(w * 0.66 + column * 18 + (row % 2) * 9, row * 18) - pan
			if point.x >= 0 and point.x < w and point.y >= 0 and point.y < h * 0.76: draw_circle(point, 2.0, Color(0.035, 0.035, 0.047, 0.30))
	InkMenu.fill(self, PackedVector2Array([Vector2(w * 0.75 - pan.x, 0), Vector2(w * 0.8 - pan.x, 0), Vector2(w * 0.51 - pan.x, h * 0.77)]), InkMenu.PAPER)
	InkMenu.fill(self, PackedVector2Array([Vector2(w * 0.82 - pan.x, 0), Vector2(w * 0.85 - pan.x, 0), Vector2(w * 0.57 - pan.x, h * 0.77)]), InkMenu.INK)
	if clash_amount > 0.0: draw_clash(w, h)
	InkMenu.fill(self, PackedVector2Array([Vector2(0, h - 66), Vector2(w * 0.38, h - 50), Vector2(w, h - 76), Vector2(w, h), Vector2(0, h)]), InkMenu.INK)
	InkMenu.fill(self, PackedVector2Array([Vector2(w * 0.86, h - 78), Vector2(w, h - 94), Vector2(w, h - 82), Vector2(w * 0.75, h - 54)]), InkMenu.PAPER)
