extends RefCounted

# The choreography controls Alloy. Only a registered pickup or handoff can
# change inventory. A grounded prop is sampled from its own pitch coordinates.
const Rack := preload("res://scripts/hearth_weapon_rack.gd")
const AREA := 6
const HEARTH_X := 366.0
const ALLOY_X := 699.0
const PACK := Vector2(335, -128)
const RUN := ["run_a", "run_b", "run_c", "run_d"]
const HELD_BEATS := 26
var data: Dictionary

func _init(registration: Dictionary) -> void:
	data = registration

static func xy(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

static func signed_vector(v: Vector2, facing: int) -> Vector2:
	return Vector2(v.x * facing, v.y)

func grip_to_tip(id: String, angle: float, facing: int) -> Vector2:
	var key: Dictionary = data.weapons[id]
	var offset := (xy(key.tip) - xy(key.grip)) / float(key.pixels_per_world_unit)
	return signed_vector(offset.rotated(angle), facing)

func hand(id: String, facing: int) -> Vector2:
	var key: Dictionary = data.retrieval[id]
	return signed_vector((xy(key.grip) - xy(key.pivot)) / float(key.pixels_per_world_unit), facing)

func exposure(id: String, clock: int) -> Dictionary:
	var keys: Array = data.actions[id].keys
	for i in keys.size():
		var length := int(keys[i].preview_ticks)
		if clock < length:
			return {"index":i, "phase":float(maxi(clock, 0)) / maxi(length - 1, 1)}
		clock -= length
	return {"index":keys.size() - 1, "phase":1.0}

func release_tick(id: String) -> int:
	var t := 0
	var keys: Array = data.actions[id].keys
	for i in keys.size() - 1:
		t += int(keys[i].preview_ticks)
	return t

func drop(rack: Rack, piece: Rack.Piece, base: Vector2, facing: int) -> void:
	var key: Dictionary = data.weapons[piece.kind]
	var tip := base + signed_vector(xy(key.release_hand), facing) + grip_to_tip(piece.kind, key.release_angle, facing)
	var mark := Vector2(base.x + facing * float(key.plant_forward), 0)
	# Two calls can strike from the same spot. Leave the two hilts distinguishable.
	for other in rack.pieces:
		if other.area == AREA and other.state in [Rack.State.FALLING, Rack.State.PLANTED] and absf(mark.x - other.anchor.x) < 16.0:
			mark.x += facing * 16.0
	rack.discard(piece, AREA, tip, mark, facing, int(key.fall_ticks))

func loose(rack: Rack) -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	for p in rack.pieces:
		if p.area != AREA or p.state not in [Rack.State.FALLING, Rack.State.PLANTED]:
			continue
		var key: Dictionary = data.weapons[p.kind]
		var t := p.progress()
		var point := p.tip_position() + Vector2.DOWN * float(key.embed_depth) * t
		props.append({"id":p.kind, "point":point, "facing":p.facing,
			"angle":lerpf(key.release_angle, key.plant_angle, t), "planted":p.state == Rack.State.PLANTED})
	return props

func attack_samples(id: String) -> Array[Dictionary]:
	var rack := Rack.new()
	var p := rack.issue(id)
	rack.catch_weapon(p)
	var samples: Array[Dictionary] = []
	var end := release_tick(id)
	for t in end + maxi(int(data.actions[id].keys[-1].preview_ticks), int(data.weapons[id].fall_ticks) + 1) + HELD_BEATS:
		rack.step()
		if t == end:
			drop(rack, p, Vector2.ZERO, 1)
		var sample := exposure(id, t)
		sample.props = loose(rack)
		samples.append(sample)
	return samples

func world_grip(p: Rack.Piece) -> Vector2:
	var key: Dictionary = data.weapons[p.kind]
	return p.anchor + Vector2.DOWN * float(key.embed_depth) - grip_to_tip(p.kind, key.plant_angle, p.facing)

func filming() -> Array[Dictionary]:
	var frames: Array[Dictionary] = []
	var rack := Rack.new()
	var dagger: Rack.Piece
	var sword: Rack.Piece
	var ax := 475.0
	var face := 1
	var phase := "action"
	var phase_age := 0
	var pose := "guard"
	var attack := ""
	var frame := {}
	var caption := "Alloy waits ahead of Hearth"
	var which: Rack.Piece
	var pick_pose := ""
	var dest := 0.0
	var home_x := PACK.x - hand("rack", 1).x
	var return_trip := 0
	var carry_angle := 0.0
	var dagger_start := 38
	var first_release := dagger_start + release_tick("daggers")
	var second_call := dagger_start
	for i in 3:
		second_call += int(data.actions.daggers.keys[i].preview_ticks)
	second_call += 1 # On contact, while the first dagger is still in Alloy’s hand.
	var sword_start := second_call + 14
	var second_end := sword_start + release_tick("broadsword")
	for t in 720:
		rack.step()
		var throw_prop := {}
		var carried := ""
		var puff := -1
		var puff_x := 0.0
		match phase:
			"action":
				if t == 24:
					dagger = rack.issue(&"daggers")
				if t == dagger_start:
					rack.catch_weapon(dagger)
					ax = ALLOY_X
					face = -1
				if t == second_call:
					sword = rack.issue(&"broadsword")
				if t == first_release:
					drop(rack, dagger, Vector2(ax, 0), face)
				if t == sword_start:
					rack.catch_weapon(sword)
				if t == second_end:
					drop(rack, sword, Vector2(ax, 0), face)
				if t >= 24 and t < dagger_start:
					caption = "Hearth calls Daggers"
					throw_prop = airborne_throw("daggers", t - 24, dagger_start - 24)
				if t >= dagger_start and t < sword_start:
					attack = "daggers"
					frame = exposure(attack, t - dagger_start)
					caption = "Daggers strikes from the far side"
				if t >= second_call and t < sword_start:
					caption = "Hearth throws Broadsword on the Daggers hit"
					throw_prop = airborne_throw("broadsword", t - second_call, sword_start - second_call)
				if t >= sword_start:
					attack = "broadsword"
					frame = exposure(attack, t - sword_start)
					caption = "Broadsword sends the opponent back toward Hearth"
				if t >= second_end:
					caption = "Both weapons stay where they land"
				if t >= second_end + 15:
					# His retreat separates his boots from the two floor marks.
					attack = ""
					pose = "stride" if t < second_end + 21 else "lift"
					ax = move_toward(ax, ALLOY_X + 24, 3.5)
				if t >= dagger_start - 3 and t < dagger_start + 8:
					puff = t - dagger_start + 3
					puff_x = ax
				if t == second_end + 40:
					phase = "choose"
			"choose":
				which = rack.next_pickup()
				if which == null:
					phase = "standby"
					face = 1
					phase_age = 0
					attack = ""
					caption = "Both weapons are back in Hearth’s rack"
				else:
					attack = ""
					return_trip += 1
					face = -1 if which.anchor.x < ax else 1
					pick_pose = "lift" if which.kind == &"broadsword" else "reach"
					dest = world_grip(which).x - hand(pick_pose, face).x
					phase = "approach"
					phase_age = 0
					caption = "Alloy goes back for the dagger" if return_trip == 2 else "Alloy collects the broadsword first"
			"approach":
				ax = move_toward(ax, dest, 7.0)
				pose = RUN[(phase_age / 4) % RUN.size()]
				if is_equal_approx(ax, dest):
					phase = "pickup"
					phase_age = 0
					pose = pick_pose
			"pickup":
				pose = pick_pose
				if phase_age >= 13:
					var reach := Vector2(ax, 0) + hand(pose, face)
					var anchor := which.anchor + reach - world_grip(which)
					# Feet and the drawing's hand socket must reach the prop.
					if not rack.collect(which, AREA, Vector2(anchor.x, which.anchor.y)):
						push_error("Missed the planted weapon")
						return []
					phase = "pull"
					phase_age = 0
			"pull":
				pose = pick_pose if phase_age < 6 else "lift"
				var plant_angle := float(data.weapons[which.kind].plant_angle)
				if which.facing != face:
					plant_angle = -plant_angle
				carry_angle = lerpf(plant_angle, -2.14, clampf(float(phase_age) / 12, 0, 1))
				if phase_age >= 15:
					if rack.ready_to_deliver():
						face = -1
						phase = "return"
					else:
						phase = "choose"
					phase_age = 0
			"return":
				# The confirmed sword gets the quick Back to the Shadows trip.
				var speed := 15.0 if return_trip == 1 else 6.4
				ax = move_toward(ax, home_x, speed)
				pose = RUN[(phase_age / 4) % RUN.size()]
				if return_trip == 1 and phase_age < 9:
					puff = phase_age
					puff_x = dest
				if is_equal_approx(ax, home_x):
					pose = "rack"
					face = 1
					phase = "offer"
					phase_age = 0
			"offer":
				pose = "rack"
				carry_angle = lerpf(-1.40, -0.16, minf(1.0, phase_age / 10.0))
				if phase_age == 14:
					if not rack.deliver(AREA, Vector2(ax, 0) + hand(pose, face), AREA, PACK):
						push_error("Missed Hearth’s pack")
						return []
					caption = "Broadsword is stocked. The dagger is still planted." if return_trip == 1 else "Both weapons are back in Hearth’s rack"
				if phase_age >= 36:
					phase = "choose"
			"standby":
				ax = move_toward(ax, 475, 6.4)
				pose = RUN[(phase_age / 4) % RUN.size()]
				if ax == 475:
					phase = "done"
					phase_age = 0
			"done":
				pose = "guard"
				if phase_age >= 36:
					break

		if which != null and which.state == Rack.State.CARRIED:
			carried = String(which.kind)
			caption = "Alloy carries the broadsword to Hearth" if return_trip == 1 else "Alloy brings the dagger back"
		frames.append({"x":ax, "face":face, "pose":pose, "attack":attack, "frame":frame,
			"props":loose(rack), "carried":carried, "carry_angle":carry_angle, "throw":throw_prop,
			"daggers":rack.stock(&"daggers"), "broadsword":rack.stock(&"broadsword"),
			"caption":caption, "puff":puff, "puff_x":puff_x, "rear":phase != "action" or t < dagger_start,
			"foe_x":lerpf(623, 551, clampf((t - sword_start - 23) / 10.0, 0, 1)),
			"reaction":t - sword_start - 22 if t >= sword_start + 22 and t < sword_start + 42 else (t - dagger_start - 8 if t >= dagger_start + 8 and t < dagger_start + 20 else -1)})
		phase_age += 1
	return frames

func airborne_throw(id: String, age: int, duration: int) -> Dictionary:
	var t := float(age) / duration
	var mark := PACK.lerp(Vector2(ALLOY_X - 15, -64), t) + Vector2.UP * 50 * sin(t * PI)
	return {"id":id, "point":mark, "facing":1, "angle":-1.3 - t * TAU, "planted":false}
