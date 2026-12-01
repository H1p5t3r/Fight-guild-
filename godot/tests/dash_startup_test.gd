extends SceneTree

var failures := 0
var model := CombatModel.new()

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func place(character: int, sign_: int) -> void:
	model.reset([character, 4 if character != 4 else 0])
	model.core.preview_place(0, 30000 if sign_ > 0 else 70000, 0, 10000)
	model.core.preview_place(1, 90000 if sign_ > 0 else 10000, 0, 10000)
	model.step(0, 0)

func gait() -> Dictionary:
	return model.locomotion.at(model.frame(), 0)

func verify_air(character: int, direction: int, backward: bool) -> void:
	var sign_ := -direction if backward else direction
	var first_cancel := 6 if backward else 18
	var duration := 11 if backward else 24
	var speed := 629 if backward else 2759
	place(character, sign_)
	model.step(8, 0)
	for tick in 10: model.step(0, 0)
	var anchor_x := model.core.read_value(0, 0)
	var anchor_y := model.core.read_value(0, 1)
	var before := model.core.snapshot()
	var dash_input := 512 | ((1 if sign_ > 0 else 2) if backward else 0)
	for frame in range(1, duration + 1):
		model.step(dash_input if frame == 1 else 0, 0)
		var travel := frame if backward else maxi(0, frame - 17)
		check(model.core.read_value(0, 0) == anchor_x + travel*direction*speed, "Wrong horizontal travel on F%d" % frame)
		check(model.core.read_value(0, 1) == anchor_y, "Dash lost altitude before completion")
		var audible := model.cues.events_at(model.frame()-1).any(func(c: Dictionary) -> bool: return c.get("motion_sound") == "air_dash")
		check(audible == (frame == 1), "Air wake must sound only at accepted startup")
		if frame == 1:
			check(gait().wake.x == anchor_x and gait().wake.direction == direction, "Incorrect launch anchor or facing")
	var recorded := gait().duplicate(true)
	var final_hash := model.state_hash()
	check(not recorded.has("wake"), "Wake persisted after launch")
	model.step(0, 0)
	check(model.core.read_value(0, 1) < anchor_y, "Dash did not fall after its final frame")
	check(model.core.restore(before), "Dash snapshot rejected")
	for frame in range(1, duration + 1): model.step(dash_input if frame == 1 else 0, 0)
	check(gait() == recorded and model.state_hash() == final_hash, "Replayed movement diverged")
	check(model.core.restore(before), "Cancel snapshot rejected")
	for frame in range(1, first_cancel + 1):
		# Buffer an air jab just before the actionable boundary.
		model.step(dash_input if frame == 1 else 16 if frame == first_cancel - 2 else 0, 0)
		check((model.core.read_value(0, 4) >= 0) == (frame == first_cancel), "Wrong attack cancel on F%d" % frame)
	check(model.core.restore(before), "Rollback correction snapshot rejected")
	model.step(0, 0)
	check(not gait().has("wake"), "Corrected dash left a predicted streak")
	check(not model.cues.events_at(model.frame()-1).any(func(c: Dictionary) -> bool: return c.has("motion_sound")), "Corrected dash retained predicted audio")

func run() -> void:
	var batch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	check(model.load_file("res://data/workshop/" + str(batch.file)).is_empty(), "Cannot load match kit")
	for direction in [-1, 1]:
		for character in [2,3,5]:
			verify_air(character, direction, false)
		verify_air(3, direction, true)
	for character in 6:
		place(character, 1)
		model.step(2, 0)
		check(not gait().has("dust"), "A walk emitted launch dust")
		model.step(512, 0)
		var run := bool(model.core.read_value(0, 40))
		check(gait().has("dust") == run, "Run-start cloud disagrees with accepted action")
		check(model.cues.events_at(model.frame()-1).any(func(c: Dictionary) -> bool: return c.get("motion_sound") == "run_start") == run, "Run foley missed the dust frame")
		for tick in 24: model.step(512, 0)
		check(not gait().has("dust"), "Holding run repeatedly emitted dust")
		model.step(0, 0)
		model.step(512, 0)
		check(gait().has("dust") == run, "Second run missed its own start")
	place(5,1)
	for frame in range(1,9):
		model.step(8 if frame==1 else 512 if frame==5 else 0, 0)
		check((model.core.read_value(0,70) == 1) == (frame == 8), "Instant air dash eligibility on jump F%d" % frame)
	place(4,1)
	model.step(8,0)
	for tick in 10: model.step(0,0)
	model.step(512,0)
	check(not gait().has("wake"), "Disabled dash produced launch ink")
	print("Dash trajectories, cancel boundaries, dust, startup ink and rollback: %d failures" % failures)
	quit(1 if failures else 0)
