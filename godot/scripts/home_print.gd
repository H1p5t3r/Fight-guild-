extends Control
## A fight programme for the home screen. The film is baked from real exchanges on a separate simulation.

signal title_closed
signal opening_started
signal command_reveal(progress: float)

const POSTERS := [
	preload("res://assets/ui/main-event/shark-anvil.webp"),
	preload("res://assets/ui/main-event/smoke-tapper.webp"),
	preload("res://assets/ui/main-event/fillet-hammer.webp")
]
const FILMS := [
	preload("res://assets/ui/main-event/shark-anvil.ogv"),
	preload("res://assets/ui/main-event/smoke-tapper.ogv"),
	preload("res://assets/ui/main-event/fillet-hammer.ogv")
]
const CARD_FOR := [0,2,1,1,0,2]
const RIVAL := [4,5,3,2,0,1]
const COMMANDS := ["VERSUS","COMBO TRIALS","TRAINING","COMBAT LAB"]
const DESCRIPTIONS := ["Local or online matches","Learn a sequence with each fighter","Practice combos and defense","Edit moves, hitboxes and combat rules"]
const HEAD = preload("res://assets/ui/main-event/BarlowCondensed-ExtraBold.ttf")
const TYPE = preload("res://Content/Fonts/BarlowCondensedSemibold.woff2")
const BODY = preload("res://Content/Fonts/BarlowCondensed.woff2")
const BRAND = preload("res://assets/ui/project-g-wordmark.svg")
const FRAME := Vector2(1280,720)
const NAVY := Color("10162a")
const IVORY := Color("fff3d8")
const GOLD := Color("ffc260")
const MUTED := Color("bcc1cc")
const REVEAL_TIME := .24
# The three prints have equal footage length, in a different order for each headline bout.
const FILM_SECONDS := 148.0/30.0
const DURATION := FILM_SECONDS + REVEAL_TIME

var motion := MenuMotion.new()
var character := 5
var accent := Color("dc143c")
var mode := 0
var poster := TextureRect.new()
var coating := ShaderMaterial.new()
var title_card := Control.new()
var player := VideoStreamPlayer.new()
var film_mat := ColorRect.new()
var skip_hint := Label.new()
var title_time := 0.0
var landing := false
var landing_time := 0.0
var trim := 0.0
var reveal := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	coating.shader = preload("res://assets/ui/main-event/poster.gdshader")
	poster.material = coating
	poster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	poster.stretch_mode = TextureRect.STRETCH_SCALE
	poster.texture = POSTERS[CARD_FOR[character]]
	add_child(poster)
	poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_card)
	title_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_mat.color = NAVY
	film_mat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_card.add_child(film_mat)
	film_mat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	player.expand = true
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_card.add_child(player)
	player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	player.finished.connect(land)
	skip_hint.text = "Enter   ·   Skip"
	skip_hint.add_theme_font_override("font",TYPE)
	skip_hint.add_theme_font_size_override("font_size",17)
	skip_hint.add_theme_color_override("font_color",IVORY)
	skip_hint.add_theme_color_override("font_outline_color",NAVY)
	skip_hint.add_theme_constant_override("outline_size",4)
	skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_hint.position = Vector2(1010,671)
	skip_hint.size = Vector2(220,26)
	skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_card.add_child(skip_hint)
	title_card.hide()

func present(index: int, color: Color) -> void:
	var changed: bool = CARD_FOR[index] != CARD_FOR[character]
	character = index
	accent = color
	poster.texture = POSTERS[CARD_FOR[index]]
	if changed:
		trim = 0.0 if motion.reduced or motion.instant else .023
		coating.set_shader_parameter("push",trim)

func set_mode(index: int) -> void:
	mode = index

func open_title() -> void:
	if motion.reduced or motion.instant or not is_visible_in_tree(): return
	player.stop()
	title_time = 0
	landing_time = 0
	landing = false
	set_reveal(0)
	title_card.show()
	film_mat.show()
	player.stream = FILMS[CARD_FOR[character]]
	player.show()
	skip_hint.hide()
	opening_started.emit()
	player.play()

func set_sound(enabled: bool, volume: float) -> void:
	player.bus = &"Combat" if AudioServer.get_bus_index(&"Combat") >= 0 else &"Master"
	player.volume = volume if enabled else 0.0

func set_reveal(value: float) -> void:
	reveal = value
	command_reveal.emit(value)

func land() -> void:
	if not title_card.visible or landing: return
	landing = true
	landing_time = 0
	player.hide()
	film_mat.hide()
	skip_hint.hide()
	trim = .022
	coating.set_shader_parameter("push",trim)

func finish_title() -> void:
	if not title_card.visible: return
	title_card.hide()
	player.stop()
	player.stream = null
	landing = false
	trim = 0.0
	coating.set_shader_parameter("push",trim)
	set_reveal(1.0)
	title_closed.emit()

func finish_motion() -> void:
	finish_title()
	trim = 0.0
	coating.set_shader_parameter("push",trim)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if title_card.visible:
		if landing:
			landing_time += delta
			set_reveal(smoothstep(0,REVEAL_TIME,landing_time))
			if landing_time >= REVEAL_TIME: finish_title()
		else:
			title_time += delta
			skip_hint.visible = title_time > .55 and title_time < FILM_SECONDS-.15
			# Some audio drivers retire the final video buffer one update later.
			if title_time >= FILM_SECONDS+.25: land()
	if trim > 0.0:
		trim = 0.0 if motion.reduced or motion.instant else maxf(0.0,trim-delta*.052)
		coating.set_shader_parameter("push",trim)

func _input(event: InputEvent) -> void:
	if not title_card.visible or not is_visible_in_tree(): return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		skip_hint.text = "South   ·   Skip"
	if event is InputEventMouseButton or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		if event.is_pressed():
			finish_title()
			get_viewport().set_input_as_handled()
	elif (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		finish_title()
	elif event is InputEventJoypadMotion and absf(event.axis_value)>.64:
		finish_title()
