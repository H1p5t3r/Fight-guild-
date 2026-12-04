extends RefCounted

const Study := preload("res://scripts/alloy_controller.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const DIRECTORY := "res://assets/fighters/hearth/"
var canvas: Control
var study: Study
var idle: Dictionary
var standby: Dictionary
var pair: Dictionary
var data: Dictionary
var atlases := {}
var acting: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_acting.json"))
var acting_sheets := {}

func acting_cel(clip: String, index: int, at: Vector2, units: float, face := 1, tint := Color.WHITE) -> void:
	if not acting_sheets.has(clip):
		acting_sheets[clip] = load(DIRECTORY + clip + ".webp")
	var key: Array = acting[clip][index]
	var region := Rect2(key[0], key[1], key[2], key[3])
	canvas.draw_set_transform(at, 0, Vector2(face, 1) * units / float(key[6]))
	canvas.draw_texture_rect_region(acting_sheets[clip], Rect2(-Vector2(key[4], key[5]), region.size), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)

func down_cel(s: Dictionary, at: Vector2, units: float, tint := Color.WHITE) -> void:
	var key := 0
	if s.down_age >= Study.KNOCKDOWN_TICKS - 10: key = 3
	elif s.down_age >= Study.KNOCKDOWN_TICKS - 24: key = 2
	elif s.down_age >= 6: key = 1
	acting_cel("alloy-down", key, at, units, s.face, tint)

func load_match_art() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hearth_pair.json"))
	data = config.motion
	standby = config.standby
	idle = config.idle
	pair = {"guard":{"hearth":config.guard}}
	register_frames(config)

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

func actor(key: Dictionary, origin: Vector2, units: float, facing := 1, phase := 0.0, color := Color.WHITE) -> void:
	var texture: AtlasTexture = atlases[key.atlas_id]
	var scale := units / float(key.pixels_per_world_unit)
	origin.y -= float(key.get("travel_up", 0)) * phase * units
	canvas.draw_set_transform(origin, 0, Vector2(facing, 1)*scale)
	canvas.draw_texture_rect(texture, Rect2(-Study.xy(key.pivot), texture.get_size()), false, color)
	canvas.draw_set_transform(Vector2.ZERO)


# Clip the rotated sprite against the actual floor. Preserve partial UVs so
# the tip penetrates the plank and the grip and exposed blade keep their shape.
func weapon(p: Dictionary, origin: Vector2, units: float, floor_y := INF, tint := Color.WHITE) -> void:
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
		canvas.draw_polygon(visible, PackedColorArray([tint]), mapped, texture.atlas)
	if p.planted:
		var foot := Vector2(anchor.x, floor_y)
		canvas.draw_line(foot - Vector2(5.5, -0.2)*units, foot + Vector2(4.2, -0.7)*units, Color("#392f2b"), maxf(1, units), true)
		canvas.draw_line(foot - Vector2(2.0, 0)*units, foot - Vector2(4.3, 2.8)*units, Color("#c59c73"), maxf(1, units*0.65), true)

func hearth_actor(s: Dictionary, at: Vector2, units: float) -> void:
	var stock: Dictionary = s.stock
	if not s.cast and stock.daggers == 2 and stock.scythe + stock.hatchet + stock.broadsword == 3:
		actor(pair.guard.hearth, at, units)
		return
	actor(idle.release if s.cast else idle.empty, at, units)
	draw_stock(stock, at, units)

func draw_stock(stock: Dictionary, at: Vector2, units: float, facing := 1) -> void:
	for id: String in idle.slots:
		var present: bool
		match id:
			"dagger_a": present = stock.daggers == 2
			"dagger_b": present = stock.daggers >= 1
			_: present = stock[id] != 0
		if present:
			actor(idle.slots[id], at, units, facing)

func smoke_cel(fx: Dictionary, seat: Dictionary, zero: Vector2, units: float, lane := Vector2.ZERO) -> void:
	var age: int = fx.age
	var depth := float(seat.units) if fx.plane == "seat" else units
	var anchor: Vector2 = seat.at + Vector2(0, -19)*depth if fx.plane == "seat" else zero+Vector2(fx.x, -60)*units
	if fx.plane == "rear":
		depth = units * Study.REAR_SCALE
		anchor = zero + Vector2(fx.x, 0)*units + lane + Vector2.UP*60.0*depth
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
		actor(data.perch[s.pose], pos, seat.units, seat.face, 0, tint)
	for fx: Dictionary in s.smoke:
		if fx.plane == "seat":
			smoke_cel(fx, seat, Vector2.ZERO, 0)

func show_alloy(s: Dictionary, at: Vector2, units: float) -> void:
	if s.plane != "pitch":
		return
	at += Vector2(s.art_offset)*units
	if s.down_age >= 0:
		down_cel(s, at, units)
	elif s.intercept != "":
		actor(data.intercept[s.intercept], at, units, s.face)
	elif s.attack != "":
		actor(data.actions[s.attack].keys[s.frame.index], at, units, s.face, s.frame.phase)

func shadow(at: Vector2, units: float) -> void:
	canvas.draw_set_transform(at, 0, Vector2(39, 3.7)*units)
	canvas.draw_circle(Vector2.ZERO, 1, Color("#191d275e"), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_retriever(s: Dictionary, zero: Vector2, units: float, lane: Vector2) -> void:
	var view := Study.return_projection(s, zero, units, lane)
	var scale: float = view.units
	var tint := Color.WHITE.lerp(Color(standby.ink), s.depth)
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
			"planted":false}, wrist, prop_scale, zero.y, tint)
	actor(data.retrieval[s.pose], view.at, scale, s.face, 0, tint)

func ground_actor(ground: Ground, stock: Dictionary, at: Vector2, units: float, facing := 1) -> void:
	var clip: String = ground.clip
	var page := "ground-" + clip
	if not acting_sheets.has(page):
		acting_sheets[page] = load(DIRECTORY + page + ".webp")
	var key: Dictionary = ground.frame()
	var region := Rect2(Study.xy(key.region), Vector2(key.region[2],key.region[3]))
	var scale := units / float(ground.cels[clip].units)
	canvas.draw_set_transform(at, 0, Vector2(facing, 1)*scale)
	canvas.draw_texture_rect_region(acting_sheets[page], Rect2(-Study.xy(key.pivot), region.size), region)
	canvas.draw_set_transform(Vector2.ZERO)
	# The eyelet on the original empty rack fixes all five inventory layers.
	var rack_offset := Study.xy(key.rack) - Vector2(-38, -112)
	draw_stock(stock, at + Study.signed_vector(rack_offset, facing)*units, units, facing)
