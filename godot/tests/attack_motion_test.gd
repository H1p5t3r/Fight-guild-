extends SceneTree

var failures := 0
func check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var model := CombatModel.new()
	var current: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	check(model.load_file("res://data/workshop/"+str(current.file)).is_empty(), "Cannot load current workshop")
	var arena := preload("res://scripts/arena.gd").new()
	root.add_child(arena)
	arena.size = Vector2(1000,600)
	var moves := 0
	var exposures := 0
	var holds := 0
	for c in CombatModel.CHARACTERS.size():
		for slot in CombatModel.MOVE_IDS.size():
			var move := model.move(c,slot)
			if not move.enabled: continue
			moves += 1
			var recipe := AttackMotion.recipe_for(c,slot)
			for facing in [-1,1]:
				model.reset([c,(c+1)%CombatModel.CHARACTERS.size()])
				model.core.preview_place(0,50000-facing*32000,22000 if move.air==1 else 0,10000)
				model.core.preview_place(1,50000+facing*32000,0,10000)
				model.step(0,0)
				check(model.core.preview_begin(0,slot)==1,"Preview activation %d/%d" % [c,slot])
				var seen := false
				var observed_smear := false
				var last_texture: Texture2D
				var last_offset := Vector2.ZERO
				var last_ink := false
				# Long super freezes consume simulation ticks while the action clock is held.
				var budget := int(move.startup)+int(move.active)+int(move.recovery)+26
				if not SuperAnimation.profile(c,slot).is_empty(): budget+=240
				for tick in budget:
					var state := model.state()
					var before: PackedByteArray = model.core.snapshot()
					var boxes = model.core.boxes(0,2)
					arena.refresh(model,state,false,false)
					check(before==model.core.snapshot() and boxes==model.core.boxes(0,2),"Render changed state or attack boxes")
					if int(state.players[0].move)==slot:
						seen = true
						exposures += 1
						var sprite := arena.sprites[0]
						check(sprite.texture!=null,"Missing fighter drawing")
						var layer := sprite.get_node_or_null("SwingInk") as AttackMotion
						if layer and layer.visible and not layer.vertices.is_empty(): observed_smear=true
						if layer and layer.visible and sprite.get_meta("super_animation",{}).is_empty() and int(state.players[0].variant)==0:
							var has_ink := not layer.vertices.is_empty()
							if last_ink and not has_ink:
								holds += 1
								check(sprite.texture==last_texture and sprite.offset==last_offset,"Clean endpoint changed %d/%d at age %d" % [c,slot,state.players[0].age])
							last_ink = has_ink
							last_texture = sprite.texture
							last_offset = sprite.offset
						if c==4 and sprite.get_meta("phase")=="full_body_attacks":
							check(is_equal_approx(sprite.scale.y,arena.size.x/1000.0*arena.camera_zoom/3.0),"Shark changed registration scale")
							check(signf(sprite.scale.x)==float(state.players[0].facing),"Shark handedness failed to mirror")
						if recipe.is_empty():
							check(sprite.get_meta("phase") == "kit_specials", "Missing animation recipe %d/%d" % [c,slot])
							check(not layer or not layer.visible, "Baked special drew a second swing")
					elif seen:
						break
					model.step(0,0)
				check(seen,"Move never entered presentation")
				if not recipe.is_empty() and not recipe.get("baked",false):
					check(observed_smear==(recipe.kind!="movement"),"Strike coverage %d/%d"%[c,slot])
	print("%d moves, both facings, %d live exposures, %d clean endpoint checks, %d failures" % [moves,exposures,holds,failures])
	quit(1 if failures else 0)
