class_name FighterRosterTile
extends Button

const Print = preload("res://scripts/home_print.gd")
var character := 0
var markers := [false, false]
var selecting := false
var player := 0
var simultaneous := false
var painting: Texture2D

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flat = true
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tooltip_text = CombatModel.CHARACTERS[character] + " · " + FighterSelectPortrait.GUILDS[character].capitalize()
	accessibility_name = tooltip_text
	painting = FighterSelectPortrait.artwork(character)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for event in [resized, focus_entered, focus_exited, mouse_entered, mouse_exited]:
		event.connect(queue_redraw)

func _draw() -> void:
	if painting == null: return
	var focus := has_focus() and not simultaneous
	var highlighted := selecting or focus
	var tab: Color = FighterSelectPortrait.PLAYER_COLORS[player]
	var rim := Print.IVORY if focus else tab if selecting else Color("768298") if is_hovered() else Color("435064")
	draw_rect(Rect2(Vector2.ZERO, size), rim)
	var inset := 3.0 if highlighted else 1.0
	var photo := Rect2(inset, inset, size.x - 2 * inset, size.y - 29 - inset)
	var guild: Color = FighterSelectPortrait.COLORS[character]
	draw_rect(photo, Color("142337").lerp(guild,.35))
	draw_texture_rect_region(painting, photo, FighterSelectPortrait.thumbnail_region(character, photo.size.aspect()))
	var strip := Rect2(inset, photo.end.y, photo.size.x, size.y - photo.end.y - inset)
	draw_rect(strip, tab if selecting else Color("1a2638"))
	if simultaneous and markers[0] and markers[1]:
		draw_rect(Rect2(strip.position + Vector2(strip.size.x * .5, 0), Vector2(strip.size.x * .5, strip.size.y)), FighterSelectPortrait.PLAYER_COLORS[1])
	var text_color := Print.NAVY if selecting else Print.IVORY
	draw_string(Print.HEAD, Vector2(strip.position.x + 9, size.y - 7), CombatModel.CHARACTERS[character].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, text_color)
	# Both ownership marks stay on the same photograph for a mirror pick.
	for p in 2:
		if not markers[p]: continue
		var x := 5.0 if p == 0 else size.x - 32.0
		draw_rect(Rect2(x, 5, 27, 18), FighterSelectPortrait.PLAYER_COLORS[p])
		draw_string(Print.HEAD, Vector2(x,19), "P%d" % (p+1), HORIZONTAL_ALIGNMENT_CENTER, 27, 15, Print.NAVY)
