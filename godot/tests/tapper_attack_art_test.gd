extends SceneTree

const STARTS := {
	0: [0, 5, 10, 13], 1: [0, 9, 13, 19], 32: [0, 7, 13, 18],
	2: [0, 12, 18, 28], 3: [0, 13, 14, 15, 16, 17, 18, 19, 30], 4: [0, 6, 10, 14],
	5: [0, 7, 13, 18], 6: [0, 10, 13, 24], 7: [0, 12, 16, 20],
	35: [0, 7, 11, 16], 36: [0, 5, 8, 11, 17],
	37: [0, 5, 8, 11], 38: [0, 10, 18, 22, 33],
	8: [0, 10, 15, 25],
}
const PHASE := "approved_attack_art"
const IDLE_STARTS := [0, 4, 7, 11, 14, 18, 21, 25]
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)

func run() -> void:
	var model := CombatModel.new()
	var arena = load("res://scripts/arena.gd").new()
	arena.size = Vector2(1280, 720)
	root.add_child(arena)
	await process_frame
	var presentation: Dictionary = FighterArt.catalog().fighters[3].attack_presentation
	check(presentation.clips.size() == STARTS.size(), "Expected fourteen approved Tapper clips")
	var seen := {}
	for slot in STARTS:
		for owner in 2:
			var facing := 1 if owner == 0 else -1
			model.reset([3, 5] if owner == 0 else [5, 3])
			model.core.preview_place(owner, 50000 - facing * 17000, 0, 0)
			model.core.preview_place(1 - owner, 50000 + facing * 17000, 0, 0)
			check(model.core.preview_begin(owner, slot) == 1, "Could not begin Tapper move %d" % slot)
			for tick in 80:
				var state := model.state()
				var actor: Dictionary = state.players[owner]
				var snapshot: PackedByteArray = model.core.snapshot()
				arena.refresh(model, state, true, false)
				check(model.core.snapshot() == snapshot, "Attack art mutated native state")
				var sprite: Sprite2D = arena.sprites[owner]
				if int(actor.move) < 0:
					if slot >= 35:
						check_stance_idle(model, arena, owner)
					else:
						check(sprite.get_meta("phase") != PHASE, "Attack pose leaked into idle")
					break
				var index := 0
				for number in STARTS[slot].size():
					if int(actor.age) >= int(STARTS[slot][number]):
						index = number
				var expected := int(presentation.clips[str(slot)].keys[index][1])
				check(sprite.get_meta("phase") == PHASE and int(sprite.get_meta("pose")) == expected,
					"Wrong visible key for slot %d at age %d" % [slot, actor.age])
				check(signf(sprite.scale.x) == facing and sprite.texture == FighterArt.texture(3, PHASE, expected),
					"Wrong facing or atlas region for slot %d" % slot)
				var pivot: Array = FighterArt.sheet(3, PHASE).frames[expected].pivot
				check(sprite.offset.is_equal_approx(-Vector2(pivot[0], pivot[1])), "Movement replaced the authored pivot")
				seen[expected] = true
				model.step(0, 0)
	check(seen.size() == 62, "One or more reviewed drawings were skipped")

	# Use the ordinary K input to leave the rolling idle, then check hit and low block.
	for guard in [0, 6]:
		model.reset([3, 5])
		model.core.preview_place(0, 36000, 0, 0)
		model.core.preview_place(1, 80000, 0, 0)
		model.core.preview_begin(0, 35)
		for tick in 30:
			model.step(0, 0)
		check(model.state().players[0].stance == 1, "Stance was lost after the rolling check")
		model.core.preview_place(1, 47150, 0, 0)
		model.step(32, 0)
		for tick in 12:
			var state := model.state()
			if int(state.hitstop) > 1:
				break
			model.step(0, guard)
		var contact := model.state()
		var actor: Dictionary = contact.players[0]
		check(actor.move == 36 and actor.age == 8 and actor.event == (1 if guard == 0 else 2),
			"Stance K lost its original first-active hit or crouching block")
		arena.refresh(model, contact, false, false)
		var punch: Texture2D = arena.sprites[0].texture
		var punch_pose := int(presentation.clips["36"].keys[2][1])
		check(punch == FighterArt.texture(3, PHASE, punch_pose), "Stance K did not show the low punch")
		model.step(0, guard)
		arena.refresh(model, model.state(), false, false)
		check(arena.sprites[0].texture == punch, "The low punch advanced during contact freeze")

	# Check real impact freeze rather than a presentation timer.
	model.reset([3, 5])
	model.core.preview_place(0, 44000, 0, 0)
	model.core.preview_place(1, 56800, 0, 0)
	model.core.preview_begin(0, 3)
	for tick in 60:
		model.step(0, 0)
		if int(model.state().hitstop) > 1:
			break
	var stopped := model.state()
	check(int(stopped.hitstop) > 1 and int(stopped.players[0].age) == 15, "5Hs missed first-active hitfreeze")
	arena.refresh(model, stopped, false, false)
	var held: Texture2D = arena.sprites[0].texture
	var saved: PackedByteArray = model.core.snapshot()
	model.step(0, 0)
	arena.refresh(model, model.state(), false, false)
	check(arena.sprites[0].texture == held, "Attack art advanced during hitstop")
	check(model.core.restore(saved), "Could not restore Tapper contact")
	arena.refresh(model, model.state(), false, false)
	check(arena.sprites[0].texture == held, "Snapshot restore selected a different drawing")

	var edited := model.data()
	edited.characters[3].moves[3].startup = 19
	edited.characters[3].moves[3].active = 10
	check(model.load_data(edited).is_empty(), "Could not edit Tapper timing")
	model.reset([3, 5])
	model.core.preview_place(0, 25000, 0, 0)
	model.core.preview_place(1, 75000, 0, 0)
	model.core.preview_begin(0, 3)
	for tick in 24:
		var state := model.state()
		var actor: Dictionary = state.players[0]
		var age := int(actor.age)
		arena.refresh(model, state, true, false)
		var index := 0
		var rescaled_starts := [0, 17, 18, 19, 21, 23]
		for key in rescaled_starts.size():
			if age >= rescaled_starts[key]: index = key
		check(int(arena.sprites[0].get_meta("pose")) == int(presentation.clips["3"].keys[index][1]),
			"Edited timing misplaced the startup or active drawing")
		model.step(0, 0)

	edited.characters[3].moves[3].artPose = 0
	check(model.load_data(edited).is_empty(), "Could not edit Tapper's art selector")
	model.reset([3, 5])
	model.core.preview_begin(0, 3)
	arena.refresh(model, model.state(), false, false)
	check(arena.sprites[0].get_meta("phase") != PHASE, "Approved art overrode a custom art selector")
	print("Tapper approved attack art: %d failures" % failures)
	quit(failures)

func check_stance_idle(model: CombatModel, arena: Control, owner: int) -> void:
	var presentation: Dictionary = FighterArt.catalog().fighters[3].stance_idle_presentation
	var seen := {}
	for tick in 28:
		var state := model.state()
		var actor: Dictionary = state.players[owner]
		var elapsed := int(actor.idleTime) % 28
		var key := 0
		for index in IDLE_STARTS.size():
			if elapsed >= IDLE_STARTS[index]:
				key = index
		var expected := int(presentation.poses[key])
		var snapshot: PackedByteArray = model.core.snapshot()
		arena.refresh(model, state, false, false)
		var sprite: Sprite2D = arena.sprites[owner]
		check(actor.posePhase == 8 and actor.move < 0 and model.core.snapshot() == snapshot,
			"The new idle changed the native stance")
		check(sprite.get_meta("phase") == PHASE and int(sprite.get_meta("pose")) == expected,
			"The rolling idle skipped a drawing at tick %d" % elapsed)
		seen[expected] = true
		model.step(0, 0)
	check(seen.size() == 8, "The rolling idle did not show all eight drawings")
