extends SceneTree

const Bout := preload("res://scripts/hearth_bout.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1

func press(bout: Bout, code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	bout._input(event)

func ticks(bout: Bout, count: int) -> void:
	for i in count: bout._physics_process(0)

func hit_reactions(bout: Bout) -> void:
	var g := bout.ground
	for low in [false,true]:
		g.start_reaction(18,low)
		check(g.reaction_low == low,"Hearth holds the struck posture through hitstun")
		var clip := "hit-low" if low else "hit-standing"
		var sheet: Dictionary = bout.art.reactions[clip]
		check(sheet.units == g.cels.neutral.units and sheet.frames.size()==3,"Hit cels share the guard drawing scale")
		check([g.reaction_frame(18),g.reaction_frame(12),g.reaction_frame(1)] == [0,1,2],"Impact, recoil and replant in order")
		var texture: Texture2D = load(bout.art.DIRECTORY+"ground-"+clip+".webp")
		var image := texture.get_image()
		for frame: Dictionary in sheet.frames:
			var r: Array = frame.region
			var foot := int(r[1]+frame.pivot[1])
			var last_ink := -1
			for y in range(r[1]+r[3]-1,foot-5,-1):
				for x in range(r[0],r[0]+r[2]):
					if image.get_pixel(x,y).a > .5:
						last_ink = y
						break
				if last_ink >= 0: break
			check(absi(last_ink-foot)<=2,"Rear boot stays registered to the floor")

func verify_pole(marks: Array, pivot: Array, size_px: Vector2, scale: float, label: String) -> void:
	var butt := Vector2(marks[0][0], marks[0][1])
	var tip := Vector2(marks[1][0], marks[1][1])
	check(absf(butt.distance_to(tip) - 222.0) < .002, label + " pole length")
	for end in [butt,tip]:
		var pixel: Vector2 = Vector2(pivot[0],pivot[1]) + end * scale
		check(Rect2(Vector2.ZERO,size_px).has_point(pixel), label + " endpoint fits atlas region")

func polearms(bout: Bout) -> void:
	for clip: String in bout.ground.cels:
		var sheet: Dictionary = bout.ground.cels[clip]
		for cel: Dictionary in sheet.frames:
			verify_pole(cel.polearm,cel.pivot,Vector2(cel.region[2],cel.region[3]),sheet.units,clip)
			if cel.has("strike"):
				var limb: Array = cel.get("glove", cel.get("boot", []))
				if not limb.is_empty():
					check(Ground.rect(cel.strike,0,1).has_point(Vector2(limb[1][0],limb[1][1])), "Strike includes the knuckles or boot")
					continue
				var end: Array = cel.polearm[0 if clip == "kick" else 1]
				var edge := Vector2(end[0],end[1])
				for face in [-1,1]:
					var box := Ground.rect(cel.strike,0,face)
					check(box.grow(.002).has_point(Vector2(edge.x*face,edge.y)), clip+" striking end")
					if clip != "kick":
						var axis := pole_axis(cel.polearm).normalized()
						var steel := edge-axis*22.5+Vector2(-axis.y,axis.x)*29.3
						check(box.grow(.002).has_point(Vector2(steel.x*face,steel.y)),clip+" forward axe edge")
	for clip: String in bout.art.acting:
		var poses: Array = bout.art.acting[clip]
		for i in poses.size():
			if clip in ["alloy-down", "alloy-roll"] or (clip == "turn" and i >= 4): continue
			var cel: Array = poses[i]
			check(cel.size() == 9, clip+" carries Hearth's pole")
			if cel.size() == 9:
				verify_pole(cel.slice(7),cel.slice(4,6),Vector2(cel[2],cel[3]),cel[6],clip)

func billhook_art(bout: Bout) -> void:
	# Check both the metal and its negative space on exposed upright, horizontal
	# and grounded drawings. Endpoint tests alone also pass with the old axe art.
	var poses := {"neutral":0,"walk":2,"retreat":3,"slash":1,"heavy":1,
		"stacked-polearm":2,"handoff":5,"turn":2,"catch":5,"loss":4}
	for name: String in poses:
		var page := name
		var origin: Vector2
		var scale: float
		var ends: Array
		if bout.ground.cels.has(name):
			page = "ground-" + name
			var sheet: Dictionary = bout.ground.cels[name]
			var cel: Dictionary = sheet.frames[poses[name]]
			origin = Vector2(cel.region[0]+cel.pivot[0],cel.region[1]+cel.pivot[1])
			scale = sheet.units
			ends = cel.polearm
		else:
			var cel: Array = bout.art.acting[name][poses[name]]
			origin = Vector2(cel[0]+cel[4],cel[1]+cel[5])
			scale = cel[6]
			ends = cel.slice(7)
		var texture: Texture2D = load(Bout.FieldArt.DIRECTORY+page+".webp")
		var pixels := texture.get_image()
		var point := Vector2(ends[1][0],ends[1][1])
		var axis := pole_axis(ends).normalized()
		var side := Vector2(-axis.y,axis.x)
		for landmark: Vector3 in [Vector3(10,0,1),Vector3(23,-16.5,1),Vector3(35,-11,0),
				Vector3(23,26,1),Vector3(44,16,0)]:
			var sample := origin+(point-landmark.x*axis+landmark.y*side)*scale
			var opacity := pixels.get_pixelv(Vector2i(sample.round())).a
			check(absf(opacity-landmark.z) < .2, name+" billhook point, rear hook, forward axe and open throats")

func framing(bout: Bout) -> void:
	var highest := 0.0
	for clip: Dictionary in bout.ground.cels.values():
		for cel: Dictionary in clip.frames:
			for end: Array in cel.polearm: highest = maxf(highest,-float(end[1]))
	for keys: Array in bout.art.acting.values():
		for cel: Array in keys:
			for end: Array in cel.slice(7): highest = maxf(highest,-float(end[1]))
	check(highest <= Bout.FRAME_HEIGHT, "All registered poles fit the fixed bout headroom")
	for bounds: Vector2 in [Vector2(1280,720),Vector2(960,540),Vector2(1440,810)]:
		var camera := ArenaStage.camera({"players":[{"x":46000},{"x":55500}]},bounds,false,Bout.FRAME_HEIGHT)
		var tip := ArenaStage.floor_line(bounds) - highest * bounds.x * float(camera.zoom)/1000.0
		check(tip >= FightHud.TOP_CLEARANCE*minf(1,bounds.x/1248), "Pole clears the HUD at close range")

func footwork(bout: Bout) -> void:
	for id: String in Ground.MOVES:
		bout.reset_round(false)
		bout.attack_age = 0
		var start := bout.calls.hearth_x
		bout.calls.foe_x = start + 400
		bout.ground.body.meter = Ground.Personal.METER_MAX
		bout.ground.start(id)
		var move: Dictionary = Ground.MOVES[id]
		ticks(bout,move.startup)
		var expected := float({Ground.ENDER:74,"5Hs":52,"f.S":12}.get(id,0))
		check(is_equal_approx(bout.calls.hearth_x-start,expected), id+" footwork at contact")
		ticks(bout,bout.ground.end_of_strikes(move)-int(move.startup)+int(move.recovery))
		var finish := -72.0 if id == "c.S" else expected
		check(is_equal_approx(bout.calls.hearth_x-start,finish), id+" keeps gained ground")
	bout.reset_round(false)
	bout.attack_age = 0
	var start := bout.calls.hearth_x
	bout.calls.foe_x = start + 85
	bout.ground.start("5Hs")
	ticks(bout,Ground.MOVES["5Hs"].startup)
	check(is_equal_approx(bout.calls.hearth_x,start+5), "Heavy step respects opponent pushbox")
	bout.reset_round(false)
	bout.calls.hearth_x = 848
	bout.calls.foe_x = 960
	bout.attack_age = 0
	bout.ground.start("5Hs")
	ticks(bout,Ground.MOVES["5Hs"].startup)
	check(is_equal_approx(bout.calls.hearth_x,850), "Heavy step respects stage edge")

func geometry(g: Ground) -> void:
	for id: String in ["5K","2K","f.S","5Hs"]: # Other windows and the super are covered in hearth_personal_test.
		var m: Dictionary = Ground.MOVES[id]
		var blade := id in ["f.S","5Hs"]
		g.interrupt()
		g.start(id)
		for t in range(1, int(m.startup) + int(m.active) + int(m.recovery)):
			g.advance_attack()
			var active: bool = t >= m.startup and t < int(m.startup)+int(m.active)
			for facing in [-1,1]:
				var near_x: float = 80 * facing
				var far_x: float = (202 if blade else 108) * facing
				check(g.hits_rival(0,near_x,"ready",0,facing) == (active and not blade), id+" inner edge")
				check(g.hits_rival(0,far_x,"ready",0,facing) == active, id+" active-only contact")
				check(not g.hits_rival(0,350*facing,"ready",0,facing), id+" beyond tip")
			if t == m.startup:
				var smear := g.frame()
				var solid: Dictionary = g.cels[g.clip].frames[m.keys[2]]
				check(smear.pivot == solid.pivot and smear.strike == solid.strike and smear.hurt == solid.hurt, id+" held endpoint")
		check(g.recovery_complete() and g.start(id), id+" next actionable tick")
	var heavy: Array = g.cels.heavy.frames
	check(heavy[2].strike[1] > heavy[1].strike[1] and heavy[2].strike != heavy[1].strike, "Heavy lower active key")

func pad_inputs(bout: Bout) -> void:
	bout.reset_round(false)
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 0.85
	bout._input(trigger)
	check(bout.ground.move == "f.S", "Left trigger selects far Slash")
	bout.ground.interrupt()
	bout._input(trigger)
	check(bout.ground.move.is_empty(), "Held trigger cannot repeat an attack")
	trigger.axis_value = 0
	bout._input(trigger)
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 0.9
	bout._input(trigger)
	check(bout.ground.move == "5Hs", "Right trigger selects heavy")
	bout.ground.interrupt()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	bout._input(pad)
	check(bout.ground.move == "5K", "A selects standing pommel in a fight")

func contact(bout: Bout, id: String, code: Key, distance: int, shield := false) -> void:
	bout.reset_round(false)
	bout.calls.foe_x = bout.calls.hearth_x + distance
	bout.attack_age = 60 if shield else 0
	if id == "2K": press(bout, KEY_DOWN)
	press(bout, code)
	var m: Dictionary = Ground.MOVES[id]
	ticks(bout, m.startup)
	var blocked := shield and id != "2K"
	check(bout.ground.confirmed and bout.blocked == blocked, id+" confirmed and guard resolved")
	check(bout.rival_hp == (1000 if blocked else 1000 - int(m.damage)*10), id+" damage")
	var clock := bout.calls.clock
	var key := bout.ground.key
	var x := bout.calls.hearth_x
	ticks(bout,m.stop)
	check(bout.calls.clock == clock and bout.ground.key == key and bout.calls.hearth_x == x and bout.ground.tick == m.startup, id+" frozen contact")
	ticks(bout,1)
	check(bout.ground.key == m.keys[2], id+" clean contact after hitstop")

func pole_axis(marks: Array) -> Vector2:
	return Vector2(marks[1][0]-marks[0][0],marks[1][1]-marks[0][1])

func swing_continuity(g: Ground) -> void:
	for chain in [false,true]:
		g.interrupt()
		g.start("c.S")
		for t in 110:
			var prior: Array = g.frame().polearm
			g.advance_attack()
			if g.move.is_empty(): break
			var marks: Array = g.frame().polearm
			check(g.trace_from == prior, "Sweep starts at the last exposed grip and tip")
			var m: Dictionary = Ground.MOVES[g.move]
			var impact := int(m.startup) if g.move == "f.S" else int(m.second_hit.startup)
			var turn := absf(rad_to_deg(pole_axis(prior).angle_to(pole_axis(marks))))
			if g.tick == impact:
				check(turn > 80 and turn < 140, "Loaded steel covers its largest arc on first active")
			else:
				check(turn < 63, "Continuous carry through retreat, pickup and replant")
			if g.tick == impact+1 or (g.move == "c.S" and g.tick == int(m.startup)+1):
				check(marks == prior, "Clean endpoint holds for a tick after contact")
			if chain and g.move == "c.S" and g.strike_number() > g.last_hit:
				g.confirm_contact()
				g.far_queued = true
		check(g.move.is_empty() and g.trace_from.is_empty(),"Recovery clears the sweep")

func heavy_continuity(g: Ground) -> void:
	for chained in [false,true]:
		g.interrupt()
		if chained:
			g.start("f.S")
			for t in Ground.MOVES["f.S"].startup: g.advance_attack()
			g.confirm_contact()
		g.start("5Hs")
		for t in 90:
			var before: Array = g.frame().polearm
			g.advance_attack()
			if g.move.is_empty(): break
			var after: Array = g.frame().polearm
			var turn := absf(rad_to_deg(pole_axis(before).angle_to(pole_axis(after))))
			if g.tick == Ground.MOVES["5Hs"].startup:
				check(turn > 90 and turn < 140, "Heavy delivers its weight on the first active")
			else: check(turn < 63, "Heavy Slash turns continuously through its load and recovery, tick %d turned %.1f degrees" % [g.tick,turn])
			if g.tick in [33,34]: check(before == after, "Heavy Slash holds the first-active blade and grip clean")
	for id: String in ["5K","2K"]:
		g.interrupt()
		g.start(id)
		for t in g.end_of_strikes(Ground.MOVES[id]) + int(Ground.MOVES[id].recovery) - 1:
			g.advance_attack()
		check(g.clip == ("neutral" if id == "5K" else "kick") and g.key == (0 if id == "5K" else 3), "Pommel recovers on its supported standing or crouching drawing")

func close_geometry(g: Ground) -> void:
	g.interrupt()
	g.start("c.S")
	for t in range(1,46):
		g.advance_attack()
		var beat := 1 if t in [11,12] else (2 if t in [26,27,28] else 0)
		check(g.strike_number() == beat,"c.S active window %d" % t)
		for face in [-1,1]:
			var gap := 90 if t < 26 else 170
			check(g.hits_rival(0,gap*face,"ready",0,face) == (beat > 0), "c.S mirrored contact")
			check(not g.hits_rival(0,340*face,"ready",0,face), "c.S misses outside polearm")
		if t in [11,26]:
			var clean: Dictionary = g.cels[g.clip].frames[1]
			check(g.frame().strike == clean.strike and g.frame().polearm == clean.polearm
				and g.frame().pivot == clean.pivot,"c.S smear matches clean contact")

func close_route(bout: Bout, root_x: int, gap: int, shield: bool, queue_on: int) -> void:
	bout.reset_round(false)
	bout.calls.hearth_x = root_x
	bout.calls.foe_x = root_x + gap
	bout.attack_age = 60 if shield else 0
	press(bout,KEY_L)
	check(bout.ground.move == "c.S", "Slash selected up close")
	var contacts: Array[String] = []
	for t in 90:
		var frozen := bout.stop_ticks
		var stun := bout.normal_stun
		var before := Vector2(bout.calls.hearth_x,bout.calls.foe_x)
		ticks(bout,1)
		if frozen:
			check(before == Vector2(bout.calls.hearth_x,bout.calls.foe_x),"No recoil during hitstop")
		elif bout.stop_ticks > 0:
			contacts.append(bout.ground.move)
			if contacts.size() > 1: check(stun > 1,"Opponent still stunned at follow-up")
			if contacts.size() == queue_on: press(bout,KEY_L)
			if contacts.size() == 3: break
	check(contacts == ["c.S","c.S","f.S"],"Three contacts at %d, gap %d, guard %s" % [root_x,gap,shield])
	check(bout.rival_hp == (1000 if shield else 790),"Independent damage or guard on all three contacts")
	check(bout.calls.hearth_x >= 60 and bout.calls.foe_x <= 975, "Route respects both walls")
	check(is_equal_approx(bout.calls.foe_x-bout.calls.hearth_x,gap+72-12+(20 if shield else 0)), "Retreat makes far Slash spacing")

func close_cancel_limits(bout: Bout) -> void:
	bout.reset_round(false)
	bout.attack_age = 0
	bout.calls.foe_x = bout.calls.hearth_x + 100
	press(bout,KEY_L)
	ticks(bout,Ground.MOVES["c.S"].startup)
	press(bout,KEY_L)
	check(bout.ground.far_queued and bout.ground.last_hit == 1,"First contact buffers the follow-up")
	bout.calls.foe_x += 250
	ticks(bout,55)
	check(bout.ground.move.is_empty() and not bout.ground.far_queued and bout.rival_hp == 960,
		"Missing the return cut drops the queued follow-up")
	bout.reset_round(false)
	bout.attack_age = 0
	bout.calls.foe_x = bout.calls.hearth_x+100
	press(bout,KEY_L)
	ticks(bout,65)
	check(bout.rival_hp == 900 and bout.ground.move.is_empty(),"A single Slash press performs exactly two hits")

func close_inputs(bout: Bout) -> void:
	bout.reset_round(false)
	bout.calls.foe_x = bout.calls.hearth_x + Ground.CLOSE_RANGE+1
	press(bout,KEY_L)
	check(bout.ground.move == "f.S","Far Slash selected outside proximity threshold")
	bout.ground.interrupt()
	bout.calls.foe_x = bout.calls.hearth_x + Ground.CLOSE_RANGE
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.0
	bout._input(trigger)
	check(bout.ground.move == "c.S","Left trigger selects close Slash at the boundary")
	var foe := 800.0
	bout.calls.hearth_x = 60
	bout.calls.foe_x = foe
	bout.attack_age = 0
	ticks(bout,20)
	press(bout,KEY_L)
	ticks(bout,1)
	check(bout.ground.move == "c.S" and not bout.ground.confirmed and bout.calls.foe_x == foe,
		"A missed close Slash cannot push Anvil or cancel into far Slash")

func heavy_defense(bout: Bout) -> void:
	var m: Dictionary = Ground.MOVES["5Hs"]
	for side in [-1,1]:
		for late in [0,int(m.active)-1]:
			bout.reset_round(false,side)
			bout.calls.foe_x = bout.calls.hearth_x+side*430
			press(bout,KEY_I)
			ticks(bout,int(m.startup)-1+late)
			# At the tip, the defender recovers without the walk-in counter.
			bout.calls.foe_x = bout.calls.hearth_x+side*230
			bout.attack_age = 64
			ticks(bout,1)
			check(bout.ground.last_hit_blocked and bout.ground.confirmed, "Heavy was blocked on the intended active frame")
			var frozen := bout.stop_ticks
			var delay := 0
			var defender_free := -1
			while not bout.ground.can_call() and delay < 90:
				press(bout,KEY_1)
				bout.request_normal("5K")
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_RIGHT_SHOULDER
				pad.pressed = true
				bout._input(pad)
				bout.call_weapon("hatchet")
				check(bout.buffered.is_empty() and bout.calls.rack.stock("daggers") == 2 and bout.ground.move == "5Hs",
					"No keyboard, pad or direct call escapes blocked Heavy")
				ticks(bout,1)
				delay += 1
				if bout.normal_stun == 0 and defender_free < 0: defender_free = delay
			check(defender_free == frozen + int(m.blockstun) and delay-defender_free == 40-late,
				"Measured Heavy disadvantage at active offset %d is %d" % [late,defender_free-delay])
			press(bout,KEY_1)
			check(bout.calls.rack.stock("daggers") == 1, "Drive reopens exactly after recovery")
		# Within his step-in range, Anvil can punish even while Hearth holds guard.
		bout.reset_round(false,side)
		bout.calls.foe_x = bout.calls.hearth_x+side*208
		bout.attack_age = 40
		press(bout,KEY_I)
		ticks(bout,int(m.startup))
		var foe_at_block := bout.calls.foe_x
		bout.guard = true
		ticks(bout,33)
		check(bout.hp == Bout.MAX_HP-100 and not bout.hearth_guarded and absf(bout.calls.foe_x-foe_at_block)>25,
			"Anvil steps inside and punishes blocked Heavy")
		bout.reset_round(false,side)
		bout.calls.foe_x = bout.calls.hearth_x+side*208
		bout.attack_age = 0
		press(bout,KEY_I)
		ticks(bout,int(m.startup))
		press(bout,KEY_1)
		ticks(bout,int(m.stop)+1)
		check(bout.calls.rack.stock("daggers") == 1 and bout.ground.move.is_empty(),"Clean Heavy still confirms into Drive")

func run() -> void:
	var bout := Bout.new()
	bout.size = Vector2(1280,720)
	bout.effects_gain = 0
	root.add_child(bout)
	bout.set_physics_process(false)
	polearms(bout)
	billhook_art(bout)
	framing(bout)
	footwork(bout)
	geometry(bout.ground)
	hit_reactions(bout)
	pad_inputs(bout)
	close_geometry(bout.ground)
	swing_continuity(bout.ground)
	heavy_continuity(bout.ground)
	heavy_defense(bout)
	close_inputs(bout)
	close_cancel_limits(bout)
	for gap in range(80,int(Ground.CLOSE_RANGE)+1):
		for pos in [60,95,330,845]:
			for shield in [false,true]:
				close_route(bout,pos,gap,shield,1 if gap%2 else 2)
	contact(bout,"5K",KEY_K,100)
	contact(bout,"2K",KEY_K,100,true)
	contact(bout,"5K",KEY_K,100,true)
	contact(bout,"5Hs",KEY_I,208)
	contact(bout,"f.S",KEY_L,208,true)
	press(bout,KEY_I)
	ticks(bout,1)
	check(bout.ground.move == "5Hs" and bout.ground.tick == 1, "Confirmed f.S cancels into heavy on block")
	bout.reset_round(false)
	bout.attack_age = 0
	bout.calls.foe_x = bout.calls.hearth_x+205
	press(bout,KEY_L)
	ticks(bout,Ground.MOVES["f.S"].startup)
	press(bout,KEY_1)
	ticks(bout,5)
	check(bout.ground.move == "" and bout.calls.phase == "action" and bout.sample.stock.daggers == 1,
		"Hitstop-buffered Use This releases Hearth and spends one weapon")
	bout.reset_round(false)
	bout.attack_age = 0
	bout.calls.foe_x = bout.calls.hearth_x+150
	press(bout,KEY_L)
	bout.calls.foe_x = bout.calls.hearth_x+82
	ticks(bout,Ground.MOVES["f.S"].startup+2)
	press(bout,KEY_1)
	press(bout,KEY_I)
	check(bout.ground.move == "f.S" and not bout.ground.confirmed and bout.calls.phase == "perch", "Shaft whiff locks recovery")
	bout.reset_round(false)
	for t in 270:
		bout.ground.step_motion(0,false)
		check(bout.ground.key < 3, "Three standing loops before a break")
	for t in 6000:
		bout.ground.step_motion(0,false)
		if bout.ground.key == 4: break
	check(bout.ground.key == 4, "A later idle break flexes the upper hand")
	var x := bout.calls.hearth_x
	bout.calls.foe_x = x + 245
	press(bout,KEY_LEFT)
	ticks(bout,24)
	check(bout.calls.hearth_x < x and bout.ground.clip == "retreat" and bout.ground.key != 0, "Retreat interrupts idle break")
	press(bout,KEY_LEFT,false)
	press(bout,KEY_RIGHT)
	ticks(bout,16)
	check(bout.ground.clip == "walk" and bout.ground.key != 0, "Forward step advances by distance")
	press(bout,KEY_2)
	var origin: float = bout.calls.pending.origin
	ticks(bout,4)
	check(bout.calls.pending.origin == origin and bout.calls.hearth_x != origin, "Released weapon keeps its cast origin")
	press(bout,KEY_RIGHT,false)
	press(bout,KEY_LEFT)
	var delivered := false
	for t in 580:
		ticks(bout,1)
		if bout.calls.deliveries > 0:
			delivered = true
			break
	check(delivered and bout.sample.stock.scythe == 1, "Delivery finds the moving rack")
	check(bout.calls.hearth_x >= 60 and bout.calls.foe_x >= bout.calls.hearth_x+80, "Wall and pushbox limits")
	bout.free()
	await process_frame
	print("Hearth ground: %d failures" % failures)
	quit(1 if failures else 0)

func _initialize() -> void:
	run.call_deferred()
