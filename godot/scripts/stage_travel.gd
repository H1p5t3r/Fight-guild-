class_name StageTravel
extends RefCounted

const Fracture := preload("res://scripts/wall_fracture.gd")
const RELEASE := Fracture.RELEASE
const TOUCHDOWN := Fracture.TOUCHDOWN
const SKID_END := Fracture.SKID_END
const RUN_IN := 0.57
const RUN_STOP := 0.985
const STEADY_CUT := 0.32
# The five flight drawings have different exposures for each captain. The sixth
# drawing takes the ground impact, before the registered supine recovery sheet.
const FLIGHT_KEYS := [
	[0.16, 0.34, 0.53, 0.77], [0.15, 0.37, 0.56, 0.76], [0.13, 0.30, 0.55, 0.79],
	[0.20, 0.39, 0.60, 0.81], [0.11, 0.29, 0.47, 0.73], [0.13, 0.28, 0.49, 0.71]]

static func describe(state: Dictionary) -> Dictionary:
	var duration := maxi(1, int(state.get("wallBreakDuration", 96)))
	var remaining := int(state.get("wallBreakTime", 0))
	var active := remaining > 0
	var stage := int(state.get("stage", 0))
	return {"active": active, "progress": float(duration - remaining) / duration if active else 0.0,
		"side": -1 if int(state.get("wallBreakSide", 1)) < 0 else 1, "actor": int(state.get("wallBreakActor", 0)),
		"source": int(state.get("wallBreakSource", stage)), "target": int(state.get("wallBreakTarget", stage)),
		"changed": active and remaining <= duration / 3}

static func source_camera(state: Dictionary, bounds: Vector2) -> Dictionary:
	var xs: Array = state.get("wallBreakX", [42000, 58000])
	var ys: Array = state.get("wallBreakY", [0, 0])
	return ArenaStage.camera({"players": [{"x": xs[0], "y": ys[0]}, {"x": xs[1], "y": ys[1]}]}, bounds)

static func destination_camera(state: Dictionary, bounds: Vector2) -> Dictionary:
	var xs: Array = state.wallBreakLandingX
	return ArenaStage.camera({"players": [{"x": xs[0]}, {"x": xs[1]}]}, bounds)

# Register adjoining plates at their edges. Midground and floor cover different
# distances during the same camera move; both end exactly on the gameplay camera.
static func plane_travel(bounds: Vector2, shot: Dictionary, depth: float) -> float:
	var image_size := ArenaStage.PLATE_SIZE
	var from := ArenaStage.layer_rect(bounds, image_size, depth, shot.depart.center, shot.zoom, shot.lift)
	var to := ArenaStage.layer_rect(bounds, image_size, depth, shot.arrive.center, shot.zoom, shot.lift)
	var overlap := from.size.x * ArenaStage.TRAVEL_EDGE_FADE
	return from.end.x - to.position.x - overlap if shot.side > 0 else from.position.x - to.end.x + overlap

static func compose(state: Dictionary, bounds: Vector2, reduced: bool) -> Dictionary:
	var shot := describe(state)
	var p: float = shot.progress
	shot.depart = source_camera(state, bounds)
	shot.arrive = destination_camera(state, bounds)
	shot.pan = float(p >= STEADY_CUT) if reduced else smoothstep(0.14, TOUCHDOWN, p)
	shot.zoom = lerpf(shot.depart.zoom, shot.arrive.zoom, shot.pan)
	shot.lift = lerpf(shot.depart.lift, shot.arrive.lift, shot.pan)
	shot.mid_travel = plane_travel(bounds, shot, ArenaStage.DEPTHS[1])
	var from_rows := ArenaStage.floor_rows(bounds, shot.depart.center, shot.zoom)
	var to_rows := ArenaStage.floor_rows(bounds, shot.arrive.center, shot.zoom)
	var floor_width := bounds.x / 1000.0 * float(shot.zoom) * ArenaStage.SCENE_WORLD_WIDTH
	shot.row_travel = from_rows - to_rows + Vector3.ONE * shot.side * floor_width * (1.0 - ArenaStage.TRAVEL_EDGE_FADE)
	shot.floor_travel = shot.row_travel.y
	shot.source_shift = -shot.floor_travel * shot.pan
	shot.ground = ArenaStage.floor_line(bounds) + shot.lift
	var wall_x := 0.0 if shot.side < 0 else 1.0
	shot.edge = bounds.x * (0.5 + (wall_x - float(shot.depart.center)) * float(shot.zoom)) + float(shot.source_shift)
	var struck_height := (float(state.wallBreakY[1 - int(shot.actor)]) + 7300.0) * bounds.x * float(shot.zoom) / 100000.0
	shot.impact = Vector2(shot.edge, clampf(shot.ground - struck_height, bounds.y * 0.17, bounds.y * 0.87))
	return shot

static func draw_background(canvas: Control, state: Dictionary, shot: Dictionary, reduced: bool) -> void:
	var pan: float = shot.pan
	if pan == 0.0 or pan == 1.0:
		var camera: Dictionary = shot.depart if pan == 0.0 else shot.arrive
		var stage: int = shot.source if pan == 0.0 else shot.target
		ArenaStage.draw(canvas, false, stage, camera.center, camera.zoom, camera.lift)
		var missing := int(shot.side) if pan == 0.0 and shot.progress >= RELEASE else 0
		ArenaStage.draw_boundaries(canvas, stage, camera.zoom, camera.offset, missing, 1.0)
	else:
		var sky_center: float = lerpf(shot.depart.center, shot.arrive.center, pan) + shot.side * 0.10 * sin(PI * pan)
		ArenaStage.draw_plane(canvas, shot.source, 0, sky_center, shot.zoom, Vector2.ZERO, 1.0, false, shot.lift)
		ArenaStage.draw_plane(canvas, shot.source, 1, shot.depart.center, shot.zoom, Vector2(-pan * shot.mid_travel, 0), 1.0, false, shot.lift)
		ArenaStage.draw_plane(canvas, shot.target, 1, shot.arrive.center, shot.zoom, Vector2((1.0 - pan) * shot.mid_travel, 0), 1.0, true, shot.lift)
		ArenaStage.draw_floor(canvas, shot.source, shot.depart.center, shot.zoom, shot.lift, -pan * shot.row_travel)
		ArenaStage.draw_floor(canvas, shot.target, shot.arrive.center, shot.zoom, shot.lift, (1.0 - pan) * shot.row_travel, true)
		var floor_offset: float = shot.ground - ArenaStage.floor_line(canvas.size) * shot.zoom
		var from_wall := Vector2(canvas.size.x * (0.5 - float(shot.depart.center) * shot.zoom) + shot.source_shift, floor_offset)
		var to_wall := Vector2(canvas.size.x * (0.5 - float(shot.arrive.center) * shot.zoom) + (1.0 - pan) * shot.floor_travel, floor_offset)
		ArenaStage.draw_boundaries(canvas, shot.source, shot.zoom, from_wall, shot.side, 1.0)
		ArenaStage.draw_boundaries(canvas, shot.target, shot.zoom, to_wall, -int(shot.side), 1.0)
	# The painted wall face separates behind the fighters. Their silhouettes stay
	# readable while a few small chips and sparks cross the near plane.
	Fracture.draw_wall(canvas, state, shot, reduced)
	for player in 2:
		var body := fighter(state, player, canvas.size, reduced, shot)
		Fracture.draw_shadow(canvas, body.position.x, shot.ground, body.position.y, float(shot.zoom) * canvas.size.x / 1000.0)
	if not reduced: Fracture.draw_wake(canvas, fighter(state, 1 - int(shot.actor), canvas.size, false, shot), shot)

static func fighter(state: Dictionary, player: int, bounds: Vector2, reduced: bool, composition: Dictionary = {}) -> Dictionary:
	var shot := composition if not composition.is_empty() else compose(state, bounds, reduced)
	var p: float = shot.progress
	var side: int = shot.side
	var attacker: bool = player == shot.actor
	var source_x := float(state.wallBreakX[player]) / 100000.0
	var source_height := float(state.wallBreakY[player]) * bounds.x * float(shot.depart.zoom) / 100000.0
	var target_x := float(state.wallBreakLandingX[player]) / 100000.0
	var first := bounds.x * (0.5 + (source_x - float(shot.depart.center)) * float(shot.depart.zoom))
	# A finisher can release within 80px of a fresh wall. Cover that gap during
	# the first four fracture frames and use the wall itself as the flight origin.
	var release_x := float(state.get("wallBreakContactX", state.wallBreakX[player])) / 100000.0
	var wall_root := bounds.x * (0.5 + (release_x - float(shot.depart.center)) * float(shot.depart.zoom))
	if not attacker: first = lerpf(first, wall_root, smoothstep(0.0, RELEASE * 0.4, p))
	var last := bounds.x * (0.5 + (target_x - float(shot.arrive.center)) * float(shot.arrive.zoom))
	var point := Vector2(lerpf(first, last, shot.pan), shot.ground - source_height * (1.0 - float(shot.pan)))
	var phase := -1
	var pose := -1
	var reel_key := -1
	var run_key := -1
	var skid_distance := bounds.x * (0.22 if reduced else 0.30)
	if attacker:
		# Hold at the point of impact as the pitch moves out of shot. The first
		# running step starts well outside even an extended weapon silhouette.
		var off := -0.65 * bounds.x if side > 0 else 1.65 * bounds.x
		var departure_x: float = bounds.x * (0.5 + (source_x - float(shot.depart.center)) * shot.zoom) + shot.source_shift
		point.x = maxf(off, departure_x) if side > 0 else minf(off, departure_x)
		if p >= TOUCHDOWN: point = Vector2(off, shot.ground)
		if p >= RUN_IN:
			var run := clampf((p - RUN_IN) / (RUN_STOP - RUN_IN), 0.0, 1.0)
			point.x = lerpf(off, last, 1.0 - pow(1.0 - run, 1.35))
		if p >= RUN_IN and p < RUN_STOP:
			run_key = floori((p - RUN_IN) / (RUN_STOP - RUN_IN) * 13.0) % 8
			if state.players[player].character != 1:
				phase = FighterArt.PHASES.find("run")
				pose = run_key
	elif p >= RELEASE:
		var fly := clampf((p - RELEASE) / (TOUCHDOWN - RELEASE), 0.0, 1.0)
		var contact := last - side * skid_distance
		if p < TOUCHDOWN:
			var keys: Array = FLIGHT_KEYS[int(state.players[player].character)]
			reel_key = keys.bsearch(fly)
			var room := maxf(0.0, point.y - bounds.y * 0.22 - shot.zoom * bounds.x * 0.14)
			point.y -= 4.0 * fly * (1.0 - fly) * minf(bounds.y * (0.10 if reduced else 0.25), room)
			if reduced:
				point.x = lerpf(first, contact, shot.pan)
			else:
				# Hermite tangents preserve forward velocity at release and touchdown.
				var finish_speed := skid_distance * 1.8 * (TOUCHDOWN - RELEASE) / (SKID_END - TOUCHDOWN)
				point.x = lerpf(first, contact, smoothstep(0.0, 1.0, fly)) + side * fly * (1.0 - fly) * (bounds.x * 0.32 * (1.0 - fly) - finish_speed * fly)
		else:
			var skid := clampf((p - TOUCHDOWN) / (SKID_END - TOUCHDOWN), 0.0, 1.0)
			point = Vector2(last - side * skid_distance * pow(1.0 - skid, 1.8), shot.ground)
			if p < TOUCHDOWN + 0.070:
				reel_key = 5
			elif int(state.players[player].health) == 0 or (int(state.remaining) == 0 and int(state.players[player].health) < int(state.players[shot.actor].health)):
				phase = FighterArt.PHASES.find("knockdown_back")
				pose = 0
			elif p < 0.985:
				phase = FighterArt.PHASES.find("knockdown_back")
				pose = 0 if p < SKID_END else mini(5, 1 + floori((p - SKID_END) / (0.985 - SKID_END) * 5.0))
	return {"position": point, "scale": shot.zoom, "angle": 0.0, "phase": phase, "pose": pose, "alpha": 1.0,
		"reel_key": reel_key, "run_key": run_key, "skid_distance": skid_distance, "finish_x": last}

static func draw_front(canvas: Control, state: Dictionary, shot: Dictionary, reduced: bool) -> void:
	var p: float = shot.progress
	var guild: Dictionary = ArenaStage.GUILDS[ArenaStage.wall_guild(shot.source, shot.side)]
	Fracture.draw_contact(canvas, shot, guild.color, reduced)
	if not reduced: Fracture.draw_splinters(canvas, shot, guild)
	var receiver := fighter(state, 1 - int(shot.actor), canvas.size, reduced, shot)
	Fracture.draw_landing(canvas, shot, receiver, guild.color, reduced)
	var title := smoothstep(0.02, 0.085, p) * (1.0 - smoothstep(0.26, 0.40, p))
	if title > 0.0:
		FightHud.stamp(canvas, "WALL BREAK", canvas.size * Vector2(0.50 - 0.18 * float(shot.side), 0.255),
			int(clampf(canvas.size.x * 0.043, 24, 58)), guild.color, title)
	var arrival := smoothstep(0.74, 0.82, p) * (1.0 - smoothstep(0.95, 1.0, p))
	if arrival > 0.0:
		FightHud.stamp(canvas, ArenaStage.area_name(shot.target).to_upper(), canvas.size * Vector2(0.5, 0.27),
			int(clampf(canvas.size.x * 0.030, 24, 42)), ArenaStage.area_color(shot.target), arrival)
