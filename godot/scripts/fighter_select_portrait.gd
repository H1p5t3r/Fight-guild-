class_name FighterSelectPortrait
extends Control

const Print = preload("res://scripts/home_print.gd")
const GUILDS := ["BLACKSMITHS", "MASONS", "ALCHEMISTS", "BREWERS", "FISHERMEN", "BUTCHERS"]
const COLORS := [Color("aeb4bc"), Color("99b0c2"), Color("a8ba76"), Color("d99a59"), Color("5ab5b5"), Color("dc143c")]
const PLAYER_COLORS := [Print.GOLD, Color("a5dee4")]
const PORTRAITS := ["iron-dominion", "freemason", "flashpoint", "last-orders", "undertow", "bloodletting"]
# Normalized eye positions keep the six original drawings readable at roster size.
const EYES := [Vector2(.66,.19), Vector2(.67,.35), Vector2(.70,.26), Vector2(.74,.25), Vector2(.58,.19), Vector2(.63,.34)]
static var paintings := {}

var motion := MenuMotion.new()
var player := 0
var character := -1
var previous := -1
var color_choice := 0
var previous_color := 0
var artwork_layers: Array[Node2D] = []
var arrival := 1.0:
	set(value):
		arrival = value
		for layer in artwork_layers: layer.queue_redraw()
var tween: Tween
var fighter_name: Label
var guild_name: Label
var role: Label

static func artwork(index: int) -> Texture2D:
	if not paintings.has(index):
		paintings[index] = load("res://assets/fighters/supers-v2/%s/portrait.png" % PORTRAITS[index])
	return paintings[index]

static func label_on(parent: Control, value: String, font: Font, points: int, color: Color, box: Rect2, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var item := Label.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.text = value
	item.add_theme_font_override("font", font)
	item.add_theme_font_size_override("font_size", points)
	item.add_theme_color_override("font_color", color)
	item.horizontal_alignment = align
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(item)
	item.position = box.position
	item.size = box.size
	return item

static func thumbnail_region(index: int, aspect: float) -> Rect2:
	var extent := artwork(index).get_size()
	var width := extent.x * .47
	var crop := Vector2(width, width / aspect)
	var origin: Vector2 = extent * EYES[index] - crop * Vector2(.60, .45)
	return Rect2(origin.clamp(Vector2.ZERO, extent - crop), crop)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for old in [true, false]:
		var layer := Node2D.new()
		add_child(layer)
		artwork_layers.append(layer)
		layer.draw.connect(draw_artwork.bind(layer, old))
	var right := player == 1
	var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	role = label_on(self, "", Print.TYPE, 18, Print.NAVY, Rect2(), HORIZONTAL_ALIGNMENT_CENTER)
	guild_name = label_on(self, "", Print.TYPE, 22, Print.IVORY, Rect2(), align)
	fighter_name = label_on(self, "", Print.HEAD, 89, Print.IVORY, Rect2(), align)
	resized.connect(layout)
	layout()

func layout() -> void:
	var tag_width := 54.0 if role.text != "DUMMY" else 72.0
	var tag_x := 40.0 if player == 0 else size.x - 40.0 - tag_width
	role.position = Vector2(tag_x, size.y - 123)
	role.size = Vector2(tag_width, 29)
	var guild_left := tag_x + tag_width + 12 if player == 0 else 35.0
	var guild_right := size.x - 34 if player == 0 else tag_x - 12
	guild_name.position = Vector2(guild_left, size.y - 127)
	guild_name.size = Vector2(guild_right - guild_left, 36)
	fighter_name.position = Vector2(36, size.y - 112)
	fighter_name.size = Vector2(size.x - 72, 105)
	for layer in artwork_layers: layer.queue_redraw()
	queue_redraw()

func present(index: int, choice := 0) -> void:
	if character == index and color_choice == choice: return
	var visible_index := previous if arrival < .5 and previous >= 0 else character
	previous_color = previous_color if arrival < .5 and previous >= 0 else color_choice
	previous = visible_index
	character = index
	color_choice = choice
	artwork_layers[0].material = FighterColors.material_for(maxi(0, previous), previous_color)
	artwork_layers[1].material = FighterColors.material_for(index, choice)
	queue_redraw()
	fighter_name.text = CombatModel.CHARACTERS[index].to_upper()
	guild_name.text = GUILDS[index]
	fighter_name.accessibility_name = fighter_name.text
	if tween: tween.kill()
	if previous < 0 or previous == index or motion.instant or motion.reduced or not is_visible_in_tree():
		finish_motion()
		return
	arrival = 0.0
	tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "arrival", 1.0, motion.duration(.073))

func finish_motion() -> void:
	if tween: tween.kill()
	arrival = 1.0

func is_animating() -> bool:
	return tween != null and tween.is_running()

func draw_artwork(layer: Node2D, old: bool) -> void:
	var index := previous if old else character
	if index < 0 or size.x <= 0: return
	var edge := arrival if player == 0 else 1.0 - arrival
	var left := 0.0 if (player == 0) != old else edge
	var right := edge if (player == 0) != old else 1.0
	if right <= left: return
	var image := artwork(index)
	var width := size.x - 32.0
	var height := width / image.get_size().aspect()
	var base := size.y - 133.0
	# Keep the whole original bust, at its native aspect, in its established facing.
	if player == 1:
		layer.draw_set_transform(Vector2(size.x,0), 0, Vector2(-1,1))
		var old_left := left
		left = 1.0 - right
		right = 1.0 - old_left
	var dest := Rect2(5 + width * left, base - height, width * (right-left), height)
	var region := Rect2(image.get_width()*left, 0, image.get_width()*(right-left), image.get_height())
	layer.draw_texture_rect_region(image, dest, region)
	layer.draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if character < 0 or size.x <= 0 or size.y <= 0: return
	var night := Color("0d1626")
	var accent: Color = COLORS[character]
	var base := size.y - 133.0
	# All field lighting and color are underneath the actor.
	draw_rect(Rect2(0,0,size.x,base), Color(accent,.09))
	var bottom := Rect2(0,base,size.x,size.y-base)
	draw_rect(bottom, night)
	var y := bottom.position.y
	draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(size.x,y),size,Vector2(0,size.y)]),
		PackedColorArray([Color(accent,.16),Color(accent,.16),Color(accent,.015),Color(accent,.015)]))
	draw_rect(Rect2(0,base,size.x,2), Color(accent,.70))
	draw_rect(Rect2(role.position,role.size), PLAYER_COLORS[player])
	var start := 40.0 if player == 0 else size.x - 116.0
	draw_rect(Rect2(start, size.y - 13, 76, 3), accent)
