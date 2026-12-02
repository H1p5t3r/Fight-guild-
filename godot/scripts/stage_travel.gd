class_name StageTravel
extends RefCounted

const Fracture := preload("res://scripts/wall_fracture.gd")
const RELEASE := Fracture.RELEASE
const TOUCHDOWN := Fracture.TOUCHDOWN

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

static func destination_camera(_state: Dictionary, bounds: Vector2) -> Dictionary:
	# These two native reset positions have the same framing in either player order.
	return ArenaStage.camera({"players": [{"x": 42000}, {"x": 58000}]}, bounds)

# Register adjoining plates at their edges. Midground and floor cover different
# distances during the same camera move; both end exactly on the gameplay camera.
static func plane_travel(bounds: Vector2, shot: Dictionary, depth: float) -> float:
	var image_size := Vector2(1536, 1024)
	var from := ArenaStage.layer_rect(bounds, image_size, depth, shot.depart.center, shot.zoom, shot.lift)
	var to := ArenaStage.layer_rect(bounds, image_size, depth, shot.arrive.center, shot.zoom, shot.lift)
	var overlap := from.size.x * ArenaStage.TRAVEL_EDGE_FADE
	return from.end.x - to.position.x - overlap if shot.side > 0 else from.position.x - to.end.x + overlap

static func compose(state: Dictionary, bounds: Vector2, reduced: bool) -> Dictionary:
	var shot := describe(state)
	var p: float = shot.progress
	shot.depart = source_camera(state, bounds)
	shot.arrive = destination_camera(state, bounds)
	shot.pan = float(shot.changed) if reduced else smoothstep(0.15, 0.72, p)
	shot.zoom = lerpf(shot.depart.zoom, shot.arrive.zoom, shot.pan)
	shot.lift = lerpf(shot.depart.lift, shot.arrive.lift, shot.pan)
	shot.mid_travel = plane_travel(bounds, shot, ArenaStage.DEPTHS[1])
	shot.floor_travel = plane_travel(bounds, shot, ArenaStage.DEPTHS[2])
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
		for layer in [1, 2]:
			var travel: float = shot.mid_travel if layer == 1 else shot.floor_travel
			var from := Vector2(-pan * travel, 0)
			var to := Vector2((1.0 - pan) * travel, 0)
			ArenaStage.draw_plane(canvas, shot.source, layer, shot.depart.center, shot.zoom, from, 1.0, false, shot.lift)
			ArenaStage.draw_plane(canvas, shot.target, layer, shot.arrive.center, shot.zoom, to, 1.0, true, shot.lift)
		ArenaStage.draw_markings(canvas, shot.source, shot.depart.center, shot.zoom, shot.lift, shot.source_shift)
		ArenaStage.draw_markings(canvas, shot.target, shot.arrive.center, shot.zoom, shot.lift, (1.0 - pan) * float(shot.floor_travel))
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
	var target_x := 0.42 if attacker == (side > 0) else 0.58
	var first := bounds.x * (0.5 + (source_x - float(shot.depart.center)) * float(shot.depart.zoom))
	var last := bounds.x * (0.5 + (target_x - float(shot.arrive.center)) * float(shot.arrive.zoom))
	var point := Vector2(lerpf(first, last, shot.pan), shot.ground - source_height * (1.0 - float(shot.pan)))
	var phase := -1
	var pose := -1
	var air_age := -1
	var run_key := -1
	var angle := 0.0
	if not reduced and attacker:
		# The camera overtakes the attacker, who follows on foot through the opening.
		var follow := clampf((p - 0.14) / 0.69, 0.0, 1.0)
		point.x -= side * bounds.x * 0.42 * pow(sin(follow * PI), 2.0)
		if p >= 0.25 and p < 0.83 and (source_height < 1.0 or p > 0.55):
			run_key = mini(15, floori((p - 0.25) / 0.58 * 16.0)) % 8
			if state.players[player].character != 1:
				phase = FighterArt.PHASES.find("run")
				pose = run_key
	elif not reduced and p >= RELEASE and not attacker:
		var fly := clampf((p - RELEASE) / (TOUCHDOWN - RELEASE), 0.0, 1.0)
		var arc := 4.0 * fly * (1.0 - fly)
		var room := maxf(0.0, point.y - bounds.y * 0.22 - shot.zoom * bounds.x * 0.14)
		point.y -= arc * minf(bounds.y * 0.23, room)
		point.x += side * bounds.x * (0.11 * sin(PI * fly) + 0.045 * sin(PI * clampf((p - TOUCHDOWN) / 0.14, 0, 1)))
		if p < TOUCHDOWN:
			air_age = 0 if fly < 0.10 else 3 if fly < 0.42 else 6
			angle = side * (0.29 * arc - 0.08 * fly)
		elif p < 0.91:
			phase = FighterArt.PHASES.find("knockdown")
			pose = 1 if p < 0.765 else 2 if p < 0.81 else 3 if p < 0.855 else 4
	return {"position": point, "scale": shot.zoom, "angle": angle, "phase": phase, "pose": pose, "alpha": 1.0,
		"air_age": air_age, "run_key": run_key}

static func draw_front(canvas: Control, state: Dictionary, shot: Dictionary, reduced: bool) -> void:
	var p: float = shot.progress
	var guild: Dictionary = ArenaStage.GUILDS[ArenaStage.wall_guild(shot.source, shot.side)]
	Fracture.draw_contact(canvas, shot, guild.color, reduced)
	if not reduced: Fracture.draw_splinters(canvas, shot, guild)
	var receiver := fighter(state, 1 - int(shot.actor), canvas.size, reduced, shot)
	if not reduced: Fracture.draw_landing(canvas, shot, receiver, guild.color)
	var title := smoothstep(0.02, 0.085, p) * (1.0 - smoothstep(0.26, 0.40, p))
	if title > 0.0:
		FightHud.stamp(canvas, "WALL BREAK", canvas.size * Vector2(0.50 - 0.18 * float(shot.side), 0.255),
			int(clampf(canvas.size.x * 0.043, 24, 58)), guild.color, title)
	var arrival := smoothstep(0.74, 0.82, p) * (1.0 - smoothstep(0.95, 1.0, p))
	if arrival > 0.0:
		FightHud.stamp(canvas, ArenaStage.area_name(shot.target).to_upper(), canvas.size * Vector2(0.5, 0.27),
			int(clampf(canvas.size.x * 0.030, 24, 42)), ArenaStage.area_color(shot.target), arrival)
