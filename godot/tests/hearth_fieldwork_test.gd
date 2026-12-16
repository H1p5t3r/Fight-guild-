extends SceneTree

const Checkpoint := preload("res://scripts/hearth_checkpoint.gd")

const Study := preload("res://scripts/alloy_controller.gd")
const Bout := preload("res://scripts/hearth_mirror_bout.gd")
const Setup := preload("res://scripts/hearth_bout_setup.gd")
var failures := 0
var motion: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_pair.json")).motion

func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func _initialize() -> void:
	run.call_deferred()

func perches() -> void:
	for area in 9:
		var left := Study.new(motion,area,0)
		var right := Study.new(motion,area,1)
		var old := [-1,-1]
		var changed := [false,false]
		for tick in 155:
			var x := 68.0+clampf((tick-15)*8.4,0,720)
			left.hearth_x=x
			left.foe_x=x+130
			right.hearth_x=left.foe_x
			right.foe_x=x
			right.hearth_face=-1
			var a := left.next_frame()
			var b := right.next_frame()
			check(a.seat%2==0 and b.seat%2==1,"Mirror seats remain disjoint including mid-hop")
			if tick==0: old=[a.seat,b.seat]
			if a.seat!=old[0]: changed[0]=true
			if b.seat!=old[1]: changed[1]=true
			for s in [a,b]:
				for fx: Dictionary in s.smoke:
					if fx.plane!="seat": continue
					check(fx.seat>=0 and fx.seat<6,"Every seated smoke cloud keeps a physical anchor")
		check(changed[0] and changed[1],"Both owners follow a travelling fight on "+ArenaStage.area_name(area))
	for at in [0,3,6,10,14]:
		var sim := Study.new(motion,6)
		sim.hearth_x=90
		sim.foe_x=220
		sim.next_frame()
		sim.hearth_x=730
		sim.foe_x=865
		for tick in 45:
			if sim.hop_to>=0: break
			sim.next_frame()
		check(sim.hop_to>=0,"Idle departure when a better support remains in range")
		for tick in at: sim.next_frame()
		check(sim.use_this("daggers",sim.foe_x),"A seat change cannot delay Use This")
		for tick in Study.FLIGHT: sim.next_frame()
		var catch_frame := sim.next_frame()
		check(catch_frame.attack=="daggers" and catch_frame.frame.index==0 and catch_frame.frame.tick==0,"Catch on the same tick during a perch transfer")
	check(Study.REAR_SCALE>=.86 and absf(Study.REAR_Y)<25,"Return stays close to the fight")

func matched_implements() -> void:
	# Pickup, carrying, handoff, fully reseated. These timings precede the art pass.
	var clocks := {"daggers":[87,111,136,192,170,226],"scythe":[79,103,123,179,149,205],
		"hatchet":[86,110,128,184,152,208],"broadsword":[80,104,124,180,151,207]}
	for id: String in clocks:
		for result in ["hit","block"]:
			var sim := Study.new(motion)
			sim.use_this(id,566,result)
			var marks: Array[int] = []
			for t in 330:
				var s := sim.next_frame()
				if sim.clock-1==sim.phase_start and sim.phase in ["pickup","return","offer","perch"]: marks.append(t)
				if not s.attack.is_empty() and s.frame.index<7:
					var k := Study.strike_key(id,motion.actions[id],s.frame)
					var length := Study.xy(k.held_grip).distance_to(Study.xy(k.held_tip))
					var rigid := sim.grip_to_tip(id,0,1).length()
					if id=="broadsword" and k==motion.actions[id]["pass"]:
						check(length<rigid*.50,"Edge-on broadsword turn")
					else: check(absf(length-rigid)<.02,"The illustrated implement stays rigid on "+id)
				if sim.phase=="perch": break
			var c: Array = clocks[id]
			check(marks==[int(c[0]),int(c[1]),int(c[2 if result=="hit" else 4]),int(c[3 if result=="hit" else 5])],
				"Unchanged retrieval clock for %s after %s" % [id,result])
		for face in [-1,1]:
			var sim := Study.new(motion)
			sim.hearth_face=face
			sim.use_this(id,sim.hearth_x+200*face,"block")
			for tick in Study.FLIGHT+sim.beat(id,"follow")+2: sim.next_frame()
			var s := sim.next_frame()
			var expected: Vector2 = sim.last_held.tip
			check(sim.confirm_opponent_hit(s) and s.props.size()==1,"Interrupt the follow-through")
			check(Vector2(s.props[0].point).distance_to(expected)<.01,"Discard starts on the last visible tip on either side")

func event(bout: Control, code: Key, pressed := true) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.pressed = pressed
	bout._input(input)

func mirror_match() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.menu_action("matches")
	game.menus.versus_poster.choices[2].pressed.emit()
	var popup: Window
	for child in game.get_children():
		if child is Window and child.get_child_count()>0 and child.get_child(0) is Setup: popup=child
	check(popup!=null,"DLC setup opens from Matches")
	if popup==null:
		game.free()
		return
	var setup: Setup = popup.get_child(0)
	setup.venue.select(4)
	setup.opponent.select(1)
	setup.play.pressed.emit()
	var bout: Bout = popup.get_child(0)
	bout.effects_gain=0
	bout.set_physics_process(false)
	check(bout.area==4 and bout.teams[0].assist!=bout.teams[1].assist,"Selected stage and independent mirror actors")
	bout.start_fighting()
	var p:=bout.teams[0]
	var q:=bout.teams[1]
	event(bout,KEY_3)
	event(bout,KEY_R)
	check(p.assist.rack.stock("hatchet")==0 and q.assist.rack.stock("hatchet")==1,"P1 owns only its hatchet")
	check(p.assist.rack.stock("daggers")==2 and q.assist.rack.stock("daggers")==1,"P2 owns only its dagger")
	# Correct a delayed P2 input after both weapons have left their racks.
	for t in 17: bout._physics_process(0)
	var before := Checkpoint.save(bout)
	event(bout,KEY_D)
	for t in 12: bout._physics_process(0)
	var correct := Checkpoint.save(bout)
	Checkpoint.restore(bout,before)
	for t in 12: bout._physics_process(0)
	check(Checkpoint.save(bout)!=correct,"Neutral prediction differs from P2 moving")
	Checkpoint.restore(bout,before)
	event(bout,KEY_D)
	for t in 12: bout._physics_process(0)
	check(Checkpoint.save(bout)==correct,"Late P2 movement corrects both in-flight weapons and both fighters")
	Checkpoint.restore(bout,before)
	var spent := [false,false]
	for t in 480:
		bout._physics_process(0)
		for i in 2:
			var player:=bout.teams[i]
			if player.view.props.size()>0: spent[i]=true
	check(p.health<1000 and q.health<1000,"The two independent calls can hit opposite Hearths")
	check(spent.all(func(b): return b) and p.assist.phase=="perch" and q.assist.phase=="perch","Both physical drops are collected again")
	check(p.view.seat!=q.view.seat and p.assist.rack.stock("hatchet")==1 and q.assist.rack.stock("daggers")==2,"Both return to their own seats and racks")
	# A real final hit through the player input, then normal round and rematch transitions.
	for scrum in 2:
		q.health=1
		event(bout,KEY_1)
		for t in 600:
			bout._physics_process(0)
			if bout.phase=="result": break
		check(bout.phase=="result" and bout.score.wins[0]==scrum+1,"Player-owned mirror winner and record")
		if scrum==0:
			for t in 170: bout._physics_process(0)
	check(bout.score.match_wins==[1,0],"Completed local mirror enters match record")
	event(bout,KEY_ENTER)
	for t in 60: bout._physics_process(0)
	check(bout.score.wins==[0,0] and bout.area==4 and bout.teams[0].view.seat!=bout.teams[1].view.seat,"Rematch reinitializes both partners on selected stage")
	if DisplayServer.get_name()!="headless": await rendered_palettes(bout)
	game.free()

# Render identical poses against clear alpha. A blocked and a clean contact share
# the drawing on this tick, but only the clean hit grants Back to the Shadows.
func rendered_palettes(bout: Bout) -> void:
	var art := bout.art
	var samples: Array[Dictionary] = []
	for result in ["block","hit"]:
		var sim := Study.new(motion)
		sim.use_this("hatchet",sim.foe_x,result)
		var sample := {}
		for tick in Study.FLIGHT+sim.beat("hatchet","contact")+2:
			sample = sim.next_frame()
		samples.append(sample)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640,500)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for owner in 2:
		var board := Control.new()
		viewport.add_child(board)
		board.material = bout.layers[owner].material
		board.position.y = owner*250
		board.draw.connect(func():
			art.canvas = board
			for mode in 2:
				var foot := Vector2(124+320*mode,219)
				art.show_alloy(samples[mode],foot,1.08)
				art.weapon({"id":"hatchet","point":Vector2.ZERO,"facing":1,"angle":0.0,"planted":false},foot+Vector2(152,-24),1.0)
		)
	await process_frame
	await RenderingServer.frame_post_draw
	var painted := viewport.get_texture().get_image()
	var alternate_pixels := 0
	for owner in 2:
		var vivid := 0.0
		var dull := 0.0
		var prop_pixels := 0
		var mismatches := 0
		for yy in 250:
			var y := owner*250 + yy
			for x in 320:
				var exposed := painted.get_pixel(x,y)
				var safe := painted.get_pixel(x+320,y)
				if absf(exposed.a-safe.a) > .01: mismatches += 1
				if exposed.a < .96: continue
				if x > 228:
					prop_pixels += 1
					if exposed != safe: mismatches += 1
				else:
					vivid += exposed.v - minf(exposed.r,minf(exposed.g,exposed.b))
					dull += safe.v - minf(safe.r,minf(safe.g,safe.b))
					if owner == 1 and exposed.g-exposed.r > .08 and painted.get_pixel(x,yy).r-exposed.r > .12:
						alternate_pixels += 1
		check(mismatches==0 and prop_pixels>150,"Safe-state palette preserves body alpha and the unheld prop")
		check(vivid>50 and dull < vivid*.35,"Protected Alloy loses chroma in the owner's actual match material")
	check(alternate_pixels>80,"P2's exposed cloth uses the alternate palette")
	art.canvas = bout
	viewport.free()

func run() -> void:
	await roster_bouts()
	fillet_spacing()
	replay_assist()
	perches()
	matched_implements()
	await mirror_match()
	print("Alloy fieldwork: %d failures" % failures)
	quit(1 if failures else 0)

func replay_assist() -> void:
	for result in ["hit","block"]:
		var sim := Study.new(motion,6,0)
		var restored := Study.new(motion,6,0)
		sim.use_this("daggers",sim.foe_x,result)
		var punished := false
		var delivered := false
		var chained := false
		for tick in 950:
			if not chained and sim.confirmed and sim.calls == 1:
				chained = sim.use_this("broadsword",sim.foe_x,result)
			var saved := sim.snapshot()
			restored.restore_checkpoint(saved)
			var actual := sim.next_frame()
			var replay := restored.next_frame()
			if result == "block" and not punished and chained and sim.confirmed and actual.vulnerable:
				punished = sim.confirm_opponent_hit(actual)
				restored.confirm_opponent_hit(replay)
			if actual != replay or sim.snapshot() != restored.snapshot():
				check(false,"Restored assist diverged on %s frame %d" % [result,tick])
				break
			if chained and sim.phase == "perch":
				delivered = sim.rack.stock("daggers")==2 and sim.rack.stock("broadsword")==1
				break
		check(chained and delivered and punished == (result=="block"),"Replay covers both deliveries, hit retreat and block punish")

func fillet_spacing() -> void:
	var probe := preload("res://tests/hearth_smoke_probe.gd").new()
	check(probe.load_error.is_empty(),"Load the shipped roster batch for Fillet")
	for side: int in [-1,1]:
		for gap: int in [80, 205, 340]:
			var hx := 500.0 - side*gap*.5
			var fx := hx + side*gap
			probe.model.reset([5,0])
			probe.model.core.preview_place(0,roundi(fx*100),0,0)
			# Park the native sparring dummy out of the jab. Hearth supplies the real hurtboxes.
			probe.model.core.preview_place(1,5000 if side>0 else 95000,0,0)
			probe.model.step(0,0)
			var moves := Bout.Ground.new()
			var raw := probe.model.core.boxes(0,0)
			var slash_connected := false
			moves.start("f.S")
			var x := hx
			for tick in 30:
				x += moves.advance_fighter(0,false,0,side)
				if moves.strike_number()==0: continue
				for i in range(0,raw.size(),4):
					var hurt := Rect2(raw[i]*.01,-raw[i+3]*.01,(raw[i+2]-raw[i])*.01,(raw[i+3]-raw[i+1])*.01)
					if moves.world_strike(x,side).intersects(hurt): slash_connected = true
			moves.interrupt()
			check(probe.cast(0),"Fillet jab starts")
			var jab_connected := false
			for tick in 18:
				probe.model.step(0,0)
				for box in probe.attack_boxes():
					if moves.takes_hit(hx,box,side): jab_connected = true
			print("Fillet gap ",gap," facing ",side,": jab ",jab_connected,", far Slash ",slash_connected)
			check(slash_connected==(gap==205),"Far Slash blade gap, sweet spot and throw reset")
			check(jab_connected==(gap==80),"Fillet's jab reach against Hearth")

func roster_bouts() -> void:
	const RosterBout = preload("res://scripts/hearth_roster_bout.gd")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.fighter_music.enabled = false
	await process_frame
	game.menu_action("matches")
	for character in [2,5]:
		game.menus.versus_poster.choices[2].pressed.emit()
		var popup: Window
		for child in game.get_children():
			if child is Window and child.get_child_count() and child.get_child(0) is Setup: popup=child
		if popup==null:
			check(false,"Open the roster CPU setup from Versus")
			break
		var setup: Setup = popup.get_child(0)
		setup.opponent.select(setup.opponent.get_item_index(character))
		setup.play.pressed.emit()
		var bout := popup.get_child(0) as RosterBout
		if bout==null:
			check(false,"Load the selected mixed roster bout")
			break
		bout.set_physics_process(false)
		bout.effects_gain = 0
		for face in [-1,1]:
			bout.score.reset_match()
			bout.reset_round(false,face)
			check(bout.rival_character==character and bout.rival.character==character,"Selected rival uses its native kit")
			# Restore the CPU core, its hit bookkeeping and Hearth's assist together.
			var start := Checkpoint.save(bout)
			bout.call_weapon("daggers")
			for t in 180: bout._physics_process(0)
			var expected := Checkpoint.save(bout)
			Checkpoint.restore(bout,start)
			bout.call_weapon("daggers")
			for t in 180: bout._physics_process(0)
			check(Checkpoint.save(bout)==expected,"Mixed replay including native attack, punish or projectile")
			Checkpoint.restore(bout,start)
			if character==5:
				bout.interrupted = true
				bout.next_decision = 0
				var walk_keys := {}
				for step in 10:
					bout.advance_rival(face)
					var stance := bout.rival_stance()
					if stance[0]=="walk": walk_keys[stance[1]] = true
				check(walk_keys.size()>1,"Interrupted Fillet advances through registered footfalls")
				Checkpoint.restore(bout,start)
				bout.call_weapon("daggers")
				for tick in 110:
					bout._physics_process(0)
					if bout.sample.down_age>=0: break
				check(bout.blocked and bout.sample.down_age>=0,"Fillet turns and jabs Alloy after blocking Daggers")
				check(bout.inventory.offline and bout.inventory.counts[0]==1,"Rack shows downtime and the remaining dagger")
				check(bout.hint.text.is_empty(),"Fight lane stays clear of the controls legend")
				var pause_key := InputEventKey.new()
				pause_key.keycode = KEY_F1
				pause_key.pressed = true
				var frozen_at: int = bout.calls.clock
				bout._input(pause_key)
				bout._physics_process(0)
				check(bout.controls.visible and bout.calls.clock==frozen_at,"Controls pause a local bout")
				bout._input(pause_key)
				check(not bout.controls.visible,"F1 resumes the bout")
			for tick in 2750:
				bout._physics_process(0)
				if bout.phase!="fight": break
			check(bout.hp==0 and bout.score.last_winner==1,"CPU earns a takeout with native attack boxes")
			bout.score.reset_match()
			bout.reset_round(false,face)
			bout.def_place(0,500-100*face,500+100*face,face)
			bout.rival_hp=1
			bout.actions=2
			bout.next_decision=90
			event(bout,KEY_L)
			for tick in 65:
				bout._physics_process(0)
				if bout.phase!="fight": break
			check(bout.rival_hp==0 and bout.score.last_winner==0,"Hearth far Slash vs %d face %d, HP %d gap %f" % [character,face,bout.rival_hp,absf(bout.calls.foe_x-bout.calls.hearth_x)])
		bout.finished.emit()
		await process_frame
	game.queue_free()
	await process_frame
