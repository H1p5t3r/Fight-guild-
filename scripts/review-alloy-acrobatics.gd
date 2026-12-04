extends SceneTree

const Study := preload("alloy-retrieval-study.gd")
const ART := "res://../art/characters/hearth-and-alloy"
const ORDER := ["daggers", "scythe", "hatchet", "broadsword"]
const LABELS := ["Catch", "Takeoff", "Turn", "Contact", "Follow-through", "Land", "Discard"]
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

var data: Dictionary
var pair: Dictionary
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
	pair = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("poses.json"))).sheets
	for id: String in ORDER:
		for key: Dictionary in data.actions[id].keys:
			register(key, "acrobatics/" + key.file)
		register(data.weapons[id], "acrobatics/" + data.weapons[id].file)
	for key: Dictionary in data.retrieval.values():
		register(key, "acrobatics/" + key.file)
	for sheet: Dictionary in pair.values():
		for who in ["hearth", "alloy"]:
			var key: Dictionary = sheet[who]
			register(key, key.get("file", sheet.file))

	study = Study.new(data)
	for id: String in ORDER:
		attacks[id] = study.attack_samples(id)
	film = study.filming()
	if film.is_empty():
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var i := args.find("--sheet")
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
	surface.draw.connect(func(): ArenaStage.draw(surface, false, Study.AREA, camera.center, camera.zoom, camera.lift))
	await process_frame
	await RenderingServer.frame_post_draw
	stage_texture = ImageTexture.create_from_image(vp.get_texture().get_image())
	vp.queue_free()

	once = args.has("--once")
	first = ORDER.size() if args.has("--returns-only") else 0
	chapter = first
	root.content_scale_size = VIDEO_SIZE
	root.size = VIDEO_SIZE
	make_canvas(root, VIDEO_SIZE, draw_movie)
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

func advance() -> void:
	tick += 1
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
func weapon(p: Dictionary, origin: Vector2, units: float, floor_y := INF) -> void:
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
		points.append(anchor + offset * units / float(key.pixels_per_world_unit))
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
		canvas.draw_polygon(visible, PackedColorArray([Color.WHITE]), mapped, texture.atlas)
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
		draw_return(film[tick])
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
	const W := 202
	for i in LABELS.size():
		words(LABELS[i], Vector2(X+i*W, 188), 27, RUST if i == 3 else ASH, true, W, HORIZONTAL_ALIGNMENT_CENTER)
	for row in ORDER.size():
		var id: String = ORDER[row]
		var top := 205+row*231
		canvas.draw_rect(Rect2(46, top, 1644, 222), Color("#e7e2d8") if row%2 == 0 else Color("#ece8de"))
		canvas.draw_rect(Rect2(X+3*W+3, top, W-6, 222), Color("#e4d4c8"))
		words(id.capitalize(), Vector2(68, top+99), 41, INK, true)
		words(data.actions[id].motion, Vector2(69, top+133), 25, RUST)
		var y := top+193.0
		canvas.draw_line(Vector2(X, y), Vector2(1681, y), Color("#bbafa1"), 1)
		for i in LABELS.size():
			thumbnail(id, i, Vector2(X+(i+0.48)*W, y), 0.94)

func draw_return(s: Dictionary) -> void:
	words("PROJECT G   /   BLACKSMITHS GUILD", Vector2(38, 54), 24, RUST, true)
	words("Tideforge Quay", Vector2(1020, 53), 24, ASH, false, 222, HORIZONTAL_ALIGNMENT_RIGHT)
	canvas.draw_texture(stage_texture, Vector2(0, STAGE_Y))
	var units := STAGE_SIZE.x * float(camera.zoom) / 1000.0
	var zero := Vector2(STAGE_SIZE.x*(0.5-float(camera.center)*float(camera.zoom)), STAGE_Y+ArenaStage.floor_line(STAGE_SIZE))
	var hearth := zero + Vector2(Study.HEARTH_X, 0)*units
	var foe := zero + Vector2(s.foe_x, 0)*units
	var root_pos := zero + Vector2(s.x, 0)*units
	if s.rear and s.pose == "guard":
		root_pos.y -= 15.0*units
	var h_pose := "guard" if s.daggers == 2 else ("daggers" if s.broadsword == 1 else "broadsword")
	for mark: Vector2 in [hearth, foe, root_pos]:
		canvas.draw_set_transform(mark, 0, Vector2(39, 3.7)*units)
		canvas.draw_circle(Vector2.ZERO, 1, Color("#191d275e"), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)
	# The opposing guard uses the same idle and reaction art as the match.
	if s.reaction < 0:
		PoseTransitions.idle(enemy, 0, "stand", tick, units, -1)
	else:
		CombatReactions.apply_frame(enemy, 0, "chest", s.reaction, units, -1)
	canvas.draw_set_transform(foe, 0, enemy.scale)
	canvas.draw_texture_rect(enemy.texture, Rect2(enemy.offset, enemy.texture.get_size()), false)
	canvas.draw_set_transform(Vector2.ZERO)

	if not s.rear:
		actor(pair[h_pose].hearth, hearth, units)
	if s.puff >= 0:
		var center := zero + Vector2(s.puff_x, -62)*units
		for i in 7:
			var angle := i*TAU/7.0+0.55
			var radius: float = (7.0+s.puff*2.2)*units
			var blot := Color("#68707a" if i%2 == 0 else "#474852")
			blot.a = maxf(0, (1.0-s.puff/11.0)*0.70)
			canvas.draw_circle(center+Vector2(cos(angle), sin(angle))*radius, (5+i%3+s.puff*0.4)*units, blot, true, -1, true)
	if s.carried != "":
		var held_tip := study.hand(s.pose, s.face) + study.grip_to_tip(s.carried, s.carry_angle, s.face)
		weapon({"id":s.carried, "point":held_tip, "facing":s.face, "angle":s.carry_angle, "planted":false}, root_pos, units)
	if s.attack != "":
		actor(data.actions[s.attack].keys[s.frame.index], root_pos, units, s.face, s.frame.phase)
	elif s.pose == "guard":
		actor(pair.guard.alloy, root_pos, units, s.face, 0, Color("#bfccd2"))
	else:
		actor(data.retrieval[s.pose], root_pos, units, s.face)
	if s.rear:
		actor(pair[h_pose].hearth, hearth, units)
	for prop: Dictionary in s.props:
		weapon(prop, zero, units, zero.y)
	if not s.throw.is_empty():
		weapon(s.throw, zero, units)

	words(s.caption, Vector2(38, 604), 39, INK, true)
	canvas.draw_line(Vector2(38, 625), Vector2(1242, 625), Color("#b2a497"), 1)
	words("HEARTH’S RACK", Vector2(39, 679), 22, RUST, true)
	words("Daggers   %d / 2" % s.daggers, Vector2(222, 680), 31, INK, true)
	words("Broadsword   %d / 1" % s.broadsword, Vector2(467, 680), 31, INK, true)
