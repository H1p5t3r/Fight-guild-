extends RefCounted

# The choreography controls Alloy. Only a registered pickup or handoff can
# change inventory. A grounded prop is sampled from its own pitch coordinates.
const Instruction := preload("res://scripts/hearth_instruction.gd")
const Rack := preload("res://scripts/hearth_weapon_rack.gd")
const AREA := 6
const HEARTH_X := 366.0
const PACK := Vector2(335, -128)
const RACK_EYE := Vector2(-38, -112)
const RUN := ["run_a", "run_b", "run_c", "run_d"]
const HELD_BEATS := 26
var data: Dictionary
var field_id: int

# Each mirror owner has three interleaved, disjoint physical seats on the same plate.
# A presentation-only smoke hop leaves the Use This clock available on every tick.
static var standby: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_pair.json")).standby
const PERCH_BOUNDS := Vector2(1280,720)
const PERCH_WAIT := 14
var bank: int
var seat := -1
var candidate := -1
var dwell := 0
var hop_to := -1
var hop_start := -100
var seat_area := -1

func _init(registration: Dictionary, stage_id := AREA, owner_bank := -1) -> void:
	data = registration
	field_id = stage_id
	bank = owner_bank
	caption = perch_caption()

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
			return {"index":i, "tick":clock, "phase":float(maxi(clock, 0)) / maxi(length - 1, 1)}
		clock -= length
	return {"index":keys.size() - 1, "tick":clock, "phase":1.0}

static func strike_key(id: String, action: Dictionary, frame: Dictionary) -> Dictionary:
	var index := int(frame.index)
	var tick := int(frame.tick)
	var cel: Dictionary = action.keys[index]
	match id:
		"daggers":
			# Catch low, plant, invert on the empty palm and cut out of the cartwheel.
			if index == 1: cel = action.keys[2]
			elif index == 2: cel = action.keys[3]
			elif index == 3: cel = action["pass"]
			elif index == 5 and tick > 0: cel = action.brake
		"scythe":
			# Plant and push with the shaft low, then bring both fists up together.
			if index == 1: cel = action.keys[2]
			elif index == 2: cel = action["pass"]
			elif index == 3: cel = action.brake
			elif index == 5 and tick < 2: cel = action.keys[4]
		"hatchet":
			if index == 3 and tick > 0: cel = action["pass"]
			elif index == 5 and tick < 3: cel = action.brake
		"broadsword":
			# Show the edge-on part of the waist-high turn before the flat comes around.
			if index == 3 and tick >= 2: cel = action["pass"]
			elif index == 5 and tick < 2: cel = action.brake
	return cel

# Only airborne spacing moves the root. A registered palm, planted boot or
# clean active endpoint stays fixed. The same offset follows a released prop.
static func strike_offset(id: String,frame: Dictionary) -> Vector2:
	var tick := int(frame.tick)
	if id == "hatchet" and frame.index == 3 and tick == 2: return Vector2(0,-4)
	if id == "hatchet" and frame.index == 5: return Vector2(0,[-47,-34,-21,-11,-2][tick])
	if id == "scythe" and frame.index == 2: return Vector2(0,-4*tick)
	if id == "scythe" and frame.index == 3: return Vector2(0,-7*tick)
	return Vector2.ZERO

func release_tick(id: String) -> int:
	var t := 0
	var keys: Array = data.actions[id].keys
	for i in keys.size() - 1:
		t += int(keys[i].preview_ticks)
	return t

func drop(rack: Rack, piece: Rack.Piece, base: Vector2, facing: int) -> void:
	var key: Dictionary = data.weapons[piece.kind]
	var tip := base + signed_vector(xy(key.release_hand), facing) + grip_to_tip(piece.kind, key.release_angle, facing)
	plant(rack, piece, base.x, tip, facing, key.release_angle)

func plant(rack: Rack, piece: Rack.Piece, x: float, tip: Vector2, facing: int, angle: float, interrupted := false) -> void:
	var key: Dictionary = data.weapons[piece.kind]
	var mark := Vector2(x if interrupted else x + facing * float(key.plant_forward), 0)
	# Two calls can strike from the same spot. Leave the two hilts distinguishable.
	for other in rack.pieces:
		if other.area == field_id and other.state in [Rack.State.FALLING, Rack.State.PLANTED] and absf(mark.x - other.anchor.x) < 16.0:
			mark.x += facing * 16.0
	rack.discard(piece, field_id, tip, mark, facing, int(key.fall_ticks), angle, interrupted)

func loose(rack: Rack) -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	for p in rack.pieces:
		if p.area != field_id or p.state not in [Rack.State.FALLING, Rack.State.PLANTED]:
			continue
		var key: Dictionary = data.weapons[p.kind]
		var t := p.progress()
		var point := p.tip_position() + Vector2.DOWN * float(key.embed_depth) * t
		props.append({"id":p.kind, "point":point, "facing":p.facing,
			"size":lerpf(p.release_scale, 1.0, t), "rear_parallax":p.rear_parallax*(1.0-t),
			"angle":lerp_angle(p.release_angle, key.plant_angle, t), "planted":p.state == Rack.State.PLANTED})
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

# The caller samples both the opponent and Alloy at input time. All ensuing
# events use that snapshot, including after a side switch or camera movement.
const FLIGHT := 34
const THROW_RELEASE := 4
const KNOCKDOWN_TICKS := 240
const ROLL_START := KNOCKDOWN_TICKS - 32
const ROLL_DISTANCE := 42.0
const REAR_ROLL_DEPTH := 1.36
const REVEAL := 3
const DEPART := 3
const WITHDRAW_TICKS := 10
const RACK_FRAME := 14
const REAR_SCALE := 0.88
const REAR_TRAVEL := 0.36
const REAR_Y := ((ArenaStage.FAR_TOUCHLINE - ArenaStage.SCENE_BASELINE) * ArenaStage.SCENE_WORLD_WIDTH
	* ArenaStage.PLATE_SIZE.y / ArenaStage.PLATE_SIZE.x * REAR_TRAVEL)
const TARGET_GAP := 76.0
# Blade-only regions in pitch units about Alloy’s attack pivot, facing right.
# The crescent sweeps upwards; the hatchet cuts diagonally down. Each uses
# the same registered arc on an opener, a chain and either side of the pitch.
const STRIKES := {
	"daggers": {"block_push":2,"arc":[Rect2(54,-66,29,12)], "damage":16, "stun":50, "guard":8, "recovery":30, "surface":"pierce"},
	"scythe": {"block_push":7,"arc":[Rect2(41,-151,25,21),Rect2(48,-173,28,26),Rect2(37,-185,44,18)], "damage":21, "stun":23, "guard":14, "recovery":8, "surface":"cut"},
	"hatchet": {"block_push":4,"arc":[Rect2(45,-129,20,24),Rect2(56,-117,24,24)], "damage":24, "stun":24, "guard":15, "recovery":16, "surface":"cut"},
	"broadsword": {"block_push":10,"arc":[Rect2(29,-66,66,16)], "damage":27, "stun":35, "guard":18, "recovery":4, "surface":"cut"},
}
const OPPONENT := 623.0
const RELEASE_HAND := Vector2(72, -88)
var rack := Rack.new()
var instruction := Instruction.new()
var clock := 0
var phase := "perch"
var phase_start := 0
var hearth_x := HEARTH_X
var hearth_face := 1
var rack_offset := Vector2.ZERO
var ax := HEARTH_X
var face := 1
var foe_x := OPPONENT
var calls := 0
var pending := {}
var last_held := {}
var active: Rack.Piece
var strike_start := 0
var outcome := ""
var confirmed := false
var resolved := false
var last_throw := -100
var contact_at := -100
var pushed := false
var from_x := 0.0
var to_x := 0.0
var clouds: Array[Dictionary] = []
var pose := "rest"
var pick: Rack.Piece
var pick_pose := ""
var pickup_started := 0
var dest := 0.0
var carry_angle := 0.0
var deliveries := 0
var caption := ""
var vulnerable := false
var down_plane := "pitch"
var down_contact := {}
var down_x := 0.0
var roll_end_x := 0.0
var down_depth := 0.0
var wake_tick := -KNOCKDOWN_TICKS
var recovered_empty_handed := false

func perch_caption() -> String:
	return "Alloy watches from his perch"

func beat(id: String, name: String) -> int:
	var t := 0
	for i in data.frame_order.find(name):
		t += int(data.actions[id].keys[i].preview_ticks)
	return t

func set_phase(value: String) -> void:
	phase = value
	phase_start = clock

func smoke(plane: String, x: float, style: String, direction: int, y := -60.0) -> void:
	clouds.append({"seat":seat, "plane":plane, "x":x, "y":y, "kind":style, "direction":direction, "start":clock})

func available_for_throw() -> bool:
	return phase == "perch" and pending.is_empty() and instruction.state.is_empty()

func join_throw() -> bool:
	if not available_for_throw(): return false
	# Finish a cosmetic perch hop before showing his windup on the ledge.
	if hop_to >= 0 and clock-hop_start in range(DEPART,9):
		seat = hop_to
		smoke("seat",0,"in",face)
	hop_to = -1
	candidate = -1
	dwell = 0
	pose = "glance"
	set_phase("throw_ready")
	return true

func depart_throw() -> void:
	if phase == "throw_ready":
		smoke("seat",0,"out",face)
		set_phase("throw_assist")

func end_throw() -> void:
	if phase not in ["throw_ready","throw_assist"]: return
	seat = preferred_seat()
	pose = "rest"
	face = hearth_face
	smoke("seat",0,"in",face)
	set_phase("perch")

func pack_position() -> Vector2:
	return Vector2(hearth_x, 0) + signed_vector(PACK - Vector2(HEARTH_X, 0) + rack_offset, hearth_face)

func use_this(id: String, opponent_x: float, result := "hit") -> bool:
	if not instruction.state.is_empty() or not data.actions.has(id) or not pending.is_empty():
		return false
	var chain := phase == "action" and calls == 1 and confirmed
	var field_call := recovered_empty_handed and phase in ["choose", "approach", "pickup"]
	if phase != "perch" and not chain and not field_call:
		return false
	var piece := rack.issue(id)
	if piece == null:
		return false
	var towards := 1 if opponent_x >= hearth_x else -1
	var side := towards if id == "daggers" else -towards
	var aim := ax if chain else opponent_x + side * TARGET_GAP
	var direction := face if chain else -side
	pending = {"piece":piece, "age_zero":clock, "x":aim, "face":direction,
		"chain":chain, "field_call":field_call, "result":result, "throw_face":towards, "origin":hearth_x, "pack":pack_position()}
	if seat < 0 or field_id != seat_area: track_perch()
	var vanishing := hop_to >= 0 and clock-hop_start >= DEPART and clock-hop_start < 8
	pending.hide_departure = vanishing
	hop_to = -1
	candidate = -1
	dwell = 0
	var departure := "rear" if field_call else ("pitch" if chain else "seat")
	if not vanishing: smoke(departure, ax, "out", face)
	recovered_empty_handed = false
	pick = null
	vulnerable = false
	calls += 1
	last_throw = clock
	confirmed = false
	set_phase("action")
	caption = "Hearth chains %s at Alloy’s position" % id.capitalize() if chain else "Hearth calls %s" % id.capitalize()
	return true

# Contact resolves against the frame just presented. Replace it on impact so
# weapons, the knockdown and the four-second clock all change on the same tick.
func confirm_opponent_hit(sample: Dictionary) -> bool:
	if not vulnerable or not sample.vulnerable:
		return false
	vulnerable = false
	down_plane = sample.plane
	down_x = ax
	down_depth = sample.depth
	# Keep a corner fall at its original mark. Room for the retreat can shorten,
	# but the body never jumps to a new starting point or rolls past the stage.
	var space := maxf(0, down_x - 25.0 if face > 0 else 975.0 - down_x)
	roll_end_x = down_x - face * minf(ROLL_DISTANCE, space)
	down_contact = sample.contact
	instruction.cancel(self,sample)
	release_load(sample)
	confirmed = false
	outcome = "punished"
	calls = 0
	deliveries = 0
	caption = "Alloy is knocked down"
	set_phase("knockdown")
	phase_start = clock - 1
	sample.merge({"down_age":0, "vulnerable":false, "attack":"", "intercept":"",
		"art_offset":Vector2.ZERO, "throw":{}, "held_items":[], "carried":"",
		"lifting":-1, "props":loose(rack), "caption":caption}, true)
	return true

# A post-round acting cue can also call Alloy away from an unfinished delivery.
# Leave every piece where it came free; only a genuine rack handoff refills it.
func release_load(sample: Dictionary) -> void:
	if not pending.is_empty():
		var flying := airborne_throw(pending, clampi(clock-1-int(pending.age_zero), 0, FLIGHT))
		plant(rack, pending.piece, flying.grip.x, flying.point, flying.facing, flying.angle, true)
		pending.piece.release_scale = flying.size
	var carry_index := 0
	for p in rack.pieces:
		if p.state == Rack.State.HELD:
			discard_held(p)
		elif p.state == Rack.State.CARRIED:
			var contact: Dictionary = sample.contact
			var view := return_projection({"x":ax, "depth":1.0, "contact":contact},
				Vector2.ZERO, 1.0, Vector2(0, REAR_Y))
			var grip: Vector2 = view.at + hand(pose, face)*float(view.units)
			var angle := carry_angle + carry_index * 0.24
			var tip := grip + grip_to_tip(p.kind, angle, face) * float(view.units)
			plant(rack, p, grip.x, tip, face, angle, true)
			p.release_scale = view.units
			p.rear_parallax = 1.0-float(contact.get("weight", 0))
			carry_index += 1
	pending.clear()
	active = null
	pick = null
	sample.props = loose(rack)
	sample.throw = {}
	sample.held_items = []

# Measure the orientation of the photographed implement from its grip to its
# point in the actual cel. The separate in-flight sprite finishes on that grip.
func socket(id: String, key_name: String, direction: int) -> Dictionary:
	var n: int = data.frame_order.find(key_name)
	var cel: Dictionary = data.actions[id].keys[n]
	var item: Dictionary = data.weapons[id]
	var grip := xy(item[key_name+"_grip"])
	var tip := xy(item[key_name+"_tip"])
	var offset := (tip - grip) / float(cel.pixels_per_world_unit)
	var reference := grip_to_tip(id, 0, 1)
	return {"hand":signed_vector((grip-xy(cel.pivot)) / float(cel.pixels_per_world_unit), direction),
		"angle":reference.angle_to(offset), "size":offset.length()/reference.length()}

func airborne_throw(call: Dictionary, age: int) -> Dictionary:
	var start := Vector2(call.origin,0) + signed_vector(RELEASE_HAND,call.throw_face)
	if call.has("air_hand"): start = call.air_hand
	elif age < THROW_RELEASE: start = Vector2(call.pack).lerp(start,float(age)/THROW_RELEASE)
	var t := clampf(float(age-THROW_RELEASE)/(FLIGHT-THROW_RELEASE),0,1)
	return spinning_throw(call.piece.kind,call.face,call.throw_face,start,call.x,t,68)

## Both throws arrive with the same registered grip, blade angle and size as the catch cel.
func spinning_throw(id: String, direction: int, throw_face: int, start: Vector2, target: float, t: float, height: float) -> Dictionary:
	var end := socket(id, "catch", direction)
	var finish := Vector2(target,0) + Vector2(end.hand)
	var item: Dictionary = data.weapons[id]
	var balance := (xy(item.balance) - xy(item.grip)) / float(item.pixels_per_world_unit) * float(end.size)
	var rotation_progress := t + 0.62 * sin(TAU * t) / TAU
	var turns := 2 if id == "daggers" else 1
	var spin: float = (TAU * turns + PI * 0.65) * throw_face * direction
	var release_angle: float = end.angle - spin
	var angle: float = release_angle + rotation_progress * spin
	var start_center := start + signed_vector(balance.rotated(release_angle), direction)
	var end_center := finish + signed_vector(balance.rotated(end.angle), direction)
	var center := start_center.lerp(end_center, t) + Vector2.UP * (4.0*t*(1.0-t)*height)
	var grip := center - signed_vector(balance.rotated(angle),direction)
	var point := grip + grip_to_tip(id,angle,direction)*float(end.size)
	return {"id":id,"point":point,"grip":grip,"center":center,"facing":direction,"angle":angle,"size":end.size,"planted":false}

# Drop from the visible wrist even if a punish or a late chain interrupts a
# follow-through. The head, wrist and facing all come from the displayed cel.
func discard_held(piece: Rack.Piece) -> void:
	if last_held.get("piece") != piece:
		drop(rack,piece,Vector2(ax,0),face)
		return
	plant(rack,piece,ax,last_held.tip,last_held.face,last_held.angle)
	piece.release_scale = last_held.scale

func remember_grip(id: String, frame: Dictionary, offset: Vector2) -> void:
	var cel := strike_key(id,data.actions[id],frame)
	if not cel.has("held_tip"): return
	var tip := strike_offset(id,frame) + xy(cel.held_tip) - Vector2.DOWN*float(cel.get("travel_up",0))*float(frame.phase)
	var grip := strike_offset(id,frame) + xy(cel.held_grip) - Vector2.DOWN*float(cel.get("travel_up",0))*float(frame.phase)
	var reference := grip_to_tip(id,0,1)
	last_held = {"piece":active,"face":face,"tip":Vector2(ax,0)+offset+signed_vector(tip,face),
		"angle":reference.angle_to(tip-grip),"scale":(tip-grip).length()/reference.length()}

func drop_on_chain() -> void:
	if active == null or active.state != Rack.State.HELD:
		return
	discard_held(active)

func recall_for_super(sample: Dictionary) -> void:
	# Even a punished Alloy answers. Unstocked steel keeps its actual location.
	instruction.cancel(self,sample)
	sample.instruction_bag = {}
	sample.vault = {}
	sample.instruction_throw = -1
	smoke(sample.get("plane","seat"), ax, "out", face)
	release_load(sample)
	vulnerable = false
	confirmed = false
	calls = 0
	deliveries = 0
	recovered_empty_handed = false
	pushed = false
	outcome = ""
	hop_to = -1
	set_phase("super")
	sample.merge({"plane":"hidden","down_age":-1,"vulnerable":false,"cast":false,"attack":"","entry":"","strike":{}},true)

func finish_super(at: float) -> void:
	if phase != "super": return
	ax = clampf(at,25,975)
	pose = "lift"
	recovered_empty_handed = true
	smoke("rear",ax,"trail",face)
	start_pickup()

func shadow_return() -> bool:
	return deliveries == 0 and outcome == "hit"

func head_home() -> void:
	face = -1 if pack_position().x < ax else 1
	if shadow_return():
		smoke("rear", ax, "trail", face)
	caption = "Alloy carries the weapon back to Hearth"
	set_phase("return")

func start_pickup() -> void:
	pick = rack.next_pickup()
	if pick == null:
		if rack.ready_to_deliver():
			head_home()
			return
		if rack.pieces.any(func(p: Rack.Piece) -> bool: return p.state != Rack.State.STOCKED):
			set_phase("choose")
			return
		smoke("rear", ax, "out", face)
		caption = "Alloy returns to his perch"
		set_phase("reseat")
		return
	face = -1 if pick.anchor.x < ax else 1
	pick_pose = "reach" if pick.kind == &"daggers" else "lift"
	pickup_started = clock
	dest = world_grip(pick).x - hand(pick_pose, face).x
	set_phase("approach")
	caption = "Alloy collects the %s" % String(pick.kind).to_lower()

func retrieve() -> void:
	var age := clock-phase_start
	match phase:
		"withdraw":
			pose = RUN[(age / 4) % RUN.size()]
			if age >= WITHDRAW_TICKS:
				start_pickup()
		"choose":
			start_pickup()
		"approach":
			ax = move_toward(ax, dest, 7)
			pose = RUN[(age / 4) % RUN.size()]
			if is_equal_approx(ax, dest):
				pose = pick_pose
				set_phase("pickup")
		"pickup":
			pose = pick_pose
			if age >= 11:
				var wrist := Vector2(ax, 0) + hand(pose, face)
				var anchor := Vector2(pick.anchor.x+wrist.x-world_grip(pick).x, pick.anchor.y)
				if rack.collect(pick, field_id, anchor):
					recovered_empty_handed = false
					carry_angle = data.weapons[pick.kind].plant_angle
					set_phase("pull")
		"pull":
			pose = pick_pose if age < 6 else "lift"
			carry_angle = lerpf(data.weapons[pick.kind].plant_angle, -2.14, clampf(age/12.0, 0, 1))
			if age >= 13:
				if rack.ready_to_deliver():
					head_home()
				else:
					set_phase("choose")
		"return":
			var home := pack_position().x - hand("rack", hearth_face).x
			ax = move_toward(ax, home, 15 if shadow_return() else 6.4)
			pose = RUN[(age / 4) % RUN.size()]
			if is_equal_approx(ax, home):
				face = hearth_face
				pose = "rack"
				caption = "Alloy fits the weapon into Hearth’s rack"
				set_phase("offer")
		"offer":
			face = hearth_face
			ax = pack_position().x - hand("rack", hearth_face).x
			pose = "rack"
			carry_angle = lerpf(-1.40, -0.16, minf(1.0, age/10.0))
			if age >= RACK_FRAME and rack.ready_to_deliver():
				var view := return_projection({"x":ax, "depth":1.0, "contact":return_contact(clock)}, Vector2.ZERO, 1.0, Vector2(0,REAR_Y))
				var wrist: Vector2 = view.at + hand("rack", face) * float(view.units)
				if rack.deliver(field_id, wrist, field_id, pack_position()):
					deliveries += 1
					caption = "Hearth’s rack is full" if rack.next_pickup() == null else "The earlier weapon is still planted"
			if age >= 31:
				set_phase("choose")

# A rear-lane pose reaches forward to the actual planted grip or pack socket.
# Blend into the contact so the weapon can switch owners on the same pixel.
func return_contact(at_tick: int) -> Dictionary:
	var age := at_tick-phase_start
	if phase in ["approach", "pickup", "pull"]:
		var w := (1.0 - smoothstep(0, 45, absf(ax-dest))) * smoothstep(0, 7, at_tick-pickup_started)
		if phase == "pull":
			w *= 1.0 - smoothstep(0, 13, age)
		return {"x":dest, "target":world_grip(pick), "offset":hand(pick_pose, face), "weight":w}
	if phase in ["return", "offer"]:
		var home := pack_position().x - hand("rack", hearth_face).x
		var w := 1.0 - smoothstep(0, 45, absf(ax-home))
		if phase == "offer":
			w *= 1.0 - smoothstep(RACK_FRAME, 29, age)
		return {"x":home, "target":pack_position(), "offset":hand("rack", hearth_face), "weight":w}
	return {}

func strike_overlap(id: String, hurt: Array[Rect2]) -> Rect2:
	for local: Rect2 in STRIKES[id].arc:
		var strike := Rect2(Vector2(ax, 0) + signed_vector(local.position, face), signed_vector(local.size, face)).abs()
		for body in hurt:
			var overlap := strike.intersection(body)
			if overlap.has_area(): return overlap
	return Rect2()

func send_opponent(id: String) -> void:
	pushed = id == "broadsword"
	if not pushed: return
	from_x = foe_x
	var distance := 72.0
	if (hearth_x - foe_x) * face > 0:
		# Brake outside Hearth’s blade gap. A point-blank target never moves
		# away from Hearth to manufacture a pickup.
		distance = clampf(absf(hearth_x - foe_x) - 142.0, 0, distance)
	to_x = clampf(foe_x + face * distance, 25, 975)

func next_frame(hurt: Array[Rect2] = [], high_guard := false, low_guard := false) -> Dictionary:
	track_perch()
	rack.step()
	vulnerable = false
	var attack := ""
	var frame := {}
	var plane := "pitch"
	var throw_prop := {}
	var contact_event := {}
	var entry := ""
	var art_offset := Vector2.ZERO
	var vault := {}
	if phase == "instruction":
		var cue := instruction.step(self)
		plane = cue.plane
		entry = cue.entry
		contact_event = cue.event
		throw_prop = cue.throw
		vault = cue.vault
		vulnerable = not entry.is_empty() and phase == "instruction"
	if phase == "perch":
		plane = "seat"
		var idle_tick := posmod(clock + (53 if bank == 1 else 0), 144)
		if idle_tick >= 43 and idle_tick < 63:
			pose = "glance"
		elif idle_tick >= 35 and idle_tick < 71:
			pose = "swing_foot"
		else:
			pose = "rest"
		if hop_to >= 0:
			var hop_age := clock-hop_start
			if hop_age < DEPART:
				pose = "prime" if hop_age == 0 else "release"
			elif hop_age < 9:
				plane = "hidden"
			else:
				pose = "glance" if hop_age < 15 else "rest"
	elif phase == "action":
		if not pending.is_empty():
			var age := clock-int(pending.age_zero)
			if age == DEPART and pending.chain:
				drop_on_chain()
				active = null
			if age == FLIGHT-REVEAL-1:
				smoke("pitch", pending.x, "in", pending.face)
			if age == FLIGHT:
				if not rack.catch_weapon(pending.piece):
					push_error("Alloy could not receive the outbound weapon")
				active = pending.piece
				strike_start = clock
				outcome = pending.result
				resolved = false
				pending = {}
			else:
				throw_prop = airborne_throw(pending, age)
				if age < DEPART and pending.field_call:
					plane = "rear"
					pose = "lift"
				elif age < DEPART and not pending.chain:
					plane = "hidden" if pending.hide_departure else "seat"
					pose = "prime" if age == 0 else "release"
				elif age >= DEPART and age < FLIGHT-REVEAL:
					plane = "hidden"
				elif age >= FLIGHT-REVEAL:
					plane = "pitch"
					entry = String(pending.piece.kind)
					var remaining := FLIGHT-age
					art_offset = Vector2(-2.0*remaining*int(pending.throw_face), -0.8*remaining)
				if age >= FLIGHT-REVEAL:
					ax = pending.x
					face = pending.face
		if active != null:
			var id := String(active.kind)
			var age := clock-strike_start
			attack = id
			frame = exposure(id, age)
			if plane == "pitch" and active.state == Rack.State.HELD:
				remember_grip(id,frame,art_offset)
			if frame.index == data.frame_order.find("contact") and not resolved:
				var overlap := strike_overlap(id, hurt)
				if outcome == "live" and overlap.has_area():
					outcome = "block" if high_guard or (low_guard and id != "hatchet") else "hit"
				if outcome != "live":
					resolved = true
					confirmed = outcome in ["hit", "block"]
					if confirmed:
						contact_event = {"weapon":id, "result":outcome, "point":overlap.get_center()}
						if instruction.state == "strike": instruction.mark_event(contact_event)
					if outcome == "hit":
						contact_at = clock
						send_opponent(id)
						caption = "Broadsword sends the opponent toward Hearth" if pushed and (hearth_x-from_x)*face > 0 else "%s connects" % id.capitalize()
					elif outcome == "block":
						caption = "The opponent blocks %s" % id.capitalize()
					else:
						caption = "%s misses" % id.capitalize()
			elif not resolved and age >= beat(id, "follow"):
				resolved = true
				outcome = "whiff"
				caption = "%s misses" % id.capitalize()
			var release := release_tick(id)
			var programmed := instruction.state == "strike"
			var last := programmed and instruction.index == instruction.program.size()-1
			if age == release and active.state == Rack.State.HELD:
				if last and outcome == "hit":
					instruction.start_vault(self)
					attack = ""
					vault = instruction.vault_frame(self,0)
				else:
					discard_held(active)
			if programmed and instruction.state == "strike":
				var recovery := 2 if not last and outcome == "hit" else int(STRIKES[id].recovery)
				var end := release + recovery
				if age >= end: instruction.next_slot(self)
			elif not programmed and pending.is_empty() and age >= release + int(STRIKES[id].recovery):
				active = null
				confirmed = false
				pose = "lift"
				set_phase("withdraw")
				caption = "Alloy steps back behind the fighters"
		if plane == "pitch" and phase == "action":
			vulnerable = not entry.is_empty() or (active != null and
				(outcome != "hit" or not resolved))
	elif phase == "throw_ready":
		plane = "seat"
	elif phase in ["super","throw_assist"]:
		plane = "hidden"
	elif phase == "knockdown":
		var roll_age := clock-phase_start-ROLL_START
		plane = down_plane
		if roll_age >= 0:
			ax = lerpf(down_x, roll_end_x, smoothstep(2, 28, roll_age))
			if roll_age >= 5: plane = "rear"
		if clock-phase_start >= KNOCKDOWN_TICKS:
			plane = "rear"
			pose = "run_a"
			recovered_empty_handed = true
			wake_tick = clock
			start_pickup()
	elif phase != "instruction":
		retrieve()
		plane = "rear"
		vulnerable = phase in ["return", "offer"] and not shadow_return() and rack.ready_to_deliver()
		if phase == "reseat":
			var age := clock - phase_start
			if age >= DEPART:
				plane = "hidden"
			if age == 10:
				smoke("seat", 0, "in", 1)
			if age >= 11:
				plane = "seat"
				pose = "glance" if age < 17 else ("swing_foot" if age < 22 else "rest")
			if age >= 24:
				calls = 0
				deliveries = 0
				set_phase("perch")
				caption = perch_caption()
	if pushed:
		foe_x = lerpf(from_x, to_x, clampf((clock-contact_at)/10.0, 0, 1))
		if clock - contact_at >= 10: pushed = false
	var carried: Array[String] = []
	var lifting := -1
	for p in rack.pieces:
		if p.state == Rack.State.CARRIED:
			if phase == "pull" and p == pick:
				lifting = carried.size()
			carried.append(String(p.kind))
	var smoke_now: Array[Dictionary] = []
	while not clouds.is_empty() and clock-int(clouds.front().start) >= 16:
		clouds.pop_front()
	for p: Dictionary in clouds:
		var fx := p.duplicate()
		fx.age = clock-int(p.start)
		smoke_now.append(fx)
	var stock := {}
	for id: String in data.weapons:
		stock[id] = rack.stock(id)
	var depth := smoothstep(0, WITHDRAW_TICKS, clock-phase_start) if phase == "withdraw" else 1.0
	var contact := return_contact(clock) if plane == "rear" else {}
	if phase == "knockdown":
		var roll_depth := REAR_ROLL_DEPTH if down_plane == "rear" else 1.0
		depth = lerpf(down_depth, roll_depth, smoothstep(5, 28, clock-phase_start-ROLL_START))
		contact = down_contact.duplicate()
		if not contact.is_empty():
			contact.weight *= 1.0 - smoothstep(0, 6, clock-phase_start)
	elif down_plane == "rear" and plane == "rear" and clock-wake_tick < WITHDRAW_TICKS:
		depth = lerpf(REAR_ROLL_DEPTH, depth, smoothstep(0, WITHDRAW_TICKS, clock-wake_tick))
	var s := {"seat":seat, "x":ax, "face":face, "pose":pose, "plane":plane, "attack":attack, "frame":frame,
		"vulnerable":vulnerable, "down_age":clock-phase_start if phase == "knockdown" else -1,
		"depth":depth if plane == "rear" else 0.0, "contact":contact,
		"intercept":entry, "art_offset":art_offset, "props":loose(rack), "held_items":carried,
		"carried":carried.front() if not carried.is_empty() else "", "carry_angle":carry_angle, "throw":throw_prop,
		"lifting":lifting, "plant_face":pick.facing if lifting >= 0 else face,
		"stock":stock, "daggers":stock.daggers, "broadsword":stock.broadsword, "cast":clock-last_throw in range(1, 8),
		"instruction_bag":instruction.bag(clock), "vault":vault,
		"instruction_throw":2 if clock-instruction.launch_clock in range(0,6) else -1,
		"strike":contact_event, "caption":caption, "smoke":smoke_now, "foe_x":foe_x, "reaction":clock-contact_at if clock-contact_at < 20 else -1}
	clock += 1
	return s

func filming() -> Array[Dictionary]:
	# The recorded sequence uses the same input and clock as the live preview.
	var demo = get_script().new(data, field_id, bank)
	var frames: Array[Dictionary] = []
	var issued_second := false
	for t in 1000:
		if t == 76:
			demo.use_this("daggers", demo.foe_x)
		elif demo.confirmed and not issued_second:
			issued_second = demo.use_this("broadsword", demo.foe_x)
		frames.append(demo.next_frame())
		if issued_second and demo.phase == "perch" and t-demo.phase_start >= 42:
			break
	return frames

static func rear_offset(bounds: Vector2, camera: Dictionary) -> Vector2:
	var rows := ArenaStage.floor_rows(bounds, camera.center, camera.zoom)
	# Ground the runner a little behind the fighters on the same projected floor.
	return Vector2((rows.x-rows.y)*REAR_TRAVEL, REAR_Y*bounds.x*float(camera.zoom)/1000.0)

static func return_projection(s: Dictionary, zero: Vector2, units: float, lane: Vector2) -> Dictionary:
	var scale := lerpf(1.0, REAR_SCALE, s.depth) * units
	var shift := lane * float(s.depth)
	var at := zero + Vector2(s.x, 0)*units + shift
	var contact: Dictionary = s.contact
	if not contact.is_empty():
		var correction := (Vector2(contact.target)-Vector2(contact.x,0))*units - Vector2(contact.offset)*scale - shift
		at += correction * float(contact.weight)
	return {"at":at, "units":scale}

static func supports(area: int) -> Array:
	var plate := ArenaStage.plane_file(area,1).get_file().trim_suffix("-mid.webp")
	return standby.perches[plate]

func preferred_seat() -> int:
	var mid := (hearth_x + foe_x) * .5
	var aim := mid + 74.0 * hearth_face if bank < 0 else lerpf(mid, hearth_x, .7)
	var camera := ArenaStage.camera({"players":[{"x":hearth_x*100},{"x":foe_x*100}]}, PERCH_BOUNDS,false,250)
	var screen_x := PERCH_BOUNDS.x * (.5 + (aim/1000.0-float(camera.center))*float(camera.zoom))
	var rect := ArenaStage.layer_rect(PERCH_BOUNDS,ArenaStage.PLATE_SIZE,ArenaStage.DEPTHS[1],camera.center,camera.zoom,camera.get("lift",0.0))
	var target := (clampf(screen_x,190,PERCH_BOUNDS.x-190)-rect.position.x)*ArenaStage.PLATE_SIZE.x/rect.size.x
	# The stands pan more slowly than the foreground. Use pitch position as
	# well as camera framing so a fight travelling along a rail passes seats.
	var world_target := lerpf(130,1406,clampf(aim/1000.0,0,1))
	target = lerpf(target,world_target,.72)
	var pins := supports(field_id)
	var best := -1
	var cost := INF
	for i in range(maxi(bank,0),pins.size(),2 if bank >= 0 else 1):
		var miss := absf(float(pins[i][0])-target) - (58.0 if i == seat else 0.0)
		var screen_seat := rect.position.x+float(pins[i][0])*rect.size.x/ArenaStage.PLATE_SIZE.x
		miss += 2.0*absf(screen_seat-clampf(screen_seat,95,PERCH_BOUNDS.x-95))
		if miss < cost:
			best = i
			cost = miss
	return best

func track_perch() -> void:
	if field_id != seat_area:
		seat_area = field_id
		seat = -1
		seat = preferred_seat()
		hop_to = -1
		candidate = -1
		dwell = 0
		clouds = clouds.filter(func(c: Dictionary) -> bool: return c.plane != "seat")
		return
	if hop_to >= 0:
		var hop_age := clock-hop_start
		if hop_age == 8:
			seat = hop_to
			smoke("seat",0,"in",face)
		if hop_age >= 17: hop_to = -1
		return
	if phase != "perch":
		if phase == "reseat" and clock-phase_start <= 1: seat = preferred_seat()
		return
	var wanted := preferred_seat()
	if candidate != wanted:
		candidate = wanted
		dwell = 0
	if seat == wanted: return
	dwell += 1
	if dwell >= PERCH_WAIT:
		hop_to = wanted
		hop_start = clock
		smoke("seat",0,"out",face)
		dwell = 0

static func perch_projection(config: Dictionary, area: int, bounds: Vector2, camera: Dictionary, slot := 0) -> Dictionary:
	var plate := ArenaStage.plane_file(area,int(config.layer)).get_file().trim_suffix("-mid.webp")
	var pins: Array = config.perches[plate]
	var rect := ArenaStage.layer_rect(bounds,ArenaStage.PLATE_SIZE,ArenaStage.DEPTHS[int(config.layer)],camera.center,camera.zoom,camera.get("lift",0.0))
	var scale := rect.size.x/ArenaStage.PLATE_SIZE.x
	var offsets := PackedVector2Array()
	for pin: Array in pins: offsets.append(xy(pin)*scale)
	return {"at":rect.position+offsets[slot], "offsets":offsets, "slot":slot,
		"units":scale*float(config.units_per_plate_pixel), "face":int(pins[slot][2])}

# A rollback checkpoint stores indices into this owner's fixed loadout. In
# particular, the two dagger pieces can have different positions and ages.
const ASSIST_FIELDS := [
	"field_id", "bank", "seat", "candidate", "dwell", "hop_to", "hop_start", "seat_area",
	"clock", "phase", "phase_start", "hearth_x", "hearth_face", "rack_offset", "ax", "face",
	"foe_x", "calls", "strike_start", "outcome", "confirmed", "resolved", "last_throw",
	"contact_at", "pushed", "from_x", "to_x", "clouds", "pose", "pick_pose", "pickup_started",
	"dest", "carry_angle", "deliveries", "caption", "vulnerable", "down_plane", "down_contact",
	"down_x", "roll_end_x", "down_depth", "wake_tick", "recovered_empty_handed"
]
const PIECE_FIELDS := ["state","serial","area","facing","release","release_angle","release_scale",
	"rear_parallax","anchor","fall_ticks","age"]
const PROGRAM_FIELDS := ["state","program","index","since","bag_from","bag_to","bag_face",
	"bag_empty_at","launch_clock","side","vault_from","vault_to"]

static func checkpoint_fields(source: Object, fields: Array) -> Dictionary:
	var values := {}
	for field in fields:
		values[field] = source.get(field)
	return values.duplicate(true)

func saved_grip(grip: Dictionary) -> Dictionary:
	var values := grip.duplicate()
	if values.has("piece"): values.piece = rack.pieces.find(grip.piece)
	return values

func snapshot() -> Dictionary:
	var saved_pieces := []
	for piece in rack.pieces:
		saved_pieces.append(checkpoint_fields(piece, PIECE_FIELDS))
	var program_slots := []
	for piece in instruction.pieces_for_calls:
		program_slots.append(rack.pieces.find(piece))
	return {"assist":checkpoint_fields(self, ASSIST_FIELDS), "pieces":saved_pieces,
		"sequence":rack.sequence, "delivery":rack.delivery_order.duplicate(),
		"active":rack.pieces.find(active), "pick":rack.pieces.find(pick),
		"pending":saved_grip(pending), "held":saved_grip(last_held),
		"instruction":checkpoint_fields(instruction, PROGRAM_FIELDS), "slots":program_slots}

func restore_checkpoint(checkpoint: Dictionary) -> void:
	# Checkpoints are produced by snapshot() in this simulation version.
	var saved := checkpoint.duplicate(true)
	for field in saved.assist: set(field,saved.assist[field])
	rack.sequence = saved.sequence
	rack.delivery_order.assign(saved.delivery)
	for i in rack.pieces.size():
		for field in saved.pieces[i]: rack.pieces[i].set(field,saved.pieces[i][field])
	active = null if saved.active < 0 else rack.pieces[saved.active]
	pick = null if saved.pick < 0 else rack.pieces[saved.pick]
	pending = saved.pending
	last_held = saved.held
	for grip: Dictionary in [pending,last_held]:
		if grip.has("piece"): grip.piece = rack.pieces[grip.piece]
	for field in saved.instruction: instruction.set(field,saved.instruction[field])
	instruction.pieces_for_calls.clear()
	for slot in saved.slots: instruction.pieces_for_calls.append(rack.pieces[slot])

static func hurtbox(view: Dictionary) -> Rect2:
	var foot := Vector2(float(view.x),0)
	var scale := 1.0
	if view.plane == "rear":
		var projection := return_projection(view,Vector2.ZERO,1.0,Vector2(0,REAR_Y))
		foot = projection.at
		scale = projection.units
	return Rect2(foot+Vector2(-22,-116)*scale,Vector2(44,105)*scale)
