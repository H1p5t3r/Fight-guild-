class_name FighterSelectPortrait
extends Control

const GUILDS := ["BLACKSMITHS", "MASONS", "ALCHEMISTS", "BREWERS", "FISHERMEN", "BUTCHERS"]
const COLORS := [Color("aeb4bc"), Color("99b0c2"), Color("a8ba76"), Color("d99a59"), Color("5ab5b5"), Color("dc143c")]
const PLAYER_COLORS := [GuildTheme.BRASS, Color("79c8d2")]
const LINES := ["HOLD THE LINE.", "BREAK THE WALL.", "BREATHE IT IN.", "LAST ORDERS.", "SMELL BLOOD.", "CUT DEEP."]
const PORTRAITS := ["iron-dominion", "freemason", "flashpoint", "last-orders", "undertow", "bloodletting"]
static var portraits := {}

var motion := MenuMotion.new()
var player := 0
var character := -1
var previous := -1
var editing := false
var arrival := 1.0:
	set(value):
		arrival = value
		queue_redraw()
var tween: Tween
var fighter_name: Label
var guild_name: Label
var role: Label

static func artwork(index: int) -> Texture2D:
	if not portraits.has(index):
		portraits[index] = load("res://assets/fighters/supers-v2/%s/portrait.png" % PORTRAITS[index])
	return portraits[index]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(252, 210)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	fighter_name = make_label(42, -79, -35, Control.PRESET_BOTTOM_WIDE)
	fighter_name.add_theme_font_override("font", InkMenu.FONT)
	guild_name = make_label(17, -42, -14, Control.PRESET_BOTTOM_WIDE)
	role = make_label(17, 16, 42, Control.PRESET_TOP_WIDE)
	role.add_theme_font_override("font", GuildTheme.SEMIBOLD)
	resized.connect(queue_redraw)

func make_label(font_size: int, top: float, bottom: float, preset: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", InkMenu.PAPER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if player == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	add_child(label)
	label.set_anchors_and_offsets_preset(preset)
	label.offset_left = 20
	label.offset_right = -20
	label.offset_top = top
	label.offset_bottom = bottom
	return label

func present(index: int) -> void:
	if character == index: return
	if tween: tween.kill()
	previous = character
	character = index
	fighter_name.text = CombatModel.CHARACTERS[index].to_upper()
	guild_name.text = GUILDS[index]
	guild_name.add_theme_color_override("font_color", COLORS[index])
	if previous < 0 or motion.instant or not is_visible_in_tree():
		finish_motion()
		return
	arrival = 0.0
	tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "arrival", 1.0, motion.duration(0.18))

func finish_motion() -> void:
	if tween: tween.kill()
	arrival = 1.0

func is_animating() -> bool:
	return tween != null and tween.is_running()

func draw_bust(index: int, alpha: float) -> void:
	var image := artwork(index)
	var factor := minf((size.x - 14.0) / image.get_width(), (size.y - 105.0) / image.get_height())
	var extent := image.get_size() * factor
	# Preserve the painted crop and only mirror the direction, keeping the
	# portrait completely inside its card even in a narrow window.
	var origin := Vector2((size.x - extent.x) * 0.5, size.y - 78.0 - extent.y)
	var facing := 1.0 if player == 0 else -1.0
	draw_set_transform(origin + Vector2(extent.x if player == 1 else 0.0, 0), 0.0, Vector2(facing, 1.0))
	draw_texture_rect(image, Rect2(Vector2.ZERO, extent), false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if character < 0: return
	var accent: Color = COLORS[character]
	var frame := Rect2(Vector2.ONE, size - Vector2(2, 2))
	draw_rect(frame, Color("161d27"))
	InkMenu.fill(self, PackedVector2Array([Vector2(2, size.y * 0.28), Vector2(size.x - 2, size.y * 0.15),
		Vector2(size.x - 2, size.y - 79), Vector2(2, size.y - 79)]), accent.darkened(0.72))
	if previous >= 0 and arrival < 1.0: draw_bust(previous, 1.0)
	draw_bust(character, arrival)
	draw_rect(Rect2(1, size.y - 80, size.x - 2, 79), Color("11151e"))
	draw_rect(Rect2(1, size.y - 80, size.x - 2, 2), Color(accent, 0.6))
	draw_rect(frame, accent if editing else Color("414956"), false, 2.0, true)
	draw_rect(Rect2(2, 2, size.x - 4, 4), accent if editing else Color(accent, 0.65))
