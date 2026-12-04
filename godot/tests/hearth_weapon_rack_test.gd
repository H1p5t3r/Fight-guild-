extends SceneTree

const Rack := preload("res://scripts/hearth_weapon_rack.gd")
const Study := preload("res://../scripts/alloy-retrieval-study.gd")
const FLOOR := Vector2(433, 0)
const PACK := Vector2(212, -123)
var failures := 0

func check(value: bool, what: String) -> void:
	if not value:
		failures += 1
		printerr(what)

func cast(rack: Rack, id: StringName, x: float, facing := 1) -> Rack.Piece:
	var p := rack.issue(id)
	check(p != null and rack.catch_weapon(p), "Throw and catch " + id)
	check(rack.discard(p, 6, Vector2(x, -37), Vector2(x, 0), facing, 6), "Release " + id)
	return p

func settle(rack: Rack, ticks := 6) -> void:
	for t in ticks:
		rack.step()

func one_weapon(id: StringName) -> void:
	var rack := Rack.new()
	var reserve := rack.stock(id) - 1
	var p := cast(rack, id, FLOOR.x)
	check(p.state == Rack.State.FALLING and rack.stock(id) == reserve, "Charged on release")
	check(not rack.collect(p, 6, FLOOR) and not rack.discard(p, 0, PACK, PACK, -1, 3), "Air pickup or duplicate discard")
	settle(rack)
	check(p.state == Rack.State.PLANTED and p.tip_position() == FLOOR, "Plant at authored mark")
	settle(rack, 3600)
	check(p.state == Rack.State.PLANTED and p.tip_position() == FLOOR and p.area == 6 and rack.stock(id) == reserve, "Floor persistence while Alloy is away")
	check(not rack.collect(p, 7, FLOOR) and not rack.collect(p, 6, FLOOR + Vector2(40, 0)), "Remote pickup")
	check(rack.collect(p, 6, FLOOR) and p.state == Rack.State.CARRIED and rack.stock(id) == reserve, "Keep slot empty while carrying")
	check(not rack.deliver(7, PACK, 6, PACK) and not rack.deliver(6, FLOOR, 6, PACK), "Remote return")
	check(rack.deliver(6, PACK, 6, PACK) and rack.stock(id) == reserve + 1, "Refill on handoff")
	check(not rack.deliver(6, PACK, 6, PACK), "Duplicate handoff")

func two_weapons() -> void:
	for face in [-1, 1]:
		var rack := Rack.new()
		var dagger := cast(rack, &"daggers", 122*face, face)
		# The other weapon can be thrown immediately while the first is in flight.
		var sword := cast(rack, &"broadsword", 153*face, face)
		settle(rack)
		check(rack.next_pickup() == sword and not rack.collect(dagger, 6, dagger.anchor), "Newest first")
		check(rack.collect(sword, 6, sword.anchor) and rack.next_pickup() == null, "One different weapon per trip")
		check(rack.deliver(6, PACK, 6, PACK) and rack.stock(&"broadsword") == 1, "Sword restored on first delivery")
		check(dagger.state == Rack.State.PLANTED and dagger.anchor == Vector2(122*face, 0) and rack.stock(&"daggers") == 1, "The first dagger stayed on the pitch")
		check(rack.collect(dagger, 6, dagger.anchor) and rack.deliver(6, PACK, 6, PACK), "Second trip brings dagger")

func buffered_followup() -> void:
	var rack := Rack.new()
	var first := rack.issue(&"daggers")
	rack.catch_weapon(first)
	var second := rack.issue(&"broadsword")
	check(second != null and not rack.catch_weapon(second), "Reserve the follow-up on contact without putting two weapons in Alloy’s hands")
	check(rack.issue(&"hatchet") == null, "No duplicate throw in flight")
	rack.discard(first, 6, Vector2(430, -52), FLOOR, 1, 6)
	check(rack.catch_weapon(second) and first.state == Rack.State.FALLING, "Second catch need not wait for the floor")

func paired_daggers() -> void:
	var rack := Rack.new()
	var left := cast(rack, &"daggers", 233)
	var right := cast(rack, &"daggers", 260)
	settle(rack)
	check(left != right and rack.issue(&"daggers") == null, "Exactly two physical daggers")
	check(rack.collect(right, 6, right.anchor) and rack.next_pickup() == left, "Locate the second dagger")
	check(not rack.ready_to_deliver() and not rack.deliver(6, PACK, 6, PACK) and rack.stock(&"daggers") == 0, "One dagger cannot remotely refill the pair")
	check(rack.collect(left, 6, left.anchor) and rack.stock(&"daggers") == 0, "Both collected, still empty")
	check(rack.deliver(6, PACK, 6, PACK) and rack.stock(&"daggers") == 2, "One complete paired delivery")

func preview() -> void:
	var file := "res://data/hearth_pair.json"
	var study := Study.new(JSON.parse_string(FileAccess.get_file_as_string(file)).motion)
	for id: String in study.data.weapons:
		var samples := study.attack_samples(id)
		check(samples.front().props.is_empty() and samples.back().props[0].planted, "Release art reaches a planted prop for " + id)
		check(samples.back().props[0].point == samples[-10].props[0].point, "Held ending cannot drag the prop for " + id)
	var rack := Rack.new()
	var p := rack.issue(&"daggers")
	rack.catch_weapon(p)
	study.drop(rack, p, Vector2(300, 0), -1)
	var q := rack.issue(&"daggers")
	rack.catch_weapon(q)
	study.drop(rack, q, Vector2(300, 0), -1)
	check(p.anchor != q.anchor, "A double Daggers call leaves two visible hilts at the same catch location")
	var frames := study.filming()
	check(not frames.is_empty(), "Two-trip demonstration")
	if frames.is_empty():
		return
	var anchored := Vector2.ZERO
	var both := false
	var first_delivery := false
	var carrying_dagger := false
	var exposed_second_trip := false
	for s in frames:
		both = both or s.props.size() == 2
		for prop: Dictionary in s.props:
			if prop.id == &"daggers" and prop.planted:
				if anchored == Vector2.ZERO:
					anchored = prop.point
				check(anchored == prop.point, "Dagger moved when Alloy moved")
				first_delivery = first_delivery or (both and s.broadsword == 1)
		if s.carried == "daggers":
			carrying_dagger = true
			exposed_second_trip = exposed_second_trip or s.vulnerable
			check(s.daggers == 1 and s.broadsword == 1 and s.props.is_empty(), "Dagger pulled before handoff")
		elif s.carried == "broadsword":
			check(not s.vulnerable, "Back to the Shadows covers the finisher’s delivery")
	check(both and first_delivery and carrying_dagger, "Show both grounded, sword delivered, then dagger carried")
	check(exposed_second_trip, "The earlier weapon comes home on a separate normal delivery")
	check(frames.back().daggers == 2 and frames.back().broadsword == 1, "End fully stocked")

func call_timing(data: Dictionary, id: String, direction: int) -> void:
	var demo := Study.new(data)
	var enemy := Study.HEARTH_X + direction*200
	check(demo.use_this(id, enemy), "Accept the first input for " + id)
	check(not demo.use_this(id, enemy), "Only one outbound implement")
	var snapshot: Dictionary = demo.pending.duplicate()
	var expected := enemy + direction*(Study.TARGET_GAP if id == "daggers" else -Study.TARGET_GAP)
	demo.foe_x = enemy + direction*80
	var release := demo.airborne_throw(snapshot,Study.THROW_RELEASE)
	var catch_pose := demo.airborne_throw(snapshot,Study.FLIGHT)
	var apex_tick := (Study.FLIGHT+Study.THROW_RELEASE)/2
	var apex := demo.airborne_throw(snapshot,apex_tick)
	var next := demo.airborne_throw(snapshot,apex_tick+1)
	var flick := demo.airborne_throw(snapshot,Study.THROW_RELEASE+1)
	check(Study.FLIGHT == 34 and apex.center.y < (float(release.center.y)+float(catch_pose.center.y))*.5-60,
		"The implement spends 34 ticks on its registered high arc")
	check(absf(next.angle-apex.angle) < .4*absf(flick.angle-release.angle),
		"The broad face turns slowly through the apex on either side")
	check(Vector2(release.grip).is_equal_approx(Vector2(snapshot.origin,0)+Study.signed_vector(Study.RELEASE_HAND,direction)), "Release stays in Hearth's hand")
	check_throw_spin(demo,snapshot)
	for tick in Study.FLIGHT + 2:
		var s := demo.next_frame()
		if tick == 0:
			check(s.plane == "seat" and s.smoke.size() == 1 and s.smoke[0].plane == "seat" and s.smoke[0].age == 0, "Departure starts at the seated origin on input")
		if tick >= Study.DEPART and tick < Study.FLIGHT-Study.REVEAL:
			check(s.plane == "hidden" and s.intercept.is_empty() and s.attack.is_empty(), "No visible actor or pitch shadow in transit")
		if tick >= Study.FLIGHT-Study.REVEAL and tick < Study.FLIGHT:
			check(s.intercept == id and s.x == expected and s.plane == "pitch" and s.attack.is_empty(), "Three empty-handed arrival frames at the locked position")
			check(s.throw.id == id and demo.active == null, "Weapon remains in flight through interception")
		if tick == Study.FLIGHT:
			var end := demo.airborne_throw(snapshot, Study.FLIGHT)
			var pin := demo.socket(id, "catch", s.face)
			check(s.throw.is_empty() and s.frame.index == 0 and s.attack == id and demo.active.state == Rack.State.HELD, "One weapon on the catch frame")
			check(Vector2(end.grip).is_equal_approx(Vector2(expected, 0)+Vector2(pin.hand)), "Thrown grip lands exactly in the receiving hand")
			var cel: Dictionary = data.actions[id].keys[0]
			var tip := Study.signed_vector((Study.xy(data.weapons[id].catch_tip)-Study.xy(cel.pivot))/float(cel.pixels_per_world_unit), s.face)
			check(Vector2(end.point).is_equal_approx(Vector2(expected, 0)+tip), "Thrown tip meets the drawn blade on both sides")
		if tick == Study.FLIGHT+1:
			check(s.frame.index == data.frame_order.find("carry"), "Weapon already moving on the frame after the catch")
	var contact: Dictionary = {"daggers":4, "scythe":6, "hatchet":8, "broadsword":10}
	check(demo.beat(id, "contact") == contact[id], "The catch snaps into contact on the designed tick for " + id)
	var first := demo.exposure(id,contact[id])
	var clean := demo.exposure(id,contact[id]+1)
	check(first.index == clean.index and first.tick == 0 and clean.tick == 1 and data.actions[id].has("smear"),
		"One smeared contact, then the identical clean drawing for "+id)
	check(data.actions[id].keys[first.index].get("travel_up",0) == 0,"Contact keeps its root across the clean hold")

func check_throw_spin(demo: Study, call: Dictionary) -> void:
	var release := demo.airborne_throw(call, Study.THROW_RELEASE)
	var end := demo.airborne_throw(call, Study.FLIGHT)
	var previous := release
	var radius := Vector2(release.center).distance_to(release.grip)
	var turned := 0.0
	for tick in range(Study.THROW_RELEASE+1, Study.FLIGHT+1):
		var prop := demo.airborne_throw(call, tick)
		# Measure the visible on-screen motion, including the mirrored cross-up.
		var a := Vector2(previous.point)-Vector2(previous.grip)
		var b := Vector2(prop.point)-Vector2(prop.grip)
		var step := a.angle_to(b) * float(call.throw_face)
		turned += step
		check(step > 0 and step < PI/2, "Each exposure rotates forward without spinning backward")
		check(is_equal_approx(Vector2(prop.center).distance_to(prop.grip),radius), "Grip orbits the balance point at a fixed radius")
		previous = prop
	var turns := 2 if call.piece.kind == &"daggers" else 1
	check(turned > TAU*turns and turned < TAU*(turns+1), "Weapon completes the intended visible tumble")
	check(end.grip.distance_to(end.center) > 3.0, "The throw rotates around the weapon, clear of the catch grip")

func chain_and_return(data: Dictionary, first_id: String, second_id: String, result: String) -> void:
	var demo := Study.new(data)
	check(demo.use_this(first_id, 610, result), "Accept opener")
	for t in 100:
		demo.next_frame()
		if demo.confirmed or demo.phase == "choose":
			break
	if result == "whiff":
		check(not demo.use_this(second_id, 540), "A whiff cannot open another call")
		return
	var location := demo.ax
	var facing := demo.face
	var spent: Rack.Piece = demo.active
	check(demo.use_this(second_id, 535, result), "One follow-up on " + result)
	check_throw_spin(demo,demo.pending)
	var delivered := false
	var last := {}
	for t in 850:
		last = demo.next_frame()
		if t == 0:
			check(last.smoke.any(func(p: Dictionary) -> bool: return p.kind == "out" and p.age == 0 and p.plane == "pitch" and p.x == location), "The follow-up smoke starts at Alloy")
		if t == Study.DEPART:
			check(spent.state == Rack.State.FALLING and last.plane == "hidden", "First implement actually drops on vanishing")
		if t == Study.FLIGHT-Study.REVEAL or t == Study.FLIGHT:
			check(last.x == location and last.face == facing, "Follow-up keeps its side, even for Daggers")
		if t == Study.FLIGHT:
			check(spent.state == Rack.State.PLANTED and demo.active != spent, "New catch while the spent weapon stays in the ground")
		if demo.confirmed:
			check(not demo.use_this("scythe", 530), "No third call before retreat")
		if t > Study.FLIGHT and demo.calls == 0:
			delivered = true
			break
	check(delivered and last.plane == "seat", "Outing returns to the perch")
	check(demo.rack.stock(&"daggers") == 2 and demo.rack.stock(first_id) >= 1 and demo.rack.stock(second_id) >= 1, "Inventory replenished only after collection and delivery")

func return_windows(data: Dictionary, id: String, result: String, side: int) -> void:
	var demo := Study.new(data)
	demo.use_this(id, Study.HEARTH_X + side*160, result)
	var pickup_seen := false
	var offer_seen := false
	var returning := false
	for tick in 600:
		var s := demo.next_frame()
		if demo.phase == "action" and (s.intercept != "" or s.attack != ""):
			var protected_hit: bool = result == "hit" and s.attack != "" and tick >= Study.FLIGHT+demo.beat(id,"contact")
			check(s.vulnerable != protected_hit, "Punishable startup and clean-hit protection for " + id)
		if demo.phase in ["approach", "pickup", "pull", "return", "offer", "choose"]:
			check(s.plane == "rear" and s.depth == 1.0, "The entire retrieval stays behind the fighters")
			var view := Study.return_projection(s, Vector2.ZERO, 1.8, Vector2(-38,-95))
			check(is_equal_approx(view.units, 1.8 * Study.REAR_SCALE), "Constant rear-lane body scale")
			var age := demo.clock - 1 - demo.phase_start
			if demo.phase == "pull" and age == 0:
				pickup_seen = true
				var wrist: Vector2 = view.at + demo.hand(s.pose,s.face)*float(view.units)
				check(wrist.is_equal_approx(demo.world_grip(demo.pick)*1.8), "Glove meets the planted grip for " + id)
				var point := wrist+demo.grip_to_tip(id,s.carry_angle,s.plant_face)*1.8
				check(point.is_equal_approx((demo.pick.anchor+Vector2.DOWN*float(data.weapons[id].embed_depth))*1.8), "Tip stays registered when the weapon changes hands")
			if demo.phase == "offer" and age == Study.RACK_FRAME:
				offer_seen = true
				var wrist: Vector2 = view.at + demo.hand("rack",1)*float(view.units)
				check(wrist.is_equal_approx(Study.PACK*1.8) and not s.vulnerable, "Rack contact closes the window on the same frame")
			var inbound := demo.phase == "return" or (demo.phase == "offer" and age < Study.RACK_FRAME)
			returning = returning or inbound
			check(s.vulnerable == (inbound and result != "hit"), "Return window for %s on %s during %s" % [id,result,demo.phase])
			if not s.vulnerable:
				check(not demo.confirm_opponent_hit(s), "Protected contact has no effect")
		if demo.phase == "perch":
			break
	check(pickup_seen and returning and offer_seen and demo.phase == "perch", "Complete the round trip for " + id)

func interrupted_return(data: Dictionary, at: String, pair_daggers: bool) -> void:
	var demo := Study.new(data)
	var id := "daggers" if pair_daggers else "broadsword"
	demo.use_this(id, 610, "block")
	var chained := false
	var hit := false
	var bundled := false
	var tips: Array[Vector2] = []
	for t in 800:
		var s := demo.next_frame()
		if pair_daggers and demo.confirmed and not chained:
			chained = demo.use_this(id, 610, "block")
		if s.carried == "daggers" and demo.phase in ["choose", "approach", "pickup"] and demo.rack.next_pickup() != null:
			bundled = true
			check(not demo.confirm_opponent_hit(s), "Fetching the second dagger stays safe with the first in hand")
		if demo.phase == at and s.vulnerable:
			var view := Study.return_projection(s, Vector2.ZERO, 1.0, Vector2(-32, Study.REAR_Y))
			var grip: Vector2 = view.at + demo.hand(s.pose, s.face)*float(view.units)
			for i in s.held_items.size():
				tips.append(grip + demo.grip_to_tip(s.held_items[i], s.carry_angle+i*0.24, s.face)*float(view.units))
			hit = demo.confirm_opponent_hit(s)
			break
	check(hit and (bundled or not pair_daggers), "Contact interrupts the exposed " + at)
	if not hit:
		return
	var drops := demo.rack.pieces.filter(func(p: Rack.Piece) -> bool: return p.state == Rack.State.FALLING)
	check(drops.size() == (2 if pair_daggers else 1) and demo.rack.stock(id) == 0, "A hit drops only the carried weapons without refilling the rack")
	var props := demo.loose(demo.rack)
	for i in mini(tips.size(), props.size()):
		var point: Vector2 = props[i].point + Vector2(-32*float(props[i].rear_parallax), 0)
		check(point.is_equal_approx(tips[i]) and is_equal_approx(props[i].size, Study.REAR_SCALE), "Interrupted weapon leaves the displayed hand at its existing size")
	for t in range(1, 240):
		var s := demo.next_frame()
		check(s.down_age == t and s.plane == "rear", "Knockdown stays visible on the return lane")
		check(not demo.confirm_opponent_hit(s) and not demo.use_this("hatchet",610), "No rehit or call during knockdown")
		check(demo.rack.stock(id) == 0 and s.held_items.is_empty(), "No collection or refill during knockdown")
	var awake := demo.next_frame()
	check(awake.down_age == -1 and demo.phase == "approach", "Resume collection exactly four seconds after impact")
	for t in 750:
		demo.next_frame()
		if demo.phase == "perch":
			break
	check(demo.phase == "perch" and demo.rack.stock(id) == (2 if pair_daggers else 1), "Resume retrieval after an interruption")

func roll_recovery(data: Dictionary, direction: int, from_rear: bool) -> void:
	var demo := Study.new(data)
	var enemy := Study.HEARTH_X + direction*205
	demo.use_this("hatchet", enemy, "block")
	var s := demo.next_frame()
	for t in 350:
		if s.vulnerable and ((demo.phase == "return") if from_rear else (s.intercept != "")): break
		s = demo.next_frame()
	var flying: Dictionary = s.throw
	check(demo.confirm_opponent_hit(s), "Interrupt the real assist in either lane")
	if not from_rear:
		check(Vector2(s.props[0].point).is_equal_approx(flying.point) and is_equal_approx(s.props[0].size,flying.size),
			"Interrupted tumbling prop drops at its displayed blade tip and scale")
	var lane := Vector2(0,Study.REAR_Y)
	var start: Vector2 = Study.return_projection(s,Vector2.ZERO,1.0,lane).at
	var last := start
	var start_face: int = s.face
	for t in range(1,Study.KNOCKDOWN_TICKS):
		s = demo.next_frame()
		var foot: Vector2 = Study.return_projection(s,Vector2.ZERO,1.0,lane).at
		if t == Study.ROLL_START: start = foot
		if t >= Study.ROLL_START:
			check(not s.vulnerable and foot.y <= last.y+0.01, "Roll descends in depth without reopening a hurtbox")
			check((foot.x-last.x)*start_face < .01 and foot.distance_to(last) < 5.0, "Roll travels continuously away from the strike")
		last = foot
	check(s.plane == "rear" and last.y < start.y-5 and absf(last.x-start.x)>30, "Both knockdown origins roll back across the pitch")
	s = demo.next_frame()
	var wake: Vector2 = Study.return_projection(s,Vector2.ZERO,1.0,lane).at
	check(s.down_age == -1 and wake.distance_to(last) < 1, "The last roll drawing and first retrieval share a landing")
	check(demo.use_this("scythe",enemy), "The roll finishes within the original 240 ticks")

func repeated_knockdown(data: Dictionary) -> void:
	var demo := Study.new(data)
	for id in ["scythe", "hatchet"]:
		check(demo.use_this(id, 610), "A stocked call is available on each wake-up")
		var s := demo.next_frame()
		for t in Study.FLIGHT: s = demo.next_frame()
		check(s.attack == id and demo.confirm_opponent_hit(s), "An attack can be interrupted after the catch")
		check(s.down_age == 0 and demo.rack.stock(id) == 0, "Each confirmed hit starts a fresh knockdown")
		for t in range(1, 240):
			s = demo.next_frame()
			check(s.down_age == t, "Each knockdown lasts the full four seconds")
		s = demo.next_frame()
		check(s.down_age == -1, "Wake up on the same tick after every hit")

func scene_registration() -> void:
	var dir := ProjectSettings.globalize_path("res://../art/characters/hearth-and-alloy").simplify_path()
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("poses.json")))
	var idle: Dictionary = poses.hearth_idle
	var chosen: Dictionary = idle.options.filter(func(k: Dictionary) -> bool: return k.choice == idle.selected)[0]
	check(idle.selected == "B" and poses.sheets.guard.hearth.file == chosen.file, "B is the default prototype guard")
	for pose: Dictionary in [poses.sheets.guard.hearth, idle.empty, idle.release]:
		check(pose.pivot == chosen.pivot and pose.pixels_per_world_unit == chosen.pixels_per_world_unit, "Boots and pole stay planted during the throw")
	for area in 9:
		var bounds := Vector2(1280,460)
		var name := ArenaStage.plane_file(area,1).get_file().trim_suffix("-mid.webp")
		var pins: Array = poses.standby.perches[name]
		check(pins==Study.supports(area) and pins.size()==6,"Six matching stage and runtime registrations")
		for camera in [{"center":0.33,"zoom":1.32,"lift":0.0},{"center":0.72,"zoom":1.61,"lift":44.0}]:
			var rect := ArenaStage.layer_rect(bounds,ArenaStage.PLATE_SIZE,ArenaStage.DEPTHS[1],camera.center,camera.zoom,camera.lift)
			for i in pins.size():
				var prop := Study.perch_projection(poses.standby,area,bounds,camera,i)
				var pixel: Vector2 = (Vector2(prop.at)-rect.position)/rect.size*ArenaStage.PLATE_SIZE
				check(pixel.is_equal_approx(Study.xy(pins[i])),"Hips stay on the same painted support under zoom and pan")
				check(prop.units < bounds.x*camera.zoom/1000.0*.68,"Seated depth is independent of the nearer delivery lane")

func _initialize() -> void:
	for id in [&"scythe", &"hatchet", &"broadsword", &"daggers"]:
		one_weapon(id)
	two_weapons()
	buffered_followup()
	paired_daggers()
	var first := Rack.new()
	var second := Rack.new()
	var first_hatchet := cast(first, &"hatchet", FLOOR.x)
	settle(first)
	check(second.stock(&"hatchet") == 1 and not second.collect(first_hatchet, 6, FLOOR), "Independent mirror-match inventory")
	preview()
	scene_registration()
	var file := "res://data/hearth_pair.json"
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file)).motion
	for id: String in data.actions:
		for face in [-1, 1]:
			call_timing(data, id, face)
			for result in ["block", "hit", "whiff"]:
				return_windows(data, id, result, face)
	for side in [-1,1]:
		roll_recovery(data,side,false)
		roll_recovery(data,side,true)
	repeated_knockdown(data)
	interrupted_return(data, "return", true)
	interrupted_return(data, "offer", false)
	for opening: String in data.actions:
		for followup: String in data.actions:
			if opening != followup or opening == "daggers":
				chain_and_return(data, opening, followup, "block")
	chain_and_return(data, "daggers", "broadsword", "hit")
	chain_and_return(data, "hatchet", "daggers", "whiff")
	print("Hearth weapon retrieval: %d failures" % failures)
	quit(1 if failures else 0)
