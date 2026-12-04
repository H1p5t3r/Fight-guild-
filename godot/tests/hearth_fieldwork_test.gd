extends SceneTree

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

func event(bout: Bout, code: Key, pressed := true) -> void:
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
	var spent := [false,false]
	for t in 480:
		bout._physics_process(0)
		for i in 2:
			var player:=bout.teams[i]
			if player.view.props.size()>0: spent[i]=true
	check(p.health<100 and q.health<100,"The two independent calls can hit opposite Hearths")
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
	game.free()

func run() -> void:
	perches()
	matched_implements()
	await mirror_match()
	print("Alloy fieldwork: %d failures" % failures)
	quit(1 if failures else 0)
