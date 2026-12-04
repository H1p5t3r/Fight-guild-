extends SceneTree

const Study := preload("alloy-retrieval-study.gd")
const ART := "res://../art/characters/hearth-and-alloy"
const ORDER := ["daggers", "scythe", "hatchet", "broadsword"]
const LABELS := ["Catch", "Carry", "Takeoff", "Turn", "Contact", "Follow-through", "Land", "Discard"]
const CREAM := Color("#f1ede4")
const INK := Color("#25252a")
const ASH := Color("#5b5858")
const RUST := Color("#8e3738")
const VIDEO_SIZE := Vector2i(1280, 720)
const SHEET_SIZE := Vector2i(1736, 1164)
const STAGE_SIZE := Vector2i(1280, 460)
const STAGE_Y := 89
const LEAD := 18
const BETWEEN := 10
const REVIEW_OFFLINE_TICKS := 120

var data: Dictionary
var pair: Dictionary
var idle: Dictionary
var standby: Dictionary
var area := Study.AREA
var live := false
var live_sample := {}
var study: Study
var attacks := {}
var film: Array[Dictionary] = []
var atlases := {}
var sources := {}
var tick := 0
var chapter := 0
var first := 0
var once := false
var canvas: Control
var stage_texture: Texture2D
var camera: Dictionary
var enemy := Sprite2D.new()

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	var folder := ProjectSettings.globalize_path(ART).simplify_path()
	data = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("acrobatics/motion.json")))
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("poses.json")))
	pair = poses.sheets
	idle = poses.hearth_idle
	standby = poses.standby
	for key: Dictionary in idle.slots.values() + [idle.empty, idle.release]:
		register(key, key.file)
	for key: Dictionary in data.perch.values() + data.intercept.values() + data.smoke:
		register(key, "acrobatics/" + key.file)
	for id: String in ORDER:
		for key: Dictionary in data.actions[id].keys:
			register(key, "acrobatics/" + key.file)
		register(data.weapons[id], "acrobatics/" + data.weapons[id].file)
	for key: Dictionary in data.retrieval.values():
		register(key, "acrobatics/" + key.file)
	register(pair.guard.hearth, pair.guard.hearth.file)

	var args := OS.get_cmdline_user_args()
	var i := args.find("--area")
	if i >= 0 and args.size() > i + 1:
		area = clampi(args[i+1].to_int(), 0, ArenaStage.PITCHES.size()*CombatModel.AREAS_PER_PITCH-1)
	study = Study.new(data, area)
	for id: String in ORDER:
		attacks[id] = study.attack_samples(id)
	film = study.filming()
	if film.is_empty():
		quit(1)
		return
	i = args.find("--sheet")
	if i >= 0:
		if args.size() <= i + 1:
			push_error("Supply an output path after --sheet")
			quit(1)
			return
		var vp := SubViewport.new()
		vp.size = SHEET_SIZE
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		make_canvas(vp, SHEET_SIZE, draw_sheet)
		await process_frame
		await RenderingServer.frame_post_draw
		quit(vp.get_texture().get_image().save_webp(args[i + 1], true, 0.95))
		return

	# Cache the pitch through its normal native arena renderer. All loose weapons
	# and actors are subsequently projected against this same fixed world camera.
	var vp := SubViewport.new()
	vp.size = STAGE_SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var surface := Control.new()
	surface.size = STAGE_SIZE
	vp.add_child(surface)
	camera = ArenaStage.camera({"players":[{"x":36600}, {"x":62300}]}, STAGE_SIZE)
	surface.draw.connect(func(): ArenaStage.draw(surface, false, area, camera.center, camera.zoom, camera.lift))
	await process_frame
	await RenderingServer.frame_post_draw
	stage_texture = ImageTexture.create_from_image(vp.get_texture().get_image())
	vp.queue_free()

	once = args.has("--once")
	live = args.has("--live")
	first = ORDER.size() if live or args.has("--returns-only") else 0
	chapter = first
	root.content_scale_size = VIDEO_SIZE
	root.size = VIDEO_SIZE
	make_canvas(root, VIDEO_SIZE, draw_movie)
	if live:
		live_sample = study.next_frame()
		root.window_input.connect(live_input)
	physics_frame.connect(advance)

func _finalize() -> void:
	if is_instance_valid(enemy):
		enemy.free()

func register(key: Dictionary, file: String) -> void:
	var rect: Array = key.region
	var name := file + str(rect)
	key.atlas_id = name
	if atlases.has(name):
		return
	if not sources.has(file):
		var path := ProjectSettings.globalize_path(ART.path_join(file)).simplify_path()
		sources[file] = ImageTexture.create_from_image(Image.load_from_file(path))
	var frame := AtlasTexture.new()
	frame.atlas = sources[file]
	frame.region = Rect2(rect[0], rect[1], rect[2], rect[3])
	frame.filter_clip = true
	atlases[name] = frame

func make_canvas(parent: Viewport, extent: Vector2i, paint: Callable) -> void:
	canvas = Control.new()
	canvas.size = extent
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(canvas)
	canvas.draw.connect(paint)

func live_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var index := int(event.keycode) - KEY_1
		if index >= 0 and index < ORDER.size():
			study.use_this(ORDER[index], study.foe_x, "block" if event.shift_pressed else "hit")
		elif event.keycode == KEY_P:
			study.confirm_opponent_hit(REVIEW_OFFLINE_TICKS)

func advance() -> void:
	tick += 1
	if live:
		live_sample = study.next_frame()
		canvas.queue_redraw()
		return
	var length: int = film.size() if chapter == ORDER.size() else LEAD + 3 * attacks[ORDER[chapter]].size() + BETWEEN
	if tick >= length:
		tick = 0
		chapter += 1
		if chapter > ORDER.size():
			chapter = first
			if once:
				quit()
				return
	canvas.queue_redraw()

func words(value: String, pos: Vector2, font_size: int, color: Color, strong := false, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = GuildTheme.SEMIBOLD if strong else GuildTheme.REGULAR
	canvas.draw_string(font, pos, value, align, width, font_size, color)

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

func study_pose(id: String, sample: Dictionary, pin: Vector2, scale: float) -> void:
	actor(data.actions[id].keys[sample.index], pin, scale, 1, sample.phase)
	for p: Dictionary in sample.get("props", []):
		weapon(p, pin, scale, pin.y)

func thumbnail(id: String, i: int, pin: Vector2, units: float) -> void:
	if i == LABELS.size()-1:
		study_pose(id, attacks[id].back(), pin - Vector2(13, 0) * units if id == "scythe" else pin, units)
	else:
		actor(data.actions[id].keys[i], pin, units)

func draw_movie() -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, VIDEO_SIZE), CREAM)
	if chapter == ORDER.size():
		draw_return(live_sample if live else film[tick])
		return
	var id: String = ORDER[chapter]
	var samples: Array = attacks[id]
	var slow := tick >= LEAD + samples.size() + BETWEEN
	var elapsed := clampi((tick-LEAD-samples.size()-BETWEEN)/2 if slow else tick-LEAD, 0, samples.size()-1)
	var s: Dictionary = samples[elapsed]
	canvas.draw_rect(Rect2(0, 0, 362, 503), Color("#e4dbce"))
	words("PROJECT G   /   BLACKSMITHS GUILD", Vector2(39, 46), 22, RUST, true)
	words("Alloy", Vector2(36, 127), 77, INK, true)
	canvas.draw_line(Vector2(40, 154), Vector2(319, 154), Color("#b2a497"), 1)
	words(id.capitalize(), Vector2(38, 233), 57, INK, true)
	words(data.actions[id].motion, Vector2(40, 280), 31, RUST, true)
	words(data.actions[id].role, Vector2(40, 319), 26, ASH)
	words("Half speed" if slow else "Full speed", Vector2(40, 462), 25, ASH)
	canvas.draw_line(Vector2(388, 479), Vector2(1251, 479), Color("#b7ada2"), 1.3)
	study_pose(id, s, Vector2(810, 478), 2.43)
	canvas.draw_rect(Rect2(0, 503, 1280, 217), Color("#dbd7cd"))
	var cell := 1256.0 / LABELS.size()
	for i in LABELS.size():
		var x := 12 + i*cell
		if i == s.index:
			canvas.draw_rect(Rect2(x, 509, cell-3, 203), Color("#ede7df"))
			canvas.draw_rect(Rect2(x, 509, cell-3, 3), RUST)
		thumbnail(id, i, Vector2(x+cell*0.48, 670), 0.75)
		words(LABELS[i], Vector2(x, 701), 21, RUST if i == s.index else ASH, i == s.index, cell-3, HORIZONTAL_ALIGNMENT_CENTER)

func draw_sheet() -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, SHEET_SIZE), CREAM)
	words("PROJECT G   /   BLACKSMITHS GUILD", Vector2(46, 45), 23, RUST, true)
	words("Alloy in motion", Vector2(43, 111), 72, INK, true)
	words("Use This!   /   Four weapon studies", Vector2(1225, 95), 32, ASH)
	canvas.draw_line(Vector2(46, 137), Vector2(1690, 137), INK, 2)
	const X := 271
	const W := 177
	for i in LABELS.size():
		words(LABELS[i], Vector2(X+i*W, 188), 27, RUST if i == LABELS.find("Contact") else ASH, true, W, HORIZONTAL_ALIGNMENT_CENTER)
	for row in ORDER.size():
		var id: String = ORDER[row]
		var top := 205+row*231
		canvas.draw_rect(Rect2(46, top, 1644, 222), Color("#e7e2d8") if row%2 == 0 else Color("#ece8de"))
		canvas.draw_rect(Rect2(X+LABELS.find("Contact")*W+3, top, W-6, 222), Color("#e4d4c8"))
		words(id.capitalize(), Vector2(68, top+99), 41, INK, true)
		words(data.actions[id].motion, Vector2(69, top+133), 25, RUST)
		var y := top+193.0
		canvas.draw_line(Vector2(X, y), Vector2(1681, y), Color("#bbafa1"), 1)
		for i in LABELS.size():
			thumbnail(id, i, Vector2(X+(i+0.48)*W, y), 0.85)

func hearth_actor(s: Dictionary, at: Vector2, units: float) -> void:
	var stock: Dictionary = s.stock
	if not s.cast and stock.daggers == 2 and stock.scythe + stock.hatchet + stock.broadsword == 3:
		actor(pair.guard.hearth, at, units)
		return
	actor(idle.release if s.cast else idle.empty, at, units)
	for id: String in idle.slots:
		var present: bool
		match id:
			"dagger_a": present = stock.daggers == 2
			"dagger_b": present = stock.daggers >= 1
			_: present = stock[id] != 0
		if present:
			actor(idle.slots[id], at, units)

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

func draw_foe(s: Dictionary, at: Vector2, units: float) -> void:
	if s.reaction < 0:
		PoseTransitions.idle(enemy, 0, "stand", tick, units, -1)
	else:
		CombatReactions.apply_frame(enemy, 0, "chest", s.reaction, units, -1)
	canvas.draw_set_transform(at, 0, enemy.scale)
	canvas.draw_texture_rect(enemy.texture, Rect2(enemy.offset, enemy.texture.get_size()), false)
	canvas.draw_set_transform(Vector2.ZERO)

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
	if s.intercept != "":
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

func draw_return(s: Dictionary) -> void:
	canvas.draw_texture(stage_texture, Vector2(0, STAGE_Y))
	var units := STAGE_SIZE.x * float(camera.zoom) / 1000.0
	var zero := Vector2(STAGE_SIZE.x*(0.5-camera.center*camera.zoom), STAGE_Y+ArenaStage.floor_line(STAGE_SIZE)+camera.lift)
	var hearth := zero + Vector2(Study.HEARTH_X, 0)*units
	var foe := zero + Vector2(s.foe_x, 0)*units
	var root_pos := zero + Vector2(s.x, 0)*units
	var perch := Study.perch_projection(standby, area, STAGE_SIZE, camera)
	perch.at += Vector2(0, STAGE_Y)
	var lane := Study.rear_offset(STAGE_SIZE, camera)
	show_perch(s, perch)
	if s.plane == "rear":
		draw_retriever(s, zero, units, lane)
	for fx: Dictionary in s.smoke:
		if fx.plane == "rear":
			smoke_cel(fx, perch, zero, units, lane)
	shadow(hearth, units)
	shadow(foe, units)
	if s.plane == "pitch":
		shadow(root_pos, units)
	for fx: Dictionary in s.smoke:
		if fx.plane == "pitch" and fx.kind != "out":
			smoke_cel(fx, perch, zero, units)
	draw_foe(s, foe, units)
	for prop: Dictionary in s.props:
		weapon(prop, zero + Vector2(lane.x*float(prop.rear_parallax), 0), units, zero.y)
	if s.attack != "" or s.intercept != "":
		hearth_actor(s, hearth, units)
		show_alloy(s, root_pos, units)
	else:
		show_alloy(s, root_pos, units)
		hearth_actor(s, hearth, units)
	for fx: Dictionary in s.smoke:
		if fx.plane == "pitch" and fx.kind == "out":
			smoke_cel(fx, perch, zero, units)
	if not s.throw.is_empty():
		weapon(s.throw, zero, units)
	# The clouds belong to the arena even when a high perch meets the frame edge.
	canvas.draw_rect(Rect2(0, 0, VIDEO_SIZE.x, STAGE_Y), CREAM)
	canvas.draw_rect(Rect2(0, STAGE_Y+STAGE_SIZE.y, VIDEO_SIZE.x, VIDEO_SIZE.y-STAGE_Y-STAGE_SIZE.y), CREAM)
	words("PROJECT G   /   BLACKSMITHS GUILD", Vector2(38, 54), 24, RUST, true)
	words(ArenaStage.area_name(area), Vector2(956, 53), 24, ASH, false, 286, HORIZONTAL_ALIGNMENT_RIGHT)
	words(s.caption, Vector2(38, 604), 39, INK, true)
	canvas.draw_line(Vector2(38, 625), Vector2(1242, 625), Color("#b2a497"), 1)
	if live:
		words("USE THIS!", Vector2(39, 679), 22, RUST, true)
		for i in ORDER.size():
			var id: String = ORDER[i]
			words("%d   %s   ×%d" % [i+1, id.capitalize(), s.stock[id]], Vector2(186+258*i, 680), 27, INK, true)
		words("Shift + number   Block        P   Test opponent contact", Vector2(39, 708), 19, ASH)
	else:
		words("HEARTH’S RACK", Vector2(39, 679), 22, RUST, true)
		words("Daggers   %d / 2" % s.daggers, Vector2(222, 680), 31, INK, true)
		words("Broadsword   %d / 1" % s.broadsword, Vector2(467, 680), 31, INK, true)
	words("Alloy can be hit" if s.vulnerable else "Alloy is safe", Vector2(922, 708 if live else 680), 25,
		RUST if s.vulnerable else ASH, s.vulnerable, 320, HORIZONTAL_ALIGNMENT_RIGHT)
