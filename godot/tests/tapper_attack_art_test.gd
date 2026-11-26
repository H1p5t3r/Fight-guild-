extends SceneTree

const STARTS := {
	0: [0, 5, 10, 13], 1: [0, 9, 13, 19], 32: [0, 7, 13, 18],
	2: [0, 12, 18, 28], 3: [0, 15, 17, 30], 4: [0, 6, 10, 14],
	5: [0, 7, 13, 18], 6: [0, 10, 13, 24], 7: [0, 12, 16, 20],
	8: [0, 10, 15, 25],
}
const PHASE := "approved_attack_art"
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
	check(presentation.clips.size() == STARTS.size(), "Expected exactly ten approved Tapper clips")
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
				seen[expected] = true
				model.step(0, 0)
	check(seen.size() == 40, "One or more reviewed drawings were skipped")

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
		var index := 0 if age < 19 else 1 if age < 23 else 2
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
