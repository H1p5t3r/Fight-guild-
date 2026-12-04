class_name FighterColors
extends RefCounted

const SHADER := preload("res://assets/fighters/costumes/fighter.gdshader")
const RAMPS := preload("res://assets/fighters/costumes/color-ramps.png")
const WIN_MASKS := preload("res://assets/fighters/costumes/win-masks.png")
enum Surface { BODY, SWING, WIN_PRINT }
const NAMES := ["Tempered Steel", "Garnet", "Nightshade", "Bottle Green", "Coral", "Cobalt"]
const ORIGINAL := [Color("875648"), Color("384d9e"), Color("887b46"), Color("973e37"), Color("197d87"), Color("ad3043")]
const ALTERNATE := [Color("4284a4"), Color("b63862"), Color("ad70c7"), Color("368962"), Color("ef7359"), Color("497ddd")]
static var materials := {}

static func label(fighter: int, choice: int) -> String:
	return NAMES[fighter] if choice == 1 else "Original"

static func swatch(fighter: int, choice: int) -> Color:
	return ALTERNATE[fighter] if choice == 1 else ORIGINAL[fighter]

# A reservation belongs to (fighter, color). Only a mirror needs arbitration.
static func versus(fighters: Array, choices: Array, priority: int = 0) -> Array:
	var pair := choices.duplicate()
	if fighters[0] == fighters[1] and pair[0] == pair[1]:
		pair[1 - priority] = 1 - int(pair[priority])
	return pair

static func bind(brush: ShaderMaterial, fighter: int, choice: int) -> void:
	var index := fighter if choice == 1 else -1
	if brush.get_meta("costume_index", -1) == index: return
	if index >= 0: brush.set_shader_parameter("color_ramps", RAMPS)
	brush.set_shader_parameter("alternate_fighter", index)
	brush.set_meta("costume_index", index)

static func material_for(fighter: int, choice: int, surface := Surface.BODY) -> ShaderMaterial:
	if choice == 0: return null
	var key := Vector2i(fighter, surface)
	if not materials.has(key):
		var brush := ShaderMaterial.new()
		brush.shader = SHADER
		if surface == Surface.SWING: brush.set_shader_parameter("vertex_paint", true)
		if surface == Surface.WIN_PRINT:
			brush.set_shader_parameter("win_print", true)
			brush.set_shader_parameter("win_masks", WIN_MASKS)
		bind(brush, fighter, choice)
		materials[key] = brush
	return materials[key]
