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
	var file := ProjectSettings.globalize_path("res://../art/characters/hearth-and-alloy/acrobatics/motion.json").simplify_path()
	var study := Study.new(JSON.parse_string(FileAccess.get_file_as_string(file)))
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
			check(s.daggers == 1 and s.broadsword == 1 and s.props.is_empty(), "Dagger pulled before handoff")
	check(both and first_delivery and carrying_dagger, "Show both grounded, sword delivered, then dagger carried")
	check(frames.back().daggers == 2 and frames.back().broadsword == 1, "End fully stocked")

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
	print("Hearth weapon retrieval: %d failures" % failures)
	quit(1 if failures else 0)
