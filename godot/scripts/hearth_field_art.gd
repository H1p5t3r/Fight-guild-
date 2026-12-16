extends RefCounted

const Study := preload("res://scripts/alloy_controller.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const Capture := preload("res://scripts/hearth_capture.gd")
const Throw := preload("res://scripts/hearth_throw.gd")
const DIRECTORY := "res://assets/fighters/hearth/"
var canvas: Control
var study: Study
var idle: Dictionary
var standby: Dictionary
var data: Dictionary
var atlases := {}
# Tag the batch without changing the sprite's alpha, filter or UV registration.
enum Ink { BASE, EXPOSED, INVINCIBLE }
var ink_atlases: Array[Dictionary] = [{}, {}, {}]
var ink_markers := {}
var reactions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_reactions.json"))
var acting: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_acting.json"))
var izuna: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_izuna.json"))
var acting_sheets := {}
var acting_rack: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_acting_rack.json"))

static func palette(alternate := false) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = preload("res://assets/fighters/hearth/mirror.gdshader")
	result.set_shader_parameter("alternate_colors", alternate)
	return result

static func alloy_ink(vulnerable: bool) -> Ink:
	return Ink.EXPOSED if vulnerable else Ink.INVINCIBLE

func ink_texture(atlas: Texture2D, ink: Ink) -> Texture2D:
	if ink == Ink.BASE: return atlas
	var atlases_for_ink := ink_atlases[ink]
	if not atlases_for_ink.has(atlas):
		if not ink_markers.has(ink):
			var pixel := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			pixel.fill(Color.BLUE if ink == Ink.INVINCIBLE else Color.GREEN)
			ink_markers[ink] = ImageTexture.create_from_image(pixel)
		var tagged := CanvasTexture.new()
		tagged.diffuse_texture = atlas
		tagged.specular_texture = ink_markers[ink]
		atlases_for_ink[atlas] = tagged
	return atlases_for_ink[atlas]

func acting_cel(clip: String, index: int, at: Vector2, units: float, face := 1, tint := Color.WHITE, ink := Ink.BASE) -> void:
	if not acting_sheets.has(clip):
		acting_sheets[clip] = load(DIRECTORY + clip + ".webp")
	var key: Array = acting[clip][index]
	var region := Rect2(key[0], key[1], key[2], key[3])
	canvas.draw_set_transform(at, 0, Vector2(face, 1) * units / float(key[6]))
	canvas.draw_texture_rect_region(ink_texture(acting_sheets[clip], ink), Rect2(-Vector2(key[4], key[5]), region.size), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)

func stocked(stock: Dictionary, slot: String) -> bool:
	if slot == "dagger_a": return stock.daggers == 2
	if slot == "dagger_b": return stock.daggers >= 1
	return stock[slot] > 0

func result_actor(clip: String, index: int, at: Vector2, units: float, face: int, stock: Dictionary) -> void:
	acting_cel(clip,index,at,units,face)
	var slots: Dictionary = acting_rack.get(clip+str(index), {})
	if slots.is_empty(): return
	if not acting_sheets.has("acting-rack"):
		acting_sheets["acting-rack"] = load(DIRECTORY + "acting-rack.webp")
	var source_scale := float(acting[clip][index][6])
	canvas.draw_set_transform(at,0,Vector2(face,1)*units/source_scale)
	for slot: String in slots:
		if stocked(stock,slot):
			var item: Array = slots[slot]
			var rect := Rect2(item[0],item[1],item[2],item[3])
			canvas.draw_texture_rect_region(acting_sheets["acting-rack"],Rect2(Vector2(item[4],item[5]),rect.size),rect)
	canvas.draw_set_transform(Vector2.ZERO)

func down_cel(s: Dictionary, at: Vector2, units: float, tint := Color.WHITE) -> void:
	var age: int = s.down_age
	if age < Study.ROLL_START:
		# The palm catches his weight before his back settles onto the pitch.
		var fall := 0 if age < 4 else 2 if age < 8 else 1
		acting_cel("alloy-down",fall,at,units,s.face,tint,Ink.INVINCIBLE)
		return
	# Gather, tip across the shoulder, plant both palms, step under, push, exit.
	var roll_age := age - Study.ROLL_START
	var key := 0
	for next_key_at: int in [6, 10, 14, 19, 25]:
		if roll_age < next_key_at: break
		key += 1
	acting_cel("alloy-roll", key, at, units, s.face, tint, Ink.INVINCIBLE)

func load_match_art() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_pair.json"))
	data = config.motion
	standby = config.standby
	idle = config.idle
	register_frames(data)
	register_frames(idle.slots)

func register_frames(value: Variant) -> void:
	if value is Array:
		for entry: Variant in value: register_frames(entry)
	elif value is Dictionary:
		if value.has("region") and value.has("file"):
			var rect: Array = value.region
			var frame := AtlasTexture.new()
			frame.atlas = load(DIRECTORY + str(value.file))
			frame.region = Rect2(rect[0], rect[1], rect[2], rect[3])
			frame.filter_clip = true
			value.atlas_id = str(value.file) + str(rect)
			atlases[value.atlas_id] = frame
		else:
			for entry: Variant in value.values(): register_frames(entry)

func actor(key: Dictionary, origin: Vector2, units: float, facing := 1, phase := 0.0, color := Color.WHITE, ink := Ink.BASE, rotation := 0.0) -> void:
	var texture: AtlasTexture = atlases[key.atlas_id]
	var scale := units / float(key.pixels_per_world_unit)
	origin.y -= float(key.get("travel_up", 0)) * phase * units
	canvas.draw_set_transform(origin, rotation, Vector2(facing, 1)*scale)
	canvas.draw_texture_rect_region(ink_texture(texture.atlas, ink), Rect2(-Study.xy(key.pivot), texture.region.size), texture.region, color)
	canvas.draw_set_transform(Vector2.ZERO)


# Clip the rotated sprite against the actual floor. Preserve partial UVs so
# the tip penetrates the plank and the grip and exposed blade keep their shape.
func weapon(p: Dictionary, origin: Vector2, units: float, floor_y := INF, tint := Color.WHITE, ink := Ink.BASE) -> void:
	var key: Dictionary = data.weapons[p.id]
	var texture: AtlasTexture = atlases[key.atlas_id]
	var size := texture.region.size
	var anchor := origin + Vector2(p.point) * units
	var pivot := Study.xy(key.tip)
	var corners := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for pixel: Vector2 in corners:
		var offset := Study.signed_vector((pixel-pivot).rotated(p.angle), p.facing)
		points.append(anchor + offset * (units * float(p.get("size", 1))) / float(key.pixels_per_world_unit))
		uv.append((texture.region.position+pixel) / texture.atlas.get_size())
	var visible := PackedVector2Array()
	var mapped := PackedVector2Array()
	for j in points.size():
		var a := points[(j+3)%4]
		var b := points[j]
		var ua := uv[(j+3)%4]
		if (a.y < floor_y) != (b.y < floor_y):
			var t := (floor_y-a.y) / (b.y-a.y)
			visible.append(a.lerp(b, t))
			mapped.append(ua.lerp(uv[j], t))
		if b.y < floor_y:
			visible.append(b)
			mapped.append(uv[j])
	if visible.size() >= 3:
		canvas.draw_polygon(visible, PackedColorArray([tint]), mapped, ink_texture(texture.atlas, ink))
	if p.planted:
		var foot := Vector2(anchor.x, floor_y)
		canvas.draw_line(foot - Vector2(5.5, -0.2)*units, foot + Vector2(4.2, -0.7)*units, Color("#392f2b"), maxf(1, units), true)
		canvas.draw_line(foot - Vector2(2.0, 0)*units, foot - Vector2(4.3, 2.8)*units, Color("#c59c73"), maxf(1, units*0.65), true)

func airborne_weapon(prop: Dictionary, origin: Vector2, units: float) -> void:
	weapon(prop,origin,units)
	if prop.id != "daggers": return
	var tip := origin + Vector2(prop.point)*units
	var grip := origin + Vector2(prop.grip)*units
	var blade := tip - grip
	var edge := blade.orthogonal().normalized()*units
	canvas.draw_line(tip - blade*0.38 + edge,tip,Color("fff0bf"),1.2*units,true)

func hearth_actor(s: Dictionary, at: Vector2, units: float, facing := 1) -> void:
	var stock: Dictionary = s.stock
	acting_cel("stacked-polearm", 2 if s.cast else 1, at, units, facing)
	draw_stock(stock, at, units, facing)

func draw_stock(stock: Dictionary, at: Vector2, units: float, facing := 1, rotation := 0.0) -> void:
	for id: String in idle.slots:
		if stocked(stock,id):
			actor(idle.slots[id], at, units, facing, 0, Color.WHITE, Ink.BASE, rotation)

func smoke_cel(fx: Dictionary, seat: Dictionary, zero: Vector2, units: float, lane := Vector2.ZERO) -> void:
	var age: int = fx.age
	var depth := float(seat.units) if fx.plane == "seat" else units
	var anchor: Vector2 = seat.at + Vector2(0, -19)*depth if fx.plane == "seat" else zero+Vector2(fx.x,fx.get("y",-60))*units
	if fx.plane == "rear":
		depth = units * Study.REAR_SCALE
		anchor = zero + Vector2(fx.x, 0)*units + lane + Vector2.UP*60.0*depth
	if fx.plane == "seat" and fx.has("seat"):
		anchor += Vector2(seat.offsets[int(fx.seat)]) - Vector2(seat.offsets[int(seat.slot)])
	var cell: int
	var opacity: float
	match fx.kind:
		"in":
			cell = 1 if age == 0 else (2 if age < 5 else 3)
			opacity = 0.76 * clampf(1.0-float(age)/12.0, 0, 1)
		"trail":
			cell = 2 if age < 3 else 3
			opacity = 0.58 * clampf(1.0-float(age)/11.0, 0, 1)
		_:
			cell = 0 if age < 2 else (1 if age < 6 else (2 if age < 10 else 3))
			opacity = clampf((16-age)/7.0, 0, 1)
	if opacity > 0:
		var tint := Color.WHITE if fx.plane == "pitch" else Color(standby.ink)
		tint.a = opacity
		var expansion := 0.92 + minf(age, 11)*0.025
		actor(data.smoke[cell], anchor - Vector2.DOWN*maxi(age-5, 0)*depth, depth*expansion, int(fx.direction), 0, tint)

func show_perch(s: Dictionary, seat: Dictionary) -> void:
	var tint := Color(standby.ink)
	if s.plane == "seat":
		var pos: Vector2 = seat.at
		canvas.draw_set_transform(pos, 0, Vector2(16, 1.5)*float(seat.units))
		canvas.draw_circle(Vector2.ZERO, 1, Color("#19202656"), true, -1, true)
		canvas.draw_set_transform(Vector2.ZERO)
		actor(data.perch[s.pose], pos, seat.units, seat.face, 0, tint, alloy_ink(s.vulnerable))
	for fx: Dictionary in s.smoke:
		if fx.plane == "seat":
			smoke_cel(fx, seat, Vector2.ZERO, 0)

func strike_actor(id: String, frame: Dictionary, at: Vector2, units: float, face: int, ink := Ink.BASE) -> void:
	var action: Dictionary = data.actions[id]
	var cel := Study.strike_key(id,action,frame)
	actor(cel, at+Study.signed_vector(Study.strike_offset(id,frame),face)*units, units, face, frame.phase, Color.WHITE, ink)
	if id == "daggers" and frame.index == 0 and frame.tick == 0:
		var edge := at + Study.signed_vector(Study.xy(cel.held_tip),face)*units
		canvas.draw_line(edge-Vector2(4,0)*units,edge+Vector2(4,0)*units,Color("fff4cd"),1.5*units,true)
		canvas.draw_line(edge-Vector2(0,6)*units,edge+Vector2(0,6)*units,Color("fff4cd"),units,true)
	if frame.index == data.frame_order.find("contact") and frame.tick == 0:
		actor(action.smear, at, units, face, 0, Color.WHITE, ink)

func instruction_throw(index: int, stock: Dictionary, at: Vector2, units: float, face: int) -> void:
	var sheet: Dictionary = Study.Instruction.art.throw
	capture_cel(sheet,"instruction-throw",index,at,units,face)
	var rack_offset := Study.xy(sheet.frames[index].rack)-Vector2(-38,-112)
	draw_stock(stock,at+Study.signed_vector(rack_offset,face)*units,units,face)

func instruction_bag(s: Dictionary, zero: Vector2, units: float, grounded := false) -> void:
	var b: Dictionary = s.get("instruction_bag",{})
	if b.is_empty() or b.get("grounded",false) != grounded: return
	capture_cel(Study.Instruction.art.bag,"instruction-bag",b.cel,zero+Vector2(b.at)*units,units,b.face,b.angle,Ink.BASE,Color(1,1,1,b.alpha))

func vault_actor(v: Dictionary, zero: Vector2, units: float) -> void:
	var at := zero+Vector2(v.at)*units
	var steel: Dictionary = v.steel
	if v.holding:
		if v.age == Study.Instruction.DRIVE:
			var grip := zero+Vector2(v.grip)*units
			var axis := (Vector2(steel.point)-Vector2(v.grip))*units
			var hilt := grip-axis*.20
			var edge := grip+axis
			var trail := Vector2(v.face*13,-32)*units
			canvas.draw_colored_polygon(PackedVector2Array([hilt+trail*.58,hilt,edge,edge+trail]),Color("#73513a91"))
			canvas.draw_colored_polygon(PackedVector2Array([grip+trail*.50,grip,edge,edge+trail*.59]),Color("#e7d6b2a8"))
		weapon(steel,zero,units,zero.y,Color.WHITE,Ink.INVINCIBLE)
	capture_cel(Study.Instruction.art.vault,"instruction-vault",v.key,at,units,v.face,0,Ink.INVINCIBLE)

func show_alloy(s: Dictionary, at: Vector2, units: float) -> void:
	if s.plane != "pitch":
		return
	if not s.get("vault",{}).is_empty():
		vault_actor(s.vault,at-Vector2.RIGHT*float(s.x)*units,units)
		return
	at += Vector2(s.art_offset)*units
	if s.down_age >= 0:
		down_cel(s, at, units)
	elif s.intercept != "":
		actor(data.intercept[s.intercept], at, units, s.face, 0, Color.WHITE, alloy_ink(s.vulnerable))
	elif s.attack != "":
		strike_actor(s.attack, s.frame, at, units, s.face, alloy_ink(s.vulnerable))

# The landing stays on Alloy's plane. Its short dust streaks are composited
# over the boots so a captain crossing in front cannot hide the whole impact.
func landing_dust(s: Dictionary, zero: Vector2, units: float, lane: Vector2) -> void:
	var age := int(s.down_age) - 5
	if age < 0 or age >= 13: return
	var at := zero + Vector2.RIGHT*float(s.x)*units
	if s.plane == "rear":
		var view := Study.return_projection(s,zero,units,lane)
		at = view.at
		units = view.units
	var t := age / 13.0
	var advance := 1.0 - (1.0-t)*(1.0-t)
	for i in 4:
		var side := -1 if i % 2 == 0 else 1
		var spread := (9.0+float(i)*2.0+advance*(12.0+i*1.5))*side
		var lift := (3.0+i)*sin(t*PI)
		var start := at + Vector2(spread,-lift)*units
		canvas.draw_line(start,start+Vector2(side*(7.0-4*t),-1.4)*units,Color(0.89,0.78,0.60,0.80*(1.0-t)),maxf(1.0,1.8*units),true)

func shadow(at: Vector2, units: float) -> void:
	canvas.draw_set_transform(at, 0, Vector2(39, 3.7)*units)
	canvas.draw_circle(Vector2.ZERO, 1, Color("#191d275e"), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_retriever(s: Dictionary, zero: Vector2, units: float, lane: Vector2) -> void:
	var view := Study.return_projection(s, zero, units, lane)
	var scale: float = view.units
	var tint := Color.WHITE if s.vulnerable else Color.WHITE.lerp(Color(standby.ink), .40 * s.depth)
	shadow(view.at, scale)
	if s.down_age >= 0:
		down_cel(s, view.at, scale, tint)
		return
	for i in s.held_items.size():
		var id: String = s.held_items[i]
		var angle: float = s.carry_angle + i * 0.24
		var facing: int = s.face
		var prop_scale := scale
		if i == s.lifting:
			facing = s.plant_face
			prop_scale = lerpf(scale, units, s.contact.weight)
			angle = s.carry_angle
		var wrist: Vector2 = view.at + study.hand(s.pose, s.face)*scale
		weapon({"id":id, "point":study.grip_to_tip(id, angle, facing), "facing":facing, "angle":angle,
			"planted":false}, wrist, prop_scale, zero.y, tint, alloy_ink(s.vulnerable))
	actor(data.retrieval[s.pose], view.at, scale, s.face, 0, tint, alloy_ink(s.vulnerable))

func pole_sweep(g: Ground, at: Vector2, units: float, facing: int) -> void:
	if g.trace_from.is_empty(): return
	var end: Array = g.frame().polearm
	var root_travel := Vector2(g.trace_step, g.trace_y)
	var butt := Study.xy(g.trace_from[0]) - root_travel
	var tip := Study.xy(g.trace_from[1]) - root_travel
	var end_butt := Study.xy(end[0])
	var end_tip := Study.xy(end[1])
	var speed := maxf(tip.distance_to(end_tip),butt.distance_to(end_butt))
	if speed < 15.0: return
	var grip := butt.lerp(tip, .30)
	var end_grip := end_butt.lerp(end_tip, .30)
	var angle := (tip-butt).angle()
	var turn := angle_difference(angle,(end_tip-end_butt).angle())
	# Show only the last slice of travel. Fade into the solid edge; hands
	# and apron occlude the inner edge when the head passes behind her.
	var exposure := clampf(speed/180.0, .22, .55)
	var slices: Array[Transform2D] = []
	var grip_distance := .30 * butt.distance_to(tip)
	for i in 7:
		var t := 1.0-exposure + exposure*i/6.0
		var axis := Vector2.from_angle(angle + turn*t)
		if g.move == Ground.ENDER and g.tick == Ground.MOVES[Ground.ENDER].startup:
			# A horizontal rotation foreshortens in the side view at waist level.
			axis = Vector2(lerpf(cos(angle),cos(angle+turn),t),lerpf(sin(angle),sin(angle+turn),t)-.10*sin(PI*t))
		var origin := grip.lerp(end_grip,t) - axis*grip_distance
		slices.append(Transform2D(axis,Vector2(-axis.y,axis.x),origin))
	canvas.draw_set_transform(at,0,Vector2(facing,1)*units)
	for band: Array in g.cels.swing.smear_bands:
		var inner := Vector2(band[0],band[1])
		var outer := Vector2(band[2],band[3])
		var previous_a := Vector2.ZERO
		var previous_b := Vector2.ZERO
		for i in slices.size():
			var a := slices[i] * inner
			var b := slices[i] * outer
			if i:
				var ink: Color = band[4]
				ink.a = lerpf(.07,.43,i/6.0)
				if absf((previous_b-previous_a).cross(b-previous_a)) > .01:
					canvas.draw_colored_polygon(PackedVector2Array([previous_a,previous_b,b]),ink)
				if absf((b-previous_a).cross(a-previous_a)) > .01:
					canvas.draw_colored_polygon(PackedVector2Array([previous_a,b,a]),ink)
			previous_a = a
			previous_b = b
	canvas.draw_set_transform(Vector2.ZERO)

func capture_cel(sheet: Dictionary, page: String, index: int, at: Vector2, units: float, face: int, rotation := 0.0, ink := Ink.BASE, tint := Color.WHITE) -> void:
	if not acting_sheets.has(page): acting_sheets[page] = load(DIRECTORY + page + ".webp")
	var cel: Dictionary = sheet.frames[index]
	var region := Rect2(Study.xy(cel.region),Vector2(cel.region[2],cel.region[3]))
	var scale := units/float(sheet.units)
	canvas.draw_set_transform(at,rotation,Vector2(face,1)*scale)
	canvas.draw_texture_rect_region(ink_texture(acting_sheets[page],ink),Rect2(-Study.xy(cel.pivot),region.size),region,tint)
	canvas.draw_set_transform(Vector2.ZERO)

func super_partner(sequence: Capture, zero: Vector2, units: float) -> void:
	var at: Vector2 = zero+sequence.alloy_point()*units
	var beat: int = sequence.tick
	if beat in [18,32,46]:
		var along := Vector2(.99,-.08)
		if beat == 32: along = Vector2(-.62,-.78)
		if beat == 46: along = Vector2(.86,-.5)
		var normal := Vector2(-along.y,along.x)
		canvas.draw_set_transform(at,0,Vector2(sequence.side,1)*units)
		for band: Array in [[-2.5,Color("#392e34a0")],[0.0,Color("#795747af")],[2.0,Color("#a28f79aa")]]:
			var end := normal*float(band[0])-along*3
			canvas.draw_colored_polygon(PackedVector2Array([end-along*32-normal*2,end+normal*1.65,end-normal*1.65]),band[1])
		canvas.draw_set_transform(Vector2.ZERO)
	capture_cel(izuna,"izuna",sequence.alloy_pose(),at,units,sequence.side,sequence.alloy_rotation(),Ink.INVINCIBLE)

func throw_partner(motion: Throw, tick: int, zero: Vector2, units: float) -> void:
	var index := motion.alloy_cel(tick)
	if index < 0: return
	var sheet := motion.partner_sheet()
	var root := motion.alloy_root(tick)
	var page := "throw-alloy-back" if motion.back else "throw-alloy-forward"
	capture_cel(sheet,page,index,zero+root*units,units,motion.direction,0,Ink.INVINCIBLE)
	if tick not in [Throw.FIRST,Throw.LAST]: return
	var old: Dictionary = sheet.frames[motion.alloy_cel(tick-1)]
	var cel: Dictionary = sheet.frames[index]
	var previous := motion.alloy_root(tick-1)
	var knee := root+motion.local_point(cel.joint)
	var foot := root+motion.local_point(cel.tip)
	var old_knee := previous+motion.local_point(old.joint)
	var old_foot := previous+motion.local_point(old.tip)
	var edge := (foot-knee).normalized().orthogonal()
	canvas.draw_set_transform(zero,0,Vector2.ONE*units)
	# Cloth at the joint, leather on the wrap and steel at the boot. Trace
	# only the moving limb, then expose the same clean contact on tick +1.
	for band: Array in [[.08,2.7,Color("#46352f92")],[.54,2.3,Color("#82614b9b")],[.91,1.7,Color("#ac9f8eac")]]:
		var fraction: float = band[0]
		var end := knee.lerp(foot,fraction)
		var trail := (old_knee.lerp(old_foot,fraction)-end).limit_length(36)
		if absf(trail.cross(edge)) > .01:
			var span: Vector2 = edge*float(band[1])
			canvas.draw_colored_polygon(PackedVector2Array([end+trail,end+span,end-span]),band[2])
	canvas.draw_set_transform(Vector2.ZERO)

func air_wake(g: Ground, zero: Vector2, units: float) -> void:
	var body := g.body
	if body.dash_age < 0: return
	canvas.draw_set_transform(zero + body.dash_origin * units, 0, Vector2(body.dash_side, 1) * units * .65)
	DashEffects.draw_wake(canvas, body.dash_age, body.dash_pause)
	canvas.draw_set_transform(Vector2.ZERO)

func limb_smear(g: Ground, at: Vector2, units: float, face: int) -> void:
	var frame := g.frame()
	var limb: Array = frame.get("glove", frame.get("boot", []))
	if limb.is_empty() or g.tick != int(Ground.MOVES[g.move].startup): return
	var wrist := Study.xy(limb[0])
	var tip := Study.xy(limb[1])
	var glove := frame.has("glove")
	var trail := Vector2(-18, 2) if glove else Vector2(-23, -16)
	var colors := [Color("#51382980"),Color("#a770469d"),Color("#d8a372a6")] if glove else [
		Color("#44352c85"),Color("#76573b9d"),Color("#aaa39ca6")]
	canvas.draw_set_transform(at,0,Vector2(face,1)*units)
	for band: Array in [[0.0,-3.4,colors[0]],[.45,-1.4,colors[1]],[.85,1.1,colors[2]]]:
		var start := wrist + trail + Vector2(0, band[1])
		var end := wrist.lerp(tip,band[0])+Vector2(0,band[1])
		canvas.draw_colored_polygon(PackedVector2Array([start,end+Vector2(0,-1.6),end+Vector2(0,2)]),band[2])
	canvas.draw_set_transform(Vector2.ZERO)

func hit_reaction(ground: Ground, stun_left: int, stock: Dictionary, at: Vector2, units: float, facing: int) -> void:
	var clip := "hit-low" if ground.reaction_low else "hit-standing"
	var sheet: Dictionary = reactions[clip]
	registered_cel(clip,sheet,sheet.frames[ground.reaction_frame(stun_left)],stock,at,units,facing)

func ground_actor(ground: Ground, stock: Dictionary, at: Vector2, units: float, facing := 1) -> void:
	var in_front := ground.strike_number() > 0 or (ground.clip.begins_with("throw-") and not ground.trace_from.is_empty())
	if not in_front: pole_sweep(ground,at,units,facing)
	registered_cel(ground.clip,ground.cels[ground.clip],ground.frame(),stock,at,units,facing)
	if in_front:
		pole_sweep(ground,at,units,facing)
		limb_smear(ground,at,units,facing)

func registered_cel(clip: String, sheet: Dictionary, key: Dictionary, stock: Dictionary, at: Vector2, units: float, facing: int, rotation := 0.0) -> void:
	var page := "ground-" + clip
	if not acting_sheets.has(page):
		acting_sheets[page] = load(DIRECTORY + page + ".webp")
	var region := Rect2(Study.xy(key.region), Vector2(key.region[2],key.region[3]))
	var scale := units / float(sheet.units)
	canvas.draw_set_transform(at, rotation, Vector2(facing, 1)*scale)
	canvas.draw_texture_rect_region(acting_sheets[page], Rect2(-Study.xy(key.pivot), region.size), region)
	canvas.draw_set_transform(Vector2.ZERO)
	# The eyelet on the original empty rack fixes all five inventory layers.
	var rack_face := facing*int(key.get("rack_face",1))
	var rack_offset := Study.signed_vector(Study.xy(key.rack),facing)-Study.signed_vector(Study.RACK_EYE,rack_face)
	draw_stock(stock,at+rack_offset.rotated(rotation)*units,units,rack_face,rotation)

func throw_receiver(ground: Ground, stock: Dictionary, zero: Vector2, units: float, motion: Throw, tick: int) -> void:
	var at := zero+motion.victim(tick)*units
	if tick >= Throw.FLOOR_TICK-3:
		var landing_cel := 2 if tick < Throw.FLOOR_TICK+5 else 3
		result_actor("loss",landing_cel,at,units,-motion.direction,stock)
		return
	var sheet: Dictionary = ground.cels["throw-receiver"]
	if motion.at_grip(tick):
		var caught := 0 if tick < 27 else 1
		registered_cel("throw-receiver",sheet,sheet.frames[caught],stock,at,units,-motion.side)
		return
	var key := Throw.exposure(Throw.RECEIVER_FLIGHT,tick)
	var face := -motion.direction
	var rotation := motion.hearth_receiver_turn(tick)
	var pose: Dictionary = sheet.frames[key]
	var chest := Study.signed_vector(Study.xy(pose.chest),face)
	var pivot := zero+(motion.chest(tick)-chest.rotated(rotation))*units
	registered_cel("throw-receiver",sheet,pose,stock,pivot,units,face,rotation)
