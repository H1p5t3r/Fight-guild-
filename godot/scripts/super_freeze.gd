class_name SuperFreeze
extends Control

# Rendering only. Supers pass their deterministic, saved freeze age here. The screen
# copy precedes the tear, so this renderer never feeds back on itself.
const DEFAULT_TICKS := 54
const PORTRAITS_PATH := "res://assets/ui/super-freeze/portraits.json"
const TEAR_SHADER = preload("res://assets/ui/super-freeze/screen-tear.gdshader")
var character := 0
var accent := Color.WHITE
var facing := 1
var elapsed := 0
var duration := DEFAULT_TICKS
var reduced_motion := false
var portrait: Texture2D
var custom_portrait := false
var portrait_records: Dictionary = {}
var move_portraits: Dictionary = {}
var active_record: Dictionary = {}
var featured_faces: Array[Rect2] = []
var textures: Dictionary = {}
var tear_material: ShaderMaterial
var screen_copy: BackBufferCopy
var move_title: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var records: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PORTRAITS_PATH))
	portrait_records = records.get("fighters", {})
	move_portraits = records.get("moves", {})
	screen_copy = BackBufferCopy.new()
	screen_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(screen_copy)
	var panel := ColorRect.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tear_material = ShaderMaterial.new()
	tear_material.shader = TEAR_SHADER
	panel.material = tear_material
	add_child(panel)
	move_title = Label.new()
	move_title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	move_title.offset_top = -172
	move_title.offset_bottom = -100
	move_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_title.add_theme_font_override("font", CombatTypography.FONT)
	move_title.add_theme_font_size_override("font_size", 52)
	move_title.add_theme_color_override("font_color", Color("fff7e9"))
	move_title.add_theme_color_override("font_outline_color", Color("09090c"))
	move_title.add_theme_constant_override("outline_size", 12)
	add_child(move_title)
	resized.connect(update_material)
	clear()

func clear() -> void:
	visible = false
	elapsed = 0

func present(fighter: int, direction: int, tick: int, total: int = DEFAULT_TICKS, title: String = "", color_choice := 0) -> void:
	if fighter < 0 or fighter >= CombatModel.CHARACTERS.size() or total <= 0 or tick < 0 or tick >= total:
		clear()
		return
	character = fighter
	accent = FighterSelectPortrait.COLORS[fighter]
	FighterColors.bind(tear_material, fighter, color_choice)
	facing = -1 if direction < 0 else 1
	elapsed = tick
	duration = total
	move_title.text = title.to_upper()
	move_title.modulate.a = float(composition().alpha)
	featured_faces = []
	portrait = portrait_for(character, title)
	visible = true
	update_material()

func present_art(image: Texture2D, color: Color, direction: int, tick: int, title: String,
		total := DEFAULT_TICKS, faces: Array[Rect2] = []) -> void:
	if image == null or tick < 0 or tick >= total:
		clear()
		return
	FighterColors.bind(tear_material,0,0)
	accent = color
	portrait = image
	custom_portrait = true
	featured_faces = faces
	active_record = {"width":1.0,"center_y":.5}
	facing = direction
	elapsed = tick
	duration = total
	move_title.text = title.to_upper()
	move_title.modulate.a = float(composition().alpha)
	visible = true
	update_material()

func portrait_for(fighter: int, title: String = "") -> Texture2D:
	var record: Dictionary = portrait_records.get(CombatModel.CHARACTERS[fighter].to_lower(), {})
	var move_record: Dictionary = move_portraits.get(title, {})
	if int(move_record.get("character", -1)) == fighter: record = move_record
	active_record = record
	custom_portrait = (record.get("approved", false) or record.get("enabled", false)) and record.has("file")
	if not custom_portrait: return FightHud.portrait(fighter)
	var key := str(record.file)+":"+str(record.region)
	if not textures.has(key):
		var texture := AtlasTexture.new()
		texture.atlas = load("res://assets/ui/super-freeze/" + str(record.file))
		var rect: Array = record.region
		texture.region = Rect2(rect[0], rect[1], rect[2], rect[3])
		texture.filter_clip = true
		textures[key] = texture
	return textures[key]

func composition() -> Dictionary:
	var phase := float(elapsed) / maxf(duration - 1, 1)
	var opening := clampf(phase / 0.26, 0.0, 1.0)
	var closing := clampf((phase - 0.62) / 0.38, 0.0, 1.0)
	# Cut out a fixed strip from left to right in facing-relative coordinates,
	# then replace it from right to left. Overscan clears every ragged edge.
	var rip_front := minf(lerpf(-0.12, 1.12, smoothstep(0.0, 1.0, opening)),
		lerpf(1.12, -0.12, smoothstep(0.0, 1.0, closing)))
	return {"opening": opening, "closing": closing, "phase": phase,
		"rip_front": rip_front, "alpha": minf(opening * 2.0, 1.0) * (1.0 - closing)}

func paired_face_box(face: Rect2, right: bool, source_size: Vector2) -> Vector4:
	# Size the face against the height of the tear. Keep real paint under the
	# whole angled panel even when the arena is resized or inset.
	var aspect := maxf(size.x, 1.0) / maxf(size.y, 1.0)
	var texture_aspect := source_size.x / source_size.y
	var top_limit := 0.245 if right else 0.295
	var cover_height := maxf(0.75 - top_limit, 0.60 * aspect / texture_aspect)
	var height := maxf(0.255 / face.size.y, cover_height)
	var width := height * texture_aspect / aspect
	var target_x := 0.77 if right else 0.29
	var x := target_x - face.get_center().x * width
	var y := (0.565 - 0.13 * target_x) - face.get_center().y * height
	# Each pane covers the centre divider and both ragged edges.
	x = clampf(x, (1.0 if right else 0.60) - width, 0.40 if right else 0.0)
	y = clampf(y, 0.75 - height, top_limit)
	return Vector4(x, y, width, height)

func update_material() -> void:
	if tear_material == null or portrait == null: return
	var cue := composition()
	var atlas := portrait as AtlasTexture
	var texture: Texture2D = atlas.atlas if atlas else portrait
	var region := atlas.region if atlas else Rect2(Vector2.ZERO, texture.get_size())
	var texture_size := texture.get_size()
	tear_material.set_shader_parameter("face_atlas", texture)
	tear_material.set_shader_parameter("face_region", Vector4(region.position.x / texture_size.x,
		region.position.y / texture_size.y, region.size.x / texture_size.x, region.size.y / texture_size.y))
	var paired := featured_faces.size() == 2 and featured_faces[0].has_area() and featured_faces[1].has_area()
	tear_material.set_shader_parameter("paired", paired)
	if paired:
		tear_material.set_shader_parameter("face_box", paired_face_box(featured_faces[0], false, region.size))
		tear_material.set_shader_parameter("right_face_box", paired_face_box(featured_faces[1], true, region.size))
	else:
		var width := float(active_record.get("width", 1.0)) if custom_portrait else 0.68
		var height := width * (size.x / maxf(size.y, 1.0)) / (region.size.x / maxf(region.size.y, 1.0))
		var center_y := float(active_record.get("center_y",0.5)) if custom_portrait else 0.5
		tear_material.set_shader_parameter("face_box", Vector4((1.0 - width) * 0.5, center_y - height * 0.5, width, height))
	tear_material.set_shader_parameter("panel_pixels", size.max(Vector2.ONE))
	tear_material.set_shader_parameter("guild", accent)
	tear_material.set_shader_parameter("direction", facing)
	tear_material.set_shader_parameter("rip_front", cue.rip_front)
	tear_material.set_shader_parameter("knit_close", cue.closing)
	tear_material.set_shader_parameter("opacity", cue.alpha)
	tear_material.set_shader_parameter("reduced_motion", reduced_motion)
