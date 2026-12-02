extends RefCounted

const RELEASE := 0.105
const TOUCHDOWN := 0.50
const SKID_END := 0.86
const PLUME_PIVOTS := [Vector2(638,274), Vector2(640,270), Vector2(641,251), Vector2(641,251)]
const TILE_SIZE := Vector2(512, 512)
const INK := Color("2c2424")

# Integer noise gives each wall face a repeatable fracture, even when seeking
# backward through its release. Neighbouring cells share their crack vertices.
static func variation(seed_value: int) -> float:
	var v := posmod(seed_value, 1013)
	return float(posmod(v * v * 37 + v * 197 + 17, 1013)) / 1012.0

static func grid_point(x: int, y: int, cols: int, rows: int, seed_value: int) -> Vector2:
	var id := seed_value + x * 43 + y * 173
	var jitter_x := (variation(id) - 0.5) * 0.54 if x > 0 and x < cols else 0.0
	var jitter_y := (variation(id + 93) - 0.5) * 0.46 if y > 0 and y < rows else 0.0
	return Vector2((x + jitter_x) / cols, (y + jitter_y) / rows)

static func draw_wall(canvas: Control, state: Dictionary, shot: Dictionary, reduced: bool) -> void:
	var p: float = shot.progress
	if p > 0.64: return
	var guild: Dictionary = ArenaStage.GUILDS[ArenaStage.wall_guild(shot.source, shot.side)]
	var ratio := canvas.size.y / 720.0
	if p >= RELEASE:
		# Use the same registered, wrapped pixels as the intact boundary. Split
		# at texture seams so no fragment can sample the neighbouring guild tile.
		var camera: Dictionary = shot.depart
		var wall := ArenaStage.wall_rect(canvas.size, shot.side, camera.zoom, camera.offset)
		if wall.has_area():
			var factor: float = canvas.size.x / 1000.0 * camera.zoom * 0.34
			var ground: float = ArenaStage.floor_line(canvas.size) + camera.lift
			var origin := ArenaStage.wall_surface_origin(wall, shot.side, factor, ground)
			var tiles := ArenaStage.wall_surface_tiles(wall, origin, factor, TILE_SIZE)
			var edge := wall.end.x if shot.side < 0 else wall.position.x
			var hit_y := clampf(ground - (float(state.wallBreakY[1 - int(shot.actor)]) + 7300.0) * canvas.size.x * float(camera.zoom) / 100000.0,
				canvas.size.y * 0.17, canvas.size.y * 0.87)
			for i in range(0, tiles.size(), 2):
				draw_pieces(canvas, tiles[i], tiles[i+1], guild, shot, Vector2(edge, ground), hit_y, i, reduced)
	if p >= 0.035 and p < 0.43:
		var cel := 0 if p < RELEASE else 1 if p < 0.175 else 2 if p < 0.27 else 3
		var force := (0.53 if reduced else 1.0) * ratio * lerpf(0.78, 1.05, smoothstep(RELEASE, 0.32, p))
		var tone := Color.WHITE.lerp(guild.color, 0.21)
		tone.a = (1.0 - smoothstep(0.26, 0.43, p)) * (0.68 if reduced else 0.93)
		var pivot: Vector2 = PLUME_PIVOTS[cel]
		canvas.draw_set_transform(shot.impact, 0, Vector2(shot.side * force, force))
		canvas.draw_texture_rect_region(ArenaStage.texture(ArenaStage.PITCH_DIR + "breach-dust.webp"),
			Rect2(-pivot, Vector2(768,512)), Rect2((cel % 2)*768, (cel / 2)*512, 768, 512), tone)
		canvas.draw_set_transform(Vector2.ZERO)

static func draw_pieces(canvas: Control, rect: Rect2, uv_rect: Rect2, guild: Dictionary, shot: Dictionary, anchor: Vector2, hit_y: float, tile_id: int, reduced: bool) -> void:
	var ratio := canvas.size.y / 720.0
	var cols := clampi(ceili(rect.size.x / (67.0 * ratio)), 1, 5)
	var rows := clampi(ceili(rect.size.y / (92.0 * ratio)), 1, 10)
	var seed_value := int(guild.tile) * 281 + tile_id * 139
	var tile_origin := Vector2(int(guild.tile) % 3, int(guild.tile) / 3) * TILE_SIZE
	var atlas := ArenaStage.texture(ArenaStage.PITCH_DIR + "guild-walls.webp")
	for row in rows:
		for col in cols:
			var corners := PackedVector2Array([grid_point(col,row,cols,rows,seed_value), grid_point(col+1,row,cols,rows,seed_value),
				grid_point(col+1,row+1,cols,rows,seed_value), grid_point(col,row+1,cols,rows,seed_value)])
			var id := seed_value + row * 59 + col * 23
			var middle: Vector2 = rect.position + (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25 * rect.size
			var distance := absf(middle.y - hit_y) / canvas.size.y
			var age := maxf(0.0, float(shot.progress) - RELEASE - distance * 0.19 - variation(id) * 0.027)
			var flight := minf(age / 0.52, 1.15)
			var alpha := 1.0 - smoothstep(0.27 if reduced else 0.48, 0.40 if reduced else 0.64, shot.progress)
			var turn: float = shot.side * (variation(id + 31) - 0.48) * 3.0 * flight
			var change: float = shot.zoom / shot.depart.zoom
			var displacement := Vector2(shot.edge, shot.ground) + (middle - anchor) * change
			if reduced:
				displacement.x += shot.side * ratio * 30.0 * minf(flight, 1.0)
				turn *= 0.13
			else:
				displacement.x += shot.side * canvas.size.x * (0.22 + 0.51 * variation(id + 11)) * flight
				var vy := -0.48 + 0.58 * variation(id + 18) + (middle.y - hit_y) / canvas.size.y * 0.59
				displacement.y += canvas.size.y * (vy * flight + 0.72 * flight * flight)
			if displacement.x < -rect.size.x or displacement.x > canvas.size.x + rect.size.x: continue
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			for corner in corners:
				points.append(displacement + ((rect.position + corner * rect.size - middle) * change).rotated(turn))
				uvs.append((tile_origin + uv_rect.position + corner * uv_rect.size) / atlas.get_size())
			if flight > 0.015:
				var thickness := Vector2(-shot.side * 7, 5) * ratio * minf(flight * 9.0, 1.0)
				canvas.draw_colored_polygon(Transform2D(0, thickness) * points, Color(INK, alpha))
			canvas.draw_polygon(points, PackedColorArray([Color(0.78, 0.83, 0.88, alpha)]), uvs, atlas)
			if flight > 0.025:
				canvas.draw_line(points[0], points[1], Color(guild.color, alpha * 0.65), 1.8 * ratio, true)

static func draw_shadow(canvas: Control, x: float, ground: float, feet: float, unit: float) -> void:
	var height := maxf(0, (ground - feet) / maxf(unit, 0.01))
	var spread := 1.0 + minf(height / 280.0, 0.44)
	canvas.draw_set_transform(Vector2(x, ground), 0, Vector2(30.0, 4.0) * unit * spread)
	for i in 5: canvas.draw_circle(Vector2.ZERO, 1.0 - i * 0.14, Color("09121b", 0.105 / (1.0 + height / 100.0)), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_splinters(canvas: Control, shot: Dictionary, guild: Dictionary) -> void:
	if shot.progress < RELEASE or shot.progress >= 0.49: return
	var unit := canvas.size.y / 720.0
	for i in 7:
		var seed_value := int(guild.tile) * 139 + i * 29
		var age: float = (shot.progress - RELEASE - 0.07 * variation(seed_value)) / 0.32
		if age <= 0.0 or age >= 1.0: continue
		var speed := 92.0 + 274.0 * variation(seed_value + 16)
		var rise := 110.0 + 265.0 * variation(seed_value + 71)
		var drift := Vector2(-shot.side * speed * age, -rise * age + 350.0 * age * age)
		var point: Vector2 = shot.impact + (drift + Vector2(0, (variation(seed_value + 47) - 0.5) * 120.0)) * unit
		var chip := ArenaStage.tile("debris-kit.png", guild.debris[i % 2], 4)
		var extent := Vector2(0.75, 1.0) * (22.0 + 46.0 * variation(seed_value + 13)) * unit
		canvas.draw_set_transform(point, shot.side * (variation(seed_value + 81) - 0.5) * (2.0 + 7.0 * age))
		canvas.draw_texture_rect(chip, Rect2(-extent * 0.5, extent), false, Color(Color.WHITE, 1.0 - smoothstep(0.74, 1.0, age)))
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_wake(canvas: Control, body: Dictionary, shot: Dictionary) -> void:
	var p: float = shot.progress
	var amount := smoothstep(RELEASE, 0.21, p) * (1.0 - smoothstep(0.38, TOUCHDOWN, p))
	if amount < 0.04: return
	var scale := canvas.size.y / 720.0
	var height := float(body.scale) * canvas.size.x * 0.12
	var center: Vector2 = body.position - Vector2(shot.side * height * 0.22, height * 0.56)
	# Taper the trails into the silhouette; the face and leading shoulder stay clear.
	for i in 8:
		var t := float(i) / 7.0
		var y := (t - 0.5) * height * 0.78
		var head := center + Vector2(-shot.side * variation(i * 37) * 35.0 * scale, y)
		var length := scale * (48.0 + variation(i * 51) * 125.0) * amount
		var tail := Vector2(-shot.side * length, (y * 0.16 + scale * 7.0) * amount)
		var shoulder := tail * 0.34
		var width := (2.0 + 2.3 * variation(i * 19)) * scale * amount
		var shape := PackedVector2Array([Vector2.ZERO, shoulder - Vector2(0, width), tail, shoulder + Vector2(0, width * 0.65)])
		canvas.draw_set_transform(head)
		canvas.draw_colored_polygon(shape, Color("fff1c9", 0.78 * amount))
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_contact(canvas: Control, shot: Dictionary, accent: Color, reduced: bool) -> void:
	var p: float = shot.progress
	var reach := smoothstep(0.0, RELEASE, p)
	var strength := 1.0 - smoothstep(RELEASE, 0.27, p)
	if strength <= 0.0: return
	var h := canvas.size.y / 720.0
	var origin: Vector2 = shot.impact
	for i in 7:
		var pitch := lerpf(-1.32, 1.32, float(i) / 6.0)
		var direction := Vector2(shot.side * cos(pitch), sin(pitch))
		var normal := direction.orthogonal()
		var length := h * (100.0 + variation(i * 41) * 114.0) * reach
		if length < 0.5: continue
		var elbow := origin + direction * length * 0.43 + normal * 9.0 * h
		var knee := origin + direction * length * 0.58 - normal * 5.0 * h
		var crack := PackedVector2Array([origin, elbow, knee, origin + direction * length])
		canvas.draw_polyline(crack, Color(INK, strength), 6.0 * h, true)
		canvas.draw_polyline(crack, Color(accent.lightened(0.55), strength), 2.2 * h, true)
		canvas.draw_line(knee, knee + (direction + normal * 0.8) * length * 0.27, Color(accent, strength), 1.8 * h, true)
	var key := 0 if p < RELEASE else 1 if p < 0.16 else 2
	var flash := (0.5 if reduced else 1.0) * strength
	CombatImpacts.draw_sprite(canvas, CombatImpacts.accent("flash", key, 178.0, flash), origin, h, int(shot.side))

static func draw_landing(canvas: Control, shot: Dictionary, body: Dictionary, accent: Color, reduced: bool) -> void:
	var skid := (float(shot.progress) - TOUCHDOWN) / (SKID_END - TOUCHDOWN)
	if skid < 0.0 or skid > 1.10: return
	var scale := canvas.size.y / 720.0
	var count := 3 if reduced else 5
	for i in count:
		# Each fan stays where the defender scraped the ground, then disperses.
		var when := 0.70 * i / (count - 1)
		var age := (skid - when) / 0.38
		if age < 0.0 or age >= 1.0: continue
		var x: float = body.finish_x - shot.side * body.skid_distance * pow(1.0 - when, 1.8)
		var key := mini(4, int(age * 5.0))
		var size := Vector2(214, 70) * scale * (1.0 - 0.62 * when) * (0.66 if reduced else 1.0)
		canvas.draw_set_transform(Vector2(x - shot.side * age * 24.0 * scale, shot.ground), 0, Vector2(shot.side, 1))
		canvas.draw_texture_rect_region(DashEffects.DUST, Rect2(Vector2(-size.x, -size.y * 0.78), size),
			Rect2(288 * key, 0, 288, 144), Color(Color.WHITE.lerp(accent, 0.22), 1.0 - smoothstep(0.5, 1.0, age)))
	canvas.draw_set_transform(Vector2.ZERO)
