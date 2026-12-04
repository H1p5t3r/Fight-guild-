extends RefCounted
## Native Smoke actor and live attack boxes for the DLC matchup test and recording.
enum Cast { CLOSE_OBSIDIAN = 14, VENOM_SABRE = 15, FURNACE_CLEAVER = 16, FAR_OBSIDIAN = 25 }
var model := CombatModel.new()
var load_error := ""

func _init() -> void:
	var batch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	load_error = model.load_file("res://data/workshop/" + str(batch.file))

func reset(hearth_facing: int) -> void:
	model.reset([2, 5])
	model.core.preview_place(0, 67000 if hearth_facing > 0 else 33000, 0, 0)
	model.core.preview_place(1, 6000 if hearth_facing > 0 else 94000, 0, 0)
	model.step(0, 0)

func cast(slot: int) -> bool:
	return model.core.preview_begin(0, slot) == 1

func attack_boxes() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for kind in [2, 4]: # The backhands are melee. Both crystal casts emit projectiles.
		var raw: PackedInt32Array = model.core.boxes(0, kind)
		for i in range(0, raw.size(), 4):
			var corner := Vector2(raw[i], -raw[i+3]) * .01
			var extent := Vector2(raw[i+2]-raw[i], raw[i+3]-raw[i+1]) * .01
			result.append(Rect2(corner, extent))
	return result
