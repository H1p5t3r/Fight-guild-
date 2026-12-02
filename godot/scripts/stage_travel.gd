class_name StageTravel
extends RefCounted

# Every pose, layer and particle is a function of authoritative break ticks.
# No retained tween state: seeking, pausing and rollback reproduce the same view.
static func describe(state: Dictionary) -> Dictionary:
	var duration := maxi(1, int(state.get("wallBreakDuration", 96)))
	var remaining := int(state.get("wallBreakTime", 0))
	var active := remaining > 0
	var progress := clampf(float(duration - remaining) / duration, 0.0, 1.0) if active else 0.0
	var side := int(state.get("wallBreakSide", 1))
	if side == 0: side = 1
	var changed := active and remaining <= duration / 3
	var stage := int(state.get("stage", 0))
	var source := int(state.get("wallBreakSource", stage))
	var target := int(state.get("wallBreakTarget", stage))
	return {"active": active, "progress": progress, "side": side, "source": source, "target": target,
		"changed": changed, "actor": int(state.get("wallBreakActor", 0))}

static func source_camera(state: Dictionary, bounds: Vector2) -> Dictionary:
	var xs: Array = state.get("wallBreakX", [42000, 58000])
	var ys: Array = state.get("wallBreakY", [0, 0])
	var mock := {"players": [{"x": xs[0], "y": ys[0]}, {"x": xs[1], "y": ys[1]}]}
	return ArenaStage.camera(mock, bounds)

static func destination_camera(state: Dictionary, bounds: Vector2) -> Dictionary:
	var shot := describe(state)
	var xs := [42000, 58000] if shot.actor == int(shot.side < 0) else [58000, 42000]
	return ArenaStage.camera({"players": [{"x": xs[0]}, {"x": xs[1]}]}, bounds)

static func draw_background(canvas: Control, state: Dictionary, _reduced: bool) -> void:
	var shot := describe(state)
	# Match the native stage change. The breach dust covers the one cut between
	# complete locations, keeping the floor and parallax intact on either side.
	var camera := destination_camera(state, canvas.size) if shot.changed else source_camera(state, canvas.size)
	var stage: int = shot.target if shot.changed else shot.source
	ArenaStage.draw(canvas, false, stage, camera.center, camera.zoom, camera.lift)
	ArenaStage.draw_boundaries(canvas, stage, camera.zoom, camera.offset)

static func fighter(state: Dictionary, player: int, bounds: Vector2, reduced: bool) -> Dictionary:
	var shot := describe(state)
	var p: float = shot.progress
	var attacker: bool = player == shot.actor
	var floor_y := ArenaStage.floor_line(bounds)
	var final_x := bounds.x * (0.42 if attacker == (shot.side > 0) else 0.58)
	var camera := source_camera(state, bounds)
	var start: Vector2 = camera.offset + Vector2(float(state.wallBreakX[player]) / 100000.0 * bounds.x,
		floor_y - float(state.wallBreakY[player]) / 100000.0 * bounds.x) * camera.zoom
	var destination := destination_camera(state, bounds)
	var finish: Vector2 = destination.offset + Vector2(final_x, floor_y) * destination.zoom
	var point := finish if shot.changed else start
	var phase := -1
	var pose := -1
	var angle := 0.0
	# The receiver hits the wall and leaves along the strike direction. The
	# attacker stays on the ground and changes location under the cut.
	if attacker and not shot.changed and not reduced and p >= 0.27 and int(state.wallBreakY[player]) == 0:
		var character := int(state.players[player].character)
		phase = 5 if FighterArt.catalog().fighters[character].has("ready") else 0
		pose = 0
	if not reduced and not attacker:
		if not shot.changed:
			var launch := smoothstep(0.13, 0.60, p)
			point += Vector2(shot.side * launch * bounds.x * 0.28, -sin(launch * PI) * bounds.y * 0.07)
			if p > 0.13:
				phase = 0
				pose = 9
				angle = shot.side * launch * 0.19
		elif p < 0.91:
			var landing := smoothstep(0.72, 0.91, p)
			point += Vector2(-shot.side * (1.0 - landing) * bounds.x * 0.09, -sin(landing * PI * 0.5 + PI * 0.5) * bounds.y * 0.045)
			phase = 0
			pose = 9 if landing < 0.68 else 11
			angle = shot.side * (1.0 - landing) * 0.12
	return {"position": point, "scale": destination.zoom if shot.changed else camera.zoom,
		"angle": angle, "phase": phase, "pose": pose, "alpha": 1.0}

static func draw_front(canvas: Control, state: Dictionary, reduced: bool) -> void:
	var shot := describe(state)
	var p: float = shot.progress
	var side: int = shot.side
	if not shot.changed:
		draw_fracture(canvas, state, shot, reduced)
	var cover := smoothstep(0.40, 0.61, p) * (1.0 - smoothstep(0.72, 0.88, p))
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.065, 0.05, 0.04, cover))
	var title_alpha := smoothstep(0.03, 0.12, p) * (1.0 - smoothstep(0.30, 0.48, p))
	if title_alpha > 0.0:
		FightHud.stamp(canvas, "WALL BREAK", canvas.size * Vector2(0.5, 0.26), int(clampf(canvas.size.x * 0.035, 24, 46)), ArenaStage.GUILDS[ArenaStage.wall_guild(shot.source, side)].color, title_alpha)
	var arrive := smoothstep(0.76, 0.84, p) * (1.0 - smoothstep(0.95, 1.0, p))
	if arrive > 0.0:
		FightHud.stamp(canvas, ArenaStage.area_name(shot.target).to_upper(), canvas.size * Vector2(0.5, 0.27), int(clampf(canvas.size.x * 0.030, 24, 42)), ArenaStage.area_color(shot.target), arrive)

static func draw_fracture(canvas: Control, state: Dictionary, shot: Dictionary, reduced: bool) -> void:
	var side: int = shot.side
	var p: float = shot.progress
	var camera := source_camera(state, canvas.size)
	var receiver := 1 - int(shot.actor)
	var x: float = camera.offset.x + (canvas.size.x if side > 0 else 0.0) * camera.zoom
	var y_world := ArenaStage.floor_line(canvas.size) - (float(state.wallBreakY[receiver]) + 7300.0) * canvas.size.x / 100000.0
	var y := clampf(camera.offset.y + y_world * camera.zoom, canvas.size.y * 0.20, canvas.size.y * 0.86)
	var origin := Vector2(x, y)
	var ratio := canvas.size.y / 720.0
	var burst := (1.0 - smoothstep(0.0, 0.12, p)) * (0.5 if reduced else 1.0)
	if burst > 0.0:
		canvas.draw_circle(origin, 15 * ratio, Color(1.0, 0.72, 0.39, burst * 0.28), true, -1, true)
		canvas.draw_circle(origin, 5 * ratio, Color(1.0, 0.91, 0.68, burst * 0.88), true, -1, true)
	var crack := smoothstep(0.0, 0.13, p) * (1.0 - smoothstep(0.30, 0.61, p))
	for direction in [-1, 1]:
		canvas.draw_polyline(PackedVector2Array([origin, origin + Vector2(side * 12, direction * 28) * ratio,
			origin + Vector2(side * 8, direction * 58) * ratio, origin + Vector2(side * 41, direction * 105) * ratio]),
			Color(0.09, 0.06, 0.05, crack), 5 * ratio, true)
		canvas.draw_polyline(PackedVector2Array([origin, origin + Vector2(side * 20, direction * 5) * ratio,
			origin + Vector2(side * 39, direction * 32) * ratio, origin + Vector2(side * 67, direction * 39) * ratio]),
			Color(1.0, 0.78, 0.51, crack * 0.8), 2 * ratio, true)
	if reduced: return
	var flight := clampf((p - 0.12) / 0.51, 0.0, 1.0)
	var dust := smoothstep(0.10, 0.25, p) * (1.0 - smoothstep(0.48, 0.65, p))
	var fragments: Array = ArenaStage.GUILDS[ArenaStage.wall_guild(shot.source, side)].debris
	for i in 9:
		var debris := ArenaStage.tile("debris-kit.png", fragments[i % fragments.size()], 4)
		var point := origin + Vector2(-side * flight * (33 + i * 22),
			-flight * (31 + (i % 3) * 32) + flight * flight * (76 + i * 7)) * ratio
		var extent := Vector2(13 + (i % 3) * 5, 18 + (i % 4) * 5) * ratio
		canvas.draw_set_transform(point, side * flight * (i % 3 + 1))
		canvas.draw_texture_rect(debris, Rect2(-extent * 0.5, extent), false, Color(1, 0.89, 0.74, dust))
	canvas.draw_set_transform(Vector2.ZERO)
