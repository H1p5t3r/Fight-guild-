class_name ArenaStage
extends RefCounted

# Independently generated image planes; no painted scenery is reconstructed in code.
# Coordinates and weights are shared by normal play, travel, and the review tool.
const DIRECTORY := "res://assets/stages/"
const PITCH_DIR := "pitches/"
const PITCHES := [
	{"id": "keystone", "name": "Keystone Common", "terrain": "Grass", "left": "mason", "right": "brewer", "color": Color("e2c386")},
	{"id": "coppermarket", "name": "Coppermarket", "terrain": "Red clay", "left": "butcher", "right": "alchemist", "color": Color("e2a68a")},
	{"id": "tideforge", "name": "Tideforge Quay", "terrain": "Dock planks", "left": "fisher", "right": "smith", "color": Color("90c8be")}
]
const GUILDS := {
	"mason": {"name": "Masons", "end": "Stonecutters’ Yard", "color": Color("9db4e0"), "tile": 0, "debris": [0, 1, 4, 7]},
	"brewer": {"name": "Brewers", "end": "Coopers’ Yard", "color": Color("e9b55c"), "tile": 1, "debris": [3, 5, 2, 7]},
	"butcher": {"name": "Butchers", "end": "The Cutting Hall", "color": Color("e88174"), "tile": 2, "debris": [3, 0, 6, 7]},
	"alchemist": {"name": "Alchemists", "end": "The Glasshouse", "color": Color("a7d298"), "tile": 3, "debris": [2, 4, 5, 7]},
	"fisher": {"name": "Fishermen", "end": "Netmakers’ Landing", "color": Color("82c6c3"), "tile": 4, "debris": [3, 5, 6, 7]},
	"smith": {"name": "Blacksmiths", "end": "The Hammer Forge", "color": Color("e9a574"), "tile": 5, "debris": [2, 1, 0, 7]}
}
const DEPTHS := [0.16, 0.54, 1.0]
const LAYERS := ["far", "mid", "floor"]
const TRAVEL_EDGE_FADE := 0.06
# Match presentation fills the viewport. Bodies and all nearby scenery use the
# same world projection; distant scenery has parallax, not a separate zoom cap.
const BODY_HEIGHT := 150.0
const BODY_SCREEN_HEIGHT := 0.60
const FRAME_HEAD_HEIGHT := 152.0
const HORIZONTAL_MARGIN := 0.12
const WALL_SCREEN_MARGIN := 0.12
const SCENE_WORLD_WIDTH := 1240.0
const SCENE_BASELINE := 810.0 / 1024.0
const FAR_TOUCHLINE := 735.0 / 1024.0
const FRONT_PITCH_ROW := SCENE_BASELINE + (SCENE_BASELINE - FAR_TOUCHLINE) * 0.5
const PLATE_SIZE := Vector2(1536, 1024)
static var textures := {}
static var regions := {}

static func floor_line(bounds: Vector2) -> float:
	return bounds.y * 0.925

# Native stage IDs are grouped by venue: midfield, right end, left end.
static func pitch_index(stage: int) -> int:
	return stage / CombatModel.AREAS_PER_PITCH

static func wall_guild(stage: int, side: int) -> String:
	var pitch: Dictionary = PITCHES[pitch_index(stage)]
	match stage % CombatModel.AREAS_PER_PITCH:
		1: return pitch.right
		2: return pitch.left
		_: return pitch.left if side < 0 else pitch.right

static func area_name(stage: int) -> String:
	if stage % CombatModel.AREAS_PER_PITCH == 0: return PITCHES[pitch_index(stage)].name
	return GUILDS[wall_guild(stage, 1)].end

static func area_color(stage: int) -> Color:
	if stage % CombatModel.AREAS_PER_PITCH == 0: return PITCHES[pitch_index(stage)].color
	return GUILDS[wall_guild(stage, 1)].color

static func plane_file(stage: int, layer: int) -> String:
	var id: String = PITCHES[pitch_index(stage)].id
	if layer == 1 and stage % CombatModel.AREAS_PER_PITCH != 0: id = wall_guild(stage, 1)
	return PITCH_DIR + id + "-" + LAYERS[layer] + ".webp"

static func asset_paths(pitch: int = -1) -> Array[String]:
	var paths: Array[String] = [DIRECTORY + PITCH_DIR + "guild-walls.webp", DIRECTORY + PITCH_DIR + "pitch-lines.png", DIRECTORY + PITCH_DIR + "breach-dust.webp", DIRECTORY + "debris-kit.png"]
	for venue in PITCHES.size():
		if pitch >= 0 and pitch != venue: continue
		var midfield := venue * CombatModel.AREAS_PER_PITCH
		for layer in LAYERS.size(): paths.append(DIRECTORY + plane_file(midfield, layer))
		for area in [1, 2]: paths.append(DIRECTORY + plane_file(midfield + area, 1))
	return paths

static func remember(path: String, resource: Resource) -> void:
	textures[path.trim_prefix(DIRECTORY)] = resource

static func texture(file: String) -> Texture2D:
	if not textures.has(file): textures[file] = load(DIRECTORY + file)
	return textures[file]

static func tile(file: String, index: int, columns: int) -> AtlasTexture:
	var key := "%s/%d" % [file, index]
	if not regions.has(key):
		var source := texture(file)
		var result := AtlasTexture.new()
		result.atlas = source
		var width := source.get_width() / columns
		var height := source.get_height() / 2
		result.region = Rect2((index % columns) * width, (index / columns) * height, width, height)
		result.filter_clip = true
		regions[key] = result
	return regions[key]

static func camera(state: Dictionary, bounds: Vector2, _reduced: bool = false, frame_height: float = FRAME_HEAD_HEIGHT) -> Dictionary:
	if state.is_empty() or bounds.x <= 0 or bounds.y <= 0: return {"center": 0.5, "zoom": 1.0, "offset": Vector2.ZERO}
	var separation := absf(float(state.players[0].x - state.players[1].x)) / 100000.0
	var floor_y := floor_line(bounds)
	var hud_bottom := FightHud.TOP_CLEARANCE * minf(bounds.x / 1248.0, 1.0)
	var highest := maxf(float(state.players[0].get("y", 0)), float(state.players[1].get("y", 0))) / 100.0
	# Follow shared air height rather than shrinking two airborne fighters merely
	# to keep an empty floor in view. With a grounded opponent the floor stays put.
	var lowest := minf(float(state.players[0].get("y", 0)), float(state.players[1].get("y", 0))) / 100.0
	var lift_world := maxf(0.0, lowest - 40.0)
	var zoom := bounds.y * BODY_SCREEN_HEIGHT / (BODY_HEIGHT * bounds.x / 1000.0)
	# Essential framing also applies with reduced motion: both fighters stay visible.
	# No pose-dependent zoom or retained tween; pauses and rollback render identically.
	zoom = minf(zoom, 1.0 / (separation + HORIZONTAL_MARGIN * 2.0))
	zoom = minf(zoom, maxf(1.0, floor_y - hud_bottom) / ((highest - lift_world + frame_height) * bounds.x / 1000.0))
	# Narrow development views need enough world-space room for a body beyond its
	# pushbox, even when the minimum screen-relative margin would be too small.
	var wall_margin := maxf(WALL_SCREEN_MARGIN, 0.055 * zoom)
	var edge_center := minf(0.5, (0.5 - wall_margin) / zoom)
	var center := clampf(float(state.players[0].x + state.players[1].x) / 200000.0, edge_center, 1.0 - edge_center)
	var lift := lift_world * bounds.x / 1000.0 * zoom
	return {"center": center, "zoom": zoom, "lift": lift,
		"offset": Vector2(bounds.x * (0.5 - center * zoom), floor_y * (1.0 - zoom) + lift)}

static func layer_rect(bounds: Vector2, image_size: Vector2, depth: float, center: float, zoom: float, lift: float = 0.0) -> Rect2:
	# A source pixel has a fixed world size. The painted seam stays registered;
	# y=810 is our ground plane, leaving visible paving below the fighters' feet.
	var factor := bounds.x / 1000.0 * zoom * SCENE_WORLD_WIDTH / image_size.x
	var extent := image_size * factor
	var shift := (center - 0.5) * bounds.x * zoom * depth
	var ground := floor_line(bounds) + lift
	if depth == DEPTHS[1]:
		# Place the stands across the pitch. At combat zoom the roofs and guild
		# landmarks should still fit behind the captains. Pivot on the far touchline.
		var curb := ground + (FAR_TOUCHLINE - SCENE_BASELINE) * extent.y
		extent = image_size * maxf(factor * 0.5, bounds.x * 1.30 / image_size.x)
		var left := clampf((bounds.x - extent.x) * 0.5 - shift, bounds.x - extent.x, 0.0)
		return Rect2(Vector2(left, curb - FAR_TOUCHLINE * extent.y), extent)
	var x := (bounds.x - extent.x) * 0.5 - shift
	return Rect2(Vector2(x, ground - SCENE_BASELINE * extent.y), extent)

static func draw_plane(canvas: Control, stage: int, layer: int, center: float, zoom: float,
		offset: Vector2 = Vector2.ZERO, opacity: float = 1.0, feather: bool = false, lift: float = 0.0) -> void:
	if opacity <= 0.0: return
	var source := texture(plane_file(stage, layer))
	var rect := layer_rect(canvas.size, source.get_size(), DEPTHS[layer], center, zoom, lift)
	# The sky is the infinite backdrop; it must cover even when both fighters are
	# high above the floor. Nearby plates retain their exact world scale.
	if layer == 0:
		var factor := maxf(rect.size.x / source.get_width(), maxf(canvas.size.x / source.get_width(), canvas.size.y / source.get_height()))
		var extent := source.get_size() * factor
		rect = Rect2(Vector2(clampf(rect.position.x, canvas.size.x - extent.x, 0), clampf(rect.position.y, canvas.size.y - extent.y, 0)), extent)
	rect.position += offset
	var tint := Color(0.83, 0.88, 0.93, opacity) if layer < 2 else Color(1, 1, 1, opacity)
	var top_fade := layer == 1 and rect.position.y > -20.0
	# Let the cool distant plate soften dock rigging through the fighting lane.
	# Paint-space stops keep the grade attached to the stands during wall travel.
	var dock := pitch_index(stage) == 2 and layer == 1
	if not feather and not top_fade and not dock:
		canvas.draw_texture_rect(source, rect, false, tint)
		return
	# Fade the exposed image ends during travel; ordinary play uses the untouched
	# image. Three textured quads avoid a rectangular seam between adjoining floors.
	var stops := [0.0, TRAVEL_EDGE_FADE, 1.0 - TRAVEL_EDGE_FADE, 1.0] if feather else [0.0, 1.0]
	var alphas := [0.0, opacity, opacity, 0.0] if feather else [opacity, opacity]
	var rows := [0.0, 0.06, 1.0] if top_fade else [0.0, 1.0]
	var row_alphas := [0.0, 1.0, 1.0] if top_fade else [1.0, 1.0]
	if dock:
		rows = [0.0,0.06,0.35,0.50,0.72,0.83,1.0]
		row_alphas = [0.0 if top_fade else 1.0,1.0,1.0,0.80,0.80,1.0,1.0]
	for i in stops.size() - 1:
		var a: float = stops[i]
		var b: float = stops[i + 1]
		for j in rows.size() - 1:
			var c: float = rows[j]
			var d: float = rows[j + 1]
			var uv := PackedVector2Array([Vector2(a, c), Vector2(b, c), Vector2(b, d), Vector2(a, d)])
			var vertices := PackedVector2Array()
			for point in uv: vertices.append(rect.position + point * rect.size)
			var colors := PackedColorArray([Color(tint, alphas[i] * row_alphas[j]), Color(tint, alphas[i + 1] * row_alphas[j]),
				Color(tint, alphas[i + 1] * row_alphas[j + 1]), Color(tint, alphas[i] * row_alphas[j + 1])])
			canvas.draw_polygon(vertices, colors, uv, source)

# Screen X of the same pitch image's left edge at the curb, fighting line and apron.
# Perspective is already painted into the art. Vary only lateral travel with depth.
static func floor_rows(bounds: Vector2, center: float, zoom: float) -> Vector3:
	var field := layer_rect(bounds, PLATE_SIZE, DEPTHS[2], center, zoom)
	var stands := layer_rect(bounds, PLATE_SIZE, DEPTHS[1], center, zoom)
	var curb := stands.get_center().x - field.size.x * 0.5
	var feet := field.position.x
	var front := clampf(feet + (feet - curb) * 0.5, minf(0.0, bounds.x - field.size.x), 0.0)
	return Vector3(curb, feet, front)

static func draw_surface(canvas: Control, source: Texture2D, field: Rect2, rows: Vector3, feather: bool) -> void:
	if not feather and is_equal_approx(rows.x, rows.y) and is_equal_approx(rows.y, rows.z):
		canvas.draw_texture_rect(source, Rect2(Vector2(rows.y, field.position.y), field.size), false)
		return
	var heights := [0.0, FAR_TOUCHLINE, SCENE_BASELINE, FRONT_PITCH_ROW, 1.0]
	var left := [rows.x, rows.x, rows.y, rows.z, rows.z]
	var stops := [0.0, TRAVEL_EDGE_FADE, 1.0 - TRAVEL_EDGE_FADE, 1.0] if feather else [0.0, 1.0]
	for j in heights.size() - 1:
		for i in stops.size() - 1:
			var a: float = stops[i]
			var b: float = stops[i + 1]
			var uv := PackedVector2Array([Vector2(a, heights[j]), Vector2(b, heights[j]), Vector2(b, heights[j+1]), Vector2(a, heights[j+1])])
			var vertices := PackedVector2Array()
			for corner in 4:
				var row := j if corner < 2 else j + 1
				vertices.append(Vector2(left[row],field.position.y) + uv[corner] * field.size)
			var first := Color(Color.WHITE, 0.0 if feather and i == 0 else 1.0)
			var last := Color(Color.WHITE, 0.0 if feather and i + 2 == stops.size() else 1.0)
			canvas.draw_polygon(vertices, PackedColorArray([first,last,last,first]), uv, source)

static func draw_floor(canvas: Control, stage: int, center: float, zoom: float, lift: float,
		travel: Vector3 = Vector3.ZERO, feather: bool = false) -> void:
	var field := layer_rect(canvas.size, PLATE_SIZE, DEPTHS[2], center, zoom, lift)
	var rows := floor_rows(canvas.size, center, zoom) + travel
	draw_surface(canvas, texture(plane_file(stage, 2)), field, rows, feather)
	if stage % CombatModel.AREAS_PER_PITCH == 0:
		draw_surface(canvas, texture(PITCH_DIR + "pitch-lines.png"), field, rows, feather)

static func draw(canvas: Control, debug_grid: bool, stage: int = 0, center: float = 0.5, zoom: float = 1.0, lift: float = 0.0) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color("17252d"))
	for layer in 2: draw_plane(canvas, stage, layer, center, zoom, Vector2.ZERO, 1.0, false, lift)
	draw_floor(canvas, stage, center, zoom, lift)
	if debug_grid: draw_grid(canvas)

static func draw_grid(canvas: Control) -> void:
	var floor_y := floor_line(canvas.size)
	for x in range(0, int(canvas.size.x), 70): canvas.draw_line(Vector2(x, 140), Vector2(x, floor_y), Color(0.35, 0.65, 0.75, 0.16))
	for y in range(160, int(floor_y), 50): canvas.draw_line(Vector2(0, y), Vector2(canvas.size.x, y), Color(0.35, 0.65, 0.75, 0.16))

static func wall_rect(bounds: Vector2, side: int, zoom: float, offset: Vector2) -> Rect2:
	# Solid half-spaces: no gap above, below or beyond the physical contact plane.
	var edge := clampf(offset.x + (0.0 if side < 0 else bounds.x * zoom), 0.0, bounds.x)
	return Rect2(0, 0, edge, bounds.y) if side < 0 else Rect2(edge, 0, bounds.x - edge, bounds.y)

static func wall_surface_origin(rect: Rect2, side: int, factor: float, ground: float) -> Vector2:
	return Vector2(450.0 - rect.size.x / factor if side < 0 else 62.0, 472.0 - ground / factor)

static func draw_boundaries(canvas: Control, stage: int, zoom: float, offset: Vector2,
		broken_side: int = 0, fracture: float = 0.0, opacity: float = 1.0) -> void:
	var factor := canvas.size.x / 1000.0 * zoom * 0.34
	var ground := offset.y + floor_line(canvas.size) * zoom
	for side in [-1, 1]:
		var rect := wall_rect(canvas.size, side, zoom, offset)
		if rect.size.x <= 0: continue
		var alpha := opacity * (1.0 - fracture if side == broken_side else 1.0)
		if alpha <= 0.0: continue
		var guild: Dictionary = GUILDS[wall_guild(stage, side)]
		var source := tile(PITCH_DIR + "guild-walls.webp", guild.tile, 3)
		# Repeat a world-sized surface through the infinite collision half-space.
		# Bricks now change size with the fighters and stay anchored to the floor.
		draw_wall_surface(canvas, source, rect, wall_surface_origin(rect, side, factor, ground), factor, alpha)
		var edge := rect.end.x if side < 0 else rect.position.x
		var bevel := minf(rect.size.x, 9.0 * factor)
		canvas.draw_rect(Rect2(edge - bevel if side < 0 else edge, 0, bevel, canvas.size.y), Color("080d16", 0.55 * alpha))
		canvas.draw_line(Vector2(edge - bevel if side < 0 else edge + bevel, 0), Vector2(edge - bevel if side < 0 else edge + bevel, canvas.size.y), Color(guild.color, 0.42 * alpha), 1.2, true)
		var shade_end: float = edge - side * 25.0 * factor
		canvas.draw_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(shade_end, 0), Vector2(shade_end, canvas.size.y), Vector2(edge, canvas.size.y)]),
			PackedColorArray([Color("080d16", 0.28 * alpha), Color("080d16", 0), Color("080d16", 0), Color("080d16", 0.28 * alpha)]))

static func draw_wall_surface(canvas: Control, source: Texture2D, rect: Rect2, origin: Vector2, factor: float, alpha: float) -> void:
	var tiles := wall_surface_tiles(rect, origin, factor, source.get_size())
	for i in range(0, tiles.size(), 2):
		canvas.draw_texture_rect_region(source, tiles[i], tiles[i + 1], Color(0.78, 0.83, 0.88, alpha))

static func wall_surface_tiles(rect: Rect2, origin: Vector2, factor: float, image_size: Vector2) -> Array[Rect2]:
	# Explicit bounded UV tiles avoid the clamped edge streaks of out-of-range
	# texture regions, including high airborne cameras and very wide views.
	var tiles: Array[Rect2] = []
	var x := rect.position.x
	var u := fposmod(origin.x, image_size.x)
	var first_v := fposmod(origin.y, image_size.y)
	while x < rect.end.x - 0.01:
		var width := minf(rect.end.x - x, (image_size.x - u) * factor)
		var y := rect.position.y
		var v := first_v
		while y < rect.end.y - 0.01:
			var height := minf(rect.end.y - y, (image_size.y - v) * factor)
			if width > 0 and height > 0:
				tiles.append(Rect2(x, y, width, height))
				tiles.append(Rect2(u, v, width / factor, height / factor))
			y += height
			# Advance to the next tile explicitly. Recomputing modulo at a seam
			# can round to the full texture height, producing a zero-size loop.
			v = 0.0
		x += width
		u = 0.0
	return tiles

static func draw_footer(canvas: Control, stage: int, caption: bool = true) -> void:
	# Momentum floats over the stage. A fade, rather than a hard panel edge, keeps
	# the playing surface visible through the bottom of the frame.
	var w := canvas.size.x
	var h := canvas.size.y
	canvas.draw_polygon(PackedVector2Array([Vector2(0, h - 62), Vector2(w, h - 62), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color("081219", 0), Color("081219", 0), Color("081219", 0.68), Color("081219", 0.68)]))
	if caption: FightHud.centered(canvas, area_name(stage).to_upper(), Vector2(w * 0.5, h - 16), int(clampf(w * 0.009, 9, 12)), Color(area_color(stage), 0.85), 2)
