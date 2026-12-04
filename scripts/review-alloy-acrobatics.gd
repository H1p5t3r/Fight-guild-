extends SceneTree

# Native art review. It reads the transparent source sheets directly so reviewing
# a drawing does not register a fighter or add it to the combat simulation.
const ART := "res://../art/characters/hearth-and-alloy/acrobatics"
const ORDER := ["daggers", "scythe", "hatchet", "broadsword"]
const LABELS := ["Catch", "Takeoff", "Turn", "Contact", "Follow-through", "Land"]
const CREAM := Color("#f1ede4")
const INK := Color("#25252a")
const ASH := Color("#5b5858")
const RUST := Color("#8e3738")
const VIDEO_SIZE := Vector2i(1280, 720)
const SHEET_SIZE := Vector2i(1736, 1164)
const LEAD := 18
const BETWEEN := 16
const TAIL := 22

var actions: Dictionary
var originals := {}
var drawings := {}
var tick := 0
var chapter := 0
var canvas: Control
var once := false

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	var folder := ProjectSettings.globalize_path(ART).simplify_path()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("motion.json")))
	actions = data.actions
	for id: String in ORDER:
		var frames: Array[AtlasTexture] = []
		for key: Dictionary in actions[id].keys:
			var file: String = key.file
			if not originals.has(file):
				var original := Image.load_from_file(folder.path_join(file))
				if original == null or original.is_empty():
					quit(1)
					return
				originals[file] = ImageTexture.create_from_image(original)
			var rect: Array = key.region
			var frame := AtlasTexture.new()
			frame.atlas = originals[file]
			frame.region = Rect2(rect[0], rect[1], rect[2], rect[3])
			frame.filter_clip = true
			frames.append(frame)
		drawings[id] = frames

	var args := OS.get_cmdline_user_args()
	var sheet_index := args.find("--sheet")
	if sheet_index >= 0:
		if args.size() <= sheet_index + 1:
			push_error("Pass an output WebP path after --sheet.")
			quit(1)
			return
		var viewport := SubViewport.new()
		viewport.size = SHEET_SIZE
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		make_canvas(viewport, SHEET_SIZE, draw_sheet)
		await process_frame
		await RenderingServer.frame_post_draw
		var error := viewport.get_texture().get_image().save_webp(args[sheet_index + 1], true, 0.95)
		quit(0 if error == OK else 1)
		return

	once = args.has("--once")
	root.content_scale_size = VIDEO_SIZE
	root.size = VIDEO_SIZE
	make_canvas(root, VIDEO_SIZE, draw_movie)
	# One authored exposure tick per 60 Hz physics step, including movie capture.
	physics_frame.connect(advance)

func make_canvas(parent: Viewport, extent: Vector2i, draw_page: Callable) -> void:
	canvas = Control.new()
	canvas.size = extent
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(canvas)
	canvas.draw.connect(draw_page)

func duration(id: String) -> int:
	var ticks := 0
	for key: Dictionary in actions[id].keys:
		ticks += int(key.preview_ticks)
	return ticks

func advance() -> void:
	tick += 1
	var chapter_length := LEAD + 3 * duration(ORDER[chapter]) + BETWEEN + TAIL
	if tick >= chapter_length:
		tick = 0
		chapter += 1
		if chapter >= ORDER.size():
			chapter = 0
			if once:
				quit()
				return
	canvas.queue_redraw()

func words(value: String, pos: Vector2, font_size: int, color: Color, strong := false, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = GuildTheme.SEMIBOLD if strong else GuildTheme.REGULAR
	canvas.draw_string(font, pos, value, align, width, font_size, color)

func draw_pose(id: String, index: int, origin: Vector2, units: float, phase := 0.0) -> void:
	var key: Dictionary = actions[id].keys[index]
	var atlas: AtlasTexture = drawings[id][index]
	var pivot := Vector2(key.pivot[0], key.pivot[1])
	var factor := units / float(key.pixels_per_world_unit)
	origin.y -= float(key.get("travel_up", 0)) * phase * units
	canvas.draw_texture_rect(atlas, Rect2(origin - pivot * factor, atlas.get_size() * factor), false)

func draw_movie() -> void:
	var id: String = ORDER[chapter]
	var count := duration(id)
	var slow := tick >= LEAD + count + BETWEEN
	var elapsed := clampi((tick - LEAD - count - BETWEEN) / 2 if slow else tick - LEAD, 0, count - 1)
	var index := 0
	while elapsed >= int(actions[id].keys[index].preview_ticks):
		elapsed -= int(actions[id].keys[index].preview_ticks)
		index += 1
	var exposure: int = actions[id].keys[index].preview_ticks
	var phase := float(elapsed) / maxi(1, exposure - 1)

	canvas.draw_rect(Rect2(Vector2.ZERO, VIDEO_SIZE), CREAM)
	canvas.draw_rect(Rect2(0, 0, 362, 503), Color("#e4dbce"))
	words("PROJECT G   /   BLACKSMITHS GUILD", Vector2(39, 46), 22, RUST, true)
	words("Alloy", Vector2(36, 127), 77, INK, true)
	canvas.draw_line(Vector2(40, 154), Vector2(319, 154), Color("#b2a497"), 1)
	words(id.capitalize(), Vector2(38, 233), 57, INK, true)
	words(actions[id].motion, Vector2(40, 280), 31, RUST, true)
	words(actions[id].role, Vector2(40, 319), 26, ASH)
	words("Half speed" if slow else "Full speed", Vector2(40, 462), 25, ASH)
	canvas.draw_line(Vector2(388, 479), Vector2(1251, 479), Color("#b7ada2"), 1.3)
	canvas.draw_line(Vector2(810, 475), Vector2(810, 485), Color("#93877c"), 1.5)
	draw_pose(id, index, Vector2(810, 478), 2.43, phase)

	canvas.draw_rect(Rect2(0, 503, 1280, 217), Color("#dbd7cd"))
	var gutter := 12.0
	var cell_w := (1280.0 - gutter * 2) / LABELS.size()
	for i in LABELS.size():
		var cell_x := gutter + i * cell_w
		if i == index:
			canvas.draw_rect(Rect2(cell_x, 509, cell_w - 3, 203), Color("#ede7df"))
			canvas.draw_rect(Rect2(cell_x, 509, cell_w - 3, 3), RUST)
		draw_pose(id, i, Vector2(cell_x + cell_w * 0.49, 670), 0.77)
		words(LABELS[i], Vector2(cell_x, 701), 22, RUST if i == index else ASH, i == index, cell_w - 3, HORIZONTAL_ALIGNMENT_CENTER)

func draw_sheet() -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, SHEET_SIZE), CREAM)
	words("PROJECT G   /   BLACKSMITHS GUILD", Vector2(46, 45), 23, RUST, true)
	words("Alloy in motion", Vector2(43, 111), 72, INK, true)
	words("Use This!   /   Four weapon studies", Vector2(1225, 95), 32, ASH)
	canvas.draw_line(Vector2(46, 137), Vector2(1690, 137), INK, 2)
	const FIRST_X := 277
	const WIDTH := 232
	for i in LABELS.size():
		words(LABELS[i], Vector2(FIRST_X + i*WIDTH, 188), 29, RUST if i == 3 else ASH, true, WIDTH, HORIZONTAL_ALIGNMENT_CENTER)
	for row in ORDER.size():
		var id: String = ORDER[row]
		var top := 205 + row * 231
		canvas.draw_rect(Rect2(46, top, 1644, 222), Color("#e7e2d8") if row%2 == 0 else Color("#ece8de"))
		canvas.draw_rect(Rect2(FIRST_X + 3*WIDTH+3, top, WIDTH-6, 222), Color("#e4d4c8"))
		words(id.capitalize(), Vector2(68, top+99), 41, INK, true)
		words(actions[id].motion, Vector2(69, top+133), 25, RUST)
		var line_y := top + 193.0
		canvas.draw_line(Vector2(FIRST_X, line_y), Vector2(1681, line_y), Color("#bbafa1"), 1)
		for i in LABELS.size():
			var pin := Vector2(FIRST_X + (i+0.5)*WIDTH, line_y)
			draw_pose(id, i, pin, 0.96)
