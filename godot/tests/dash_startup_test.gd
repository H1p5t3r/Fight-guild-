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
	var profile := model.movement(character)
	var pause := int(profile.airBackdashPauseFrames if backward else profile.airDashPauseFrames)
	var duration := pause + int(profile.airBackdashFrames if backward else profile.airDashFrames)
	var first_cancel := pause + 1
	var speed := int(profile.airBackdashSpeed if backward else profile.airDashSpeed)
	place(character, sign_)
	model.step(8, 0)
	for tick in 10: model.step(0, 0)
	var anchor_x := model.core.read_value(0, 0)
	var anchor_y := model.core.read_value(0, 1)
	var before := model.core.snapshot()
	var dash_input := 512 | ((1 if sign_ > 0 else 2) if backward else 0)
	for frame in range(1, duration + 1):
		model.step(dash_input if frame == 1 else 0, 0)
		var travel := maxi(0, frame - pause)
		check(model.core.read_value(0, 0) == anchor_x + travel*direction*speed, "Wrong horizontal travel on F%d" % frame)
		check(model.core.read_value(0, 1) == anchor_y, "Dash lost altitude before completion")
		var audible := model.cues.events_at(model.frame()-1).any(func(c: Dictionary) -> bool: return c.get("motion_sound") == "air_dash")
		check(audible == (frame == 1), "Air wake must sound only at accepted startup")
		if frame == 1:
			check(gait().wake.x == anchor_x and gait().wake.direction == direction, "Incorrect launch anchor or facing")
	var recorded := gait().duplicate(true)
	var final_hash := model.state_hash()
	check(recorded.has("wake") == (duration - 1 < pause + DashEffects.WAKE_TICKS), "Wrong launch ink lifetime")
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

func normal_contact(character: int, slot: int, side: int, blocked: bool, hit: int) -> PackedByteArray:
	model.reset([character, 1])
	var c := model.core
	c.preview_place(0, 50000 - side * 3300, 26000, 0)
	c.preview_place(1, 50000 + side * 3300, 26000, 0)
	var startup := int(model.move(character, slot).startup)
	for tick in 70:
		var guard := (2 if side > 0 else 1) if blocked and c.read_value(0, 5) >= startup - 1 else 0
		c.step((16 << (slot - 17)) if tick == 0 else 0, guard, false)
		if c.read_value(0, 4) == slot and c.read_value(0, 8) and c.read_value(0, 73) == hit:
			check(c.read_value(0, 10) == (2 if blocked else 1), "Wrong contact for aerial normal")
			return c.snapshot()
	return PackedByteArray()

func verify_normal_cancel(state: PackedByteArray, slot: int, side: int, backward: bool, profile: Dictionary) -> void:
	var c := model.core
	c.restore(state)
	var freeze := c.read_value(-1, 2)
	var direction := -side if backward else side
	var direction_button := 2 if direction > 0 else 1
	var startup := int(profile.airBackdashPauseFrames if backward else profile.airDashPauseFrames)
	var pause := ceili(startup / 2.0)
	var speed := int(profile.airBackdashSpeed if backward else profile.airDashSpeed)
	var travel := int(profile.airBackdashFrames if backward else profile.airDashFrames)
	check((c.read_value(0, 53) & 16) != 0, "Training timeline missed air-dash cancel")
	var inputs: Array[int] = []
	for tick in range(freeze + pause + 1):
		var button := 0
		if slot % 2 == 0:
			if tick in [0, 2]: button = direction_button
		elif tick == 0:
			button = 512 | (direction_button if backward else 0)
		inputs.append(button)
		c.step(button, 0, false)
		if tick < freeze:
			check(c.read_value(0, 4) == slot and c.read_value(0, 70) == 0, "Dash advanced during hitstop")
			continue
		var elapsed := tick - freeze + 1
		var moving := int(elapsed > pause)
		check(c.read_value(0, 4) < 0 and c.read_value(0, 70) == 1, "Air normal failed to cancel on release")
		check(c.read_value(0, 90) == maxi(0, pause - elapsed) and c.read_value(0, 69) == moving, "Incorrect half startup")
		check(c.read_value(0, 41) == travel - moving and c.read_value(0, 39) == direction * speed * moving, "Cancel changed dash travel")
	var expected := c.checksum()
	c.restore(state)
	for button in inputs: c.step(button, 0, false)
	check(c.checksum() == expected, "Air normal cancel diverged on rollback")

func run() -> void:
	var batch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	check(model.load_file("res://data/workshop/" + str(batch.file)).is_empty(), "Cannot load match kit")
	for character in 6:
		var profile := model.movement(character)
		for side in [-1, 1]:
			for backward in [false, true]:
				verify_air(character, side, backward)
			for slot in range(17, 21):
				for blocked in [false, true]:
					var hits := 2 if character == 3 and slot == 19 else 1
					for hit in range(1, hits + 1):
						var state := normal_contact(character, slot, side, blocked, hit)
						check(not state.is_empty(), "Missing contact for character %d slot %d hit %d" % [character, slot, hit])
						if not state.is_empty():
							for backward in [false, true]:
								verify_normal_cancel(state, slot, side, backward, profile)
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
	var custom := model.data()
	custom.characters[4].movement.airDashEnabled = 0
	check(model.load_data(custom).is_empty(), "Failed to load custom disabled dash")
	place(4,1)
	model.step(8,0)
	for tick in 10: model.step(0,0)
	model.step(512,0)
	check(not gait().has("wake"), "Disabled dash produced launch ink")
	print("Dash trajectories, cancel boundaries, dust, startup ink and rollback: %d failures" % failures)
	quit(1 if failures else 0)
