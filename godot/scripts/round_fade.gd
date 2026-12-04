class_name RoundFade
extends ColorRect

## Covers the live arena and menus with one uninterrupted round-change fade.
signal covered

const FADE_OUT := 0.30
const FADE_IN := 0.35

var phase := "clear"
var elapsed := 0.0
var waiting: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	waiting = Label.new()
	waiting.text = "Waiting for your rival…"
	waiting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	waiting.add_theme_font_override("font", GuildTheme.SEMIBOLD)
	waiting.add_theme_color_override("font_color", GuildTheme.MUTED)
	add_child(waiting)
	waiting.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	waiting.offset_top = -58
	clear()

func clear() -> void:
	phase = "clear"
	waiting.hide()
	color = Color.TRANSPARENT
	hide()
	set_process(false)

func close(instant: bool) -> void:
	phase = "closing"
	elapsed = 0.0
	color = Color(0, 0, 0, 0)
	show()
	set_process(true)
	if instant:
		color = Color.BLACK
		phase = "covered"
		covered.emit()

func reveal(instant: bool) -> void:
	if phase != "covered": return
	if instant:
		clear()
		return
	waiting.hide()
	phase = "opening"
	elapsed = 0.0

func _process(delta: float) -> void:
	elapsed += delta
	match phase:
		"closing":
			color.a = smoothstep(0, FADE_OUT, elapsed)
			if elapsed >= FADE_OUT:
				color = Color.BLACK
				phase = "black_frame"
		"black_frame":
			# Keep one fully black frame on the outgoing scene before switching.
			phase = "covered"
			elapsed = 0.0
			covered.emit()
		"covered":
			if elapsed >= 1.0: waiting.show()
		"opening":
			color.a = 1.0 - smoothstep(0, FADE_IN, elapsed)
			if elapsed >= FADE_IN: clear()
