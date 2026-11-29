extends SceneTree

var failures := 0
var captures := 0
var clean := 0
var frozen := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func inked(sprite: Sprite2D) -> bool:
	var layer := sprite.get_node_or_null("SwingInk") as AttackMotion
	return layer != null and layer.visible and not layer.vertices.is_empty()

func registration(sprite: Sprite2D) -> Array:
	return [sprite.texture,sprite.offset,sprite.scale.sign(),sprite.get_meta("bridge_cel",-1)]

func run() -> void:
	var model := PairedThrowFixtures.create()
	var arena := preload("res://scripts/arena.gd").new()
	root.add_child(arena)
	arena.size = Vector2(1000,600)
	for c in 6:
		var roster: Dictionary = FighterArt.catalog().fighters[c]
		var cases := [23,24]
		for s in roster.super_presentations: cases.append(int(s))
		if c==0: cases.append_array([14,15])
		if c==3: cases.append_array([13,40])
		if c==5: cases.append_array([13,45,46])
		for s in cases:
			for owner in 2:
				for facing in [-1,1]:
					exercise(arena,model,c,s,owner,facing)
	print("%d close-range sequences, %d clean endpoint checks, %d frozen clock checks, %d failures"%[captures,clean,frozen,failures])
	quit(1 if failures else 0)

func exercise(arena: Control, model: CombatModel, c: int, slot: int, owner: int, facing: int) -> void:
	var other := 1-owner
	var label := "%d/%d P%d facing %d"%[c,slot,owner+1,facing]
	var victim := (c+1)%6
	model.reset([c,victim] if owner==0 else [victim,c])
	model.core.preview_place(owner,50000-facing*1500,0,10000)
	model.core.preview_place(other,50000+facing*1500,0,0)
	model.step(0,0)
	if c==0 and slot==16: model.core.preview_place(other,50000+facing*1500,34000,0)
	if c==5 and slot in [45,46]: model.core.preview_status(other,1,59)
	if c==5 and slot==13: model.core.preview_status(other,0,120)
	check(model.core.preview_begin(owner,slot)==1,"Activation "+label)
	var seen := {}
	var previous_pose := []
	var was_ink := false
	var previous_clock := []
	var previous_stage := ""
	var sprite: Sprite2D = arena.sprites[owner]
	for simulation_tick in 380:
		var state := model.state()
		var f: Dictionary = state.players[owner]
		if simulation_tick>3 and f.move!=slot and f.pairRecovery<=0 and state.pairKind==0 and f.grabTime==0: break
		var snapshot: PackedByteArray = model.core.snapshot()
		arena.refresh(model,state,false,false)
		check(model.core.snapshot()==snapshot,"Render mutated combat state "+label)
		var cue: Dictionary = sprite.get_meta("super_animation",{})
		var stage := str(cue.get("stage","grab" if int(state.pairKind)>0 or int(f.grabTime)>0 else "free"))
		if stage in ["grab","paired","connected","cast"]:
			var grab := CombatGrabs.capture(model,state)
			var tick := int(cue.get("tick",grab.get("tick",state.pairClock)))
			var clock := [stage,tick]
			var has_ink := inked(sprite)
			var pose := registration(sprite)
			if has_ink: seen["%s/%d"%[stage,tick]]=true
			if clock==previous_clock:
				frozen+=1
				check(has_ink==was_ink and pose==previous_pose,"Frozen drawing changed "+label)
			if was_ink and not has_ink and previous_stage==stage:
				clean+=1
				check(previous_pose==pose,"Endpoint changed on clean %s %s at %d"%[label,stage,tick])
			if stage in ["grab","paired"]:
				check(not inked(arena.sprites[other]),"Receiver acquired owner ink "+label)
			was_ink=has_ink
			previous_pose=pose
			previous_clock=clock
		previous_stage=stage
		model.step(0,0,true)
	captures+=1
	var spec := SuperAnimation.profile(c,slot)
	var expected: Array = []
	var target_stage := "grab"
	if not spec.is_empty():
		if spec.mode=="strike":
			target_stage="paired"
			for mark in spec.sounds:
				if str(mark)!="finish": expected.append(int(mark))
			check(seen.has("connected/0"),"Missing super release "+label)
		elif spec.mode=="carry":
			target_stage="paired"
			expected=[0,12,100]
		else:
			target_stage="cast"
			expected=[0]
	elif c==0 and slot in [14,15]: expected=[26,82] if slot==14 else [32,76]
	elif c==3: expected=[48] if slot==40 else [36]
	elif c==5 and slot in [45,46]: expected=[37,41,45,49]
	elif c==5 and slot==13: expected=[0,5]
	else: expected=[0,32]
	for mark in expected:
		check(seen.has("%s/%d"%[target_stage,mark]),"Missing %s strike %d %s"%[target_stage,mark,label])
	if c==3 and slot==40:
		check(not seen.has("grab/25"),"Kneeling hold emitted strike ink "+label)
