extends SceneTree

const BREAKDOWN_HOLDS := {
	"4/6": [[19,21], [22,24], [28,32]],
	"5/3": [[10,12], [19,22], [23,26]],
}

const ROSTER_ATTACKS := [17, 13, 24, 19, 18, 11]

var failures := 0
func check(condition: bool, detail: String) -> void:
	if not condition:
		failures+=1
		push_error(detail)

func _initialize() -> void:
	call_deferred("run")

func check_standing_feet(character: int, keys: Array) -> void:
	var first_id := int(keys[0][1])
	var registered: Array = PoseTransitions.catalog(character).frames[first_id]
	var atlas := PoseTransitions.drawing(character, first_id)
	var sheet := atlas.atlas.get_image()
	if sheet.is_compressed(): sheet.decompress()
	var first := sheet.get_region(Rect2i(atlas.region))
	var bottom := first.get_used_rect().end.y
	# Anvil holds the entire bent knee while drawing his near hand into the stretch.
	var depth := roundi(first.get_used_rect().size.y * 0.36) if character == 0 else 12
	for key in keys:
		var id := int(key[1])
		var frame: Array = PoseTransitions.catalog(character).frames[id]
		check(frame.slice(3) == registered.slice(3),"Standing guard changed its canvas or foot pivot")
		var area := Rect2i(PoseTransitions.drawing(character,id).region)
		for y in range(bottom-depth,bottom):
			for x in first.get_width():
				var reference := first.get_pixel(x,y)
				var actual := sheet.get_pixel(area.position.x+x,area.position.y+y)
				if reference.a != actual.a or (reference.a > 0.5 and reference != actual):
					check(false,"Moving planted leg on fighter %d drawing %d"%[character,id])
					return

func check_smoke_palm_turn() -> void:
	var data := PoseTransitions.catalog(2)
	var first: int = data.idle_break.keys[0][1]
	var first_texture := PoseTransitions.drawing(2,first)
	var sheet := first_texture.atlas.get_image()
	if sheet.is_compressed(): sheet.decompress()
	var size := Vector2i(first_texture.region.size)
	# This window covers the lowered glove, sleeve and the waist where a third
	# hand appeared on the original passing drawings. The far palm is outside it.
	var held := Rect2i(0,roundi(size.y*.23),roundi(size.x*.67),roundi(size.y*.30))
	sheet.premultiply_alpha()
	var reference := sheet.get_region(Rect2i(Vector2i(first_texture.region.position)+held.position,held.size)).get_data()
	var poses := {}
	for key in data.idle_break.keys:
		var atlas := PoseTransitions.drawing(2,int(key[1]))
		var origin := Vector2i(atlas.region.position)
		check(sheet.get_region(Rect2i(origin+held.position,held.size)).get_data()==reference,"Smoke's held arm or waist changed during the palm turn")
		poses[hash(sheet.get_region(Rect2i(atlas.region)).get_data())]=true
	check(poses.size()==data.idle_break.keys.size(),"Smoke lost a palm-turn drawing")

func check_breaks(model: CombatModel, arena: Control) -> void:
	var missed := false
	for character in 6:
		model.reset([character, character])
		var data := PoseTransitions.catalog(character)
		var period := int(data.idle.stand.period)
		var starts := [-1, -1]
		var tick := 0
		var boundary_snapshot: PackedByteArray
		while tick < 40 * period and (starts[0] < 0 or starts[1] < 0):
			if tick % period == 0: boundary_snapshot = model.core.snapshot()
			model.step(0, 0, true)
			for player in 2:
				var gait := model.locomotion.at(model.frame(),player)
				if gait.get("break_tick", -1) == 0 and starts[player] < 0:
					starts[player] = tick
					check(tick >= 3*period and (tick-3*period) % (2*period) == 0, "Gesture started away from an eligible loop boundary")
					missed = missed or tick > 3*period
			tick += 1
		check(starts.min() >= 0, "Standing never reached the idle break")
		if starts.min() < 0: continue
		var player := 0 if starts[0] >= starts[1] else 1
		check(model.core.restore(boundary_snapshot), "Idle boundary snapshot rejected")
		model.step(0, 0, true)
		check(model.locomotion.at(model.frame(),player).get("break_tick",-1)==0,"Replaying the chance roll changed the outcome")
		var snapshot := model.core.snapshot()
		for action in [0, 1, 4, 16]:
			check(model.core.restore(snapshot), "Idle break replay rejected")
			for t in int(data.idle_break.period)+1:
				var input := int(action) if t==8 else 0
				model.step(input if player==0 else 0, input if player==1 else 0, true)
				var gait := model.locomotion.at(model.frame(),player)
				var age := int(gait.get("break_tick", -1))
				if action and t>=8:
					check(age < 0,"Interrupted break resumed mid-gesture")
					continue
				var expected := t+1 if t+1<int(data.idle_break.period) else -1
				check(age == expected,"Idle gesture exposure drifted during replay")
				if age >= 0:
					arena.refresh(model,model.state(),false,false)
					var id := int(PoseTransitions.idle_key(data.idle_break,age)[1])
					check(int(arena.sprites[player].get_meta("idle_cel",-1))==id,"Arena skipped break drawing")
				elif t+1==int(data.idle_break.period):
					check(gait.get("quiet_tick",-1)==0,"Idle break did not settle into a fresh wind cycle")
		if character==0 or character==5:
			check_standing_feet(character, data.idle_break.keys)
	check(missed, "Every chance roll played the gesture")

func run() -> void:
	var model := CombatModel.new()
	var batch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	model.load_file("res://data/workshop/"+str(batch.file))
	var arena := preload("res://scripts/arena.gd").new()
	root.add_child(arena)
	arena.size=Vector2(1000,600)
	check_smoke_palm_turn()
	check_breaks(model,arena)
	var idle_count:=0
	var action_count:=0
	var passing_ticks:=0
	var exposure_count:=0
	for c in CombatModel.CHARACTERS.size():
		var catalog:=PoseTransitions.catalog(c)
		var roster_attacks:=0
		for mode in catalog.idle:
			model.reset([c,(c+1)%6])
			if mode=="roll":
				model.core.preview_begin(0,35)
				for i in 55:model.step(0,0)
			var input:=4 if mode=="crouch" else 0
			model.step(input,0)
			var distinct:={}
			var loop: Dictionary=catalog.idle[mode]
			var first:=0
			for tick in int(loop.period)+1:
				var state:=model.state()
				var snapshot:PackedByteArray=model.core.snapshot()
				arena.refresh(model,state,false,false)
				var sprite:=arena.sprites[0]
				var id:=int(sprite.get_meta("idle_cel",-1))
				var clock := int(model.locomotion.at(model.frame(),0).get("quiet_tick",0)) if mode=="stand" else int(state.players[0].idleTime)
				var expected:=int(PoseTransitions.idle_key(loop,clock)[1])
				check(id==expected,"Idle clock changed for %d/%s" % [c,mode])
				if c==2 and mode=="stand":
					var frame: Array = catalog.frames[id]
					var lift := (-sprite.offset.y-float(frame[6]))/float(catalog.scale)
					if tick==0 or tick==int(loop.period): check(lift<.02,"Smoke missed her neutral height at the seam")
					if tick==int(loop.period)/2: check(lift>5.4 and lift<5.6,"Smoke lost her standing hover")
				if tick==0:first=id
				if tick==int(loop.period):check(first==id,"Idle loop seam")
				distinct[id]=true
				arena.refresh(model,state,false,true)
				check(id==int(sprite.get_meta("idle_cel")) and snapshot==model.core.snapshot(),"Pause advanced idle")
				model.step(input,0)
			var planned:={}
			for key in loop.keys: planned[int(key[1])]=true
			check(distinct.size()==planned.size() and distinct.size()>=5,"Missing drawn guard poses for %d/%s"%[c,mode])
			check(not catalog.has("flow") and not catalog.has("bridges"),"Guard has a displacement map")
			for id in distinct: check(planned.has(id),"Unexpected drawing")
			if mode in ["stand","crouch"]:check_standing_feet(c,loop.keys)
			idle_count+=distinct.size()
		for key in catalog.clips:
			var s:=int(key)
			var move:=model.move(c,s)
			var clip:Dictionary=catalog.clips[key]
			model.reset([c,(c+1)%6])
			model.core.preview_place(0,16000,50000 if move.air==1 else 0,10000)
			model.core.preview_place(1,95000,0,0)
			model.step(0,0)
			model.core.preview_begin(0,s)
			var seen:=0
			var holds: Array = BREAKDOWN_HOLDS.get("%d/%d" % [c,s], [])
			var planned_exposures: Array = clip.get("breakdowns", [])
			if not planned_exposures.is_empty(): roster_attacks+=1
			var displayed := {}
			for tick in int(move.startup)+int(move.active)+int(move.recovery)+85:
				var state:=model.state()
				var actor:Dictionary=state.players[0]
				if int(actor.move)!=s:break
				arena.refresh(model,state,false,false)
				var sprite:=arena.sprites[0]
				var frame:=int(sprite.get_meta("bridge_cel",-1))
				if not holds.is_empty() or not planned_exposures.is_empty():
					displayed[int(actor.age)] = frame
				if actor.age>=move.startup and actor.age<move.startup+move.active:
					check(frame<0,"Passing drawing on active window %d/%d"%[c,s])
				if frame>=0:
					seen+=1
					var snapshot:PackedByteArray=model.core.snapshot()
					arena.refresh(model,state,false,true)
					check(snapshot==model.core.snapshot() and int(sprite.get_meta("bridge_cel"))==frame,"Unstable passing drawing")
				model.step(4 if clip.default=="crouch" else 0,0)
			check(seen>0,"No playable transition for %d/%d"%[c,s])
			for span: Array in planned_exposures:
				for age in range(int(span[0]),int(span[1])+1):
					check(displayed.get(age) == int(span[2]), "Roster redraw missing %d/%d F%d" % [c,s,age])
				exposure_count+=1
			var distinct_breakdowns := {}
			for span: Array in holds:
				var id := int(displayed.get(span[0], -1))
				check(id >= 0 and not distinct_breakdowns.has(id), "Missing distinct passing pose %d/%d F%d" % [c,s,span[0]])
				distinct_breakdowns[id] = true
				for age in range(span[0], span[1]+1):
					check(displayed.get(age) == id, "Passing pose released early %d/%d F%d" % [c,s,age])
			action_count+=1
			passing_ticks+=seen
		check(roster_attacks == ROSTER_ATTACKS[c], "Incomplete rollout for %s" % CombatModel.CHARACTERS[c])
	check(exposure_count==152, "Missing roster redraw windows")
	print("%d idle cels, %d attacks, %d passing ticks, %d roster redraw windows, %d failures"%[idle_count,action_count,passing_ticks,exposure_count,failures])
	quit(1 if failures else 0)
