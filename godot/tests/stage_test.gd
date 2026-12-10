extends SceneTree

const Fixture = preload("res://tests/stage_fixture.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok: failures += 1; printerr(message)
func _initialize() -> void: call_deferred("run")

func run() -> void:
	var model := LegacyFixture.create()
	var defaults := model.data()
	check(defaults.schema == 27 and defaults.recoveryRules.wallBreakFrames == 96 and defaults.recoveryRules.wallThreshold == 2400,
		"New wall timing or threshold missing")
	var legacy := defaults.duplicate(true)
	legacy.schema = 11
	legacy.coreVersion = 11
	LegacyFixture.strip_extensions(legacy)
	for character in legacy.characters: character.moves.resize(32)
	legacy.recoveryRules.wallBreakFrames = 91
	legacy.characters[5].moves[0].damage = 133
	check(model.load_data(legacy).is_empty() and model.data().recoveryRules.wallBreakFrames == 91 and model.move(5, 0).damage == 133, "Stage migration changed authored tuning")
	model.load_data(defaults)
	var old_snapshot := model.core.snapshot()
	old_snapshot.encode_s32(old_snapshot.size() - 4, 11)
	var hash_before := model.state_hash()
	check(not model.core.restore(old_snapshot) and model.state_hash() == hash_before, "Old snapshot version was accepted or changed live state")
	var bounds := Vector2(1404, 722)
	# Smoke's corner juggle previously froze here: modulo rounded a tile seam
	# to 1024 and the draw loop kept emitting zero-height rectangles.
	var seam_bounds := Vector2(1280, 598)
	var seam_state := {"players": [{"x": 88000, "y": 0}, {"x": 97100, "y": 14671}]}
	var seam_camera := ArenaStage.camera(seam_state, seam_bounds)
	var seam_factor: float = seam_bounds.x / 1000.0 * seam_camera.zoom * 0.34
	var seam_ground: float = seam_camera.offset.y + ArenaStage.floor_line(seam_bounds) * seam_camera.zoom
	for side in [-1, 1]:
		var rect := ArenaStage.wall_rect(seam_bounds, side, seam_camera.zoom, seam_camera.offset)
		if rect.size.x <= 0: continue
		var origin := Vector2(450.0 - rect.size.x / seam_factor if side < 0 else 62.0, 472.0 - seam_ground / seam_factor)
		var tiles := ArenaStage.wall_surface_tiles(rect, origin, seam_factor, Vector2(512, 512))
		var area := 0.0
		check(tiles.size() > 0 and tiles.size() <= 16, "Wall seam creates excessive tiles")
		for i in range(0, tiles.size(), 2):
			check(tiles[i].has_area() and rect.grow(0.001).encloses(tiles[i]), "Wall tile is empty or leaves its border")
			check(Rect2(0, 0, 512, 512).grow(0.001).encloses(tiles[i + 1]), "Wall UV extends outside texture")
			area += tiles[i].get_area()
		check(absf(area - rect.get_area()) < 0.1, "Wall tiles leave gaps or overlap at the seam")
	for path in ArenaStage.asset_paths():
		var texture := load(path) as Texture2D
		check(texture != null and texture.get_size() == Vector2(1536, 1024), "Missing generated plane: " + path)
	var shifts := []
	for depth in ArenaStage.DEPTHS:
		var left := ArenaStage.layer_rect(bounds, Vector2(1536, 1024), depth, 0.32, 1.19)
		var right := ArenaStage.layer_rect(bounds, Vector2(1536, 1024), depth, 0.68, 1.19)
		check(left.position.x <= 0 and right.end.x >= bounds.x, "Camera exposed a layer edge")
		shifts.append(left.position.x - right.position.x)
	check(shifts[0] > 0 and shifts[0] < shifts[1] and shifts[1] < shifts[2], "Depths do not scroll independently")
	for zoom in [0.8, 1.2, 2.3, 2.5]:
		for side in [-1, 1]:
			var offset := Vector2(bounds.x * 0.1, 0) if side < 0 else Vector2(bounds.x * (0.9 - zoom), 0)
			var wall := ArenaStage.wall_rect(bounds, side, zoom, offset)
			check(wall.position.y == 0 and wall.size.y == bounds.y, "Wall leaves a vertical gap")
			check((wall.position.x == 0 if side < 0 else wall.end.x == bounds.x) and wall.size.x > 0, "Wall does not fill the outer screen border")
	for character in FighterArt.catalog().fighters.size():
		var reel := FighterArt.sheet(character, "wall_reel")
		check(reel.frames.size() == 6, "Missing character reel drawings")
		var regions: Array[Rect2] = []
		for key in reel.frames.size():
			var cel := FighterArt.texture(character, "wall_reel", key)
			check(cel.atlas != null and Rect2(Vector2.ZERO, cel.atlas.get_size()).encloses(cel.region) and cel.region not in regions, "Invalid wall reel atlas region")
			regions.append(cel.region)
	for pitch in ArenaStage.PITCHES.size():
		for side in [1, -1]:
			check_route(model, pitch, side, bounds)
	await check_picker()
	# The dummy audio mixer retires the last rematch theme asynchronously.
	await create_timer(0.2).timeout
	print("Three guild pitches, six playable ends, parallax and rollback: ", failures, " failures")
	quit(int(failures != 0))

func check_route(model: CombatModel, pitch: int, side: int, bounds: Vector2) -> void:
	Fixture.configure(model, pitch)
	Fixture.approach(model, side)
	check(Fixture.splat(model, side), "Approach failed to splat")
	check(Fixture.breach(model, side), "Follow-up failed to break")
	if model.state().wallBreakTime <= 0: return
	var state := model.state()
	var shot := StageTravel.describe(state)
	check(shot.source == pitch * 3 and shot.target == pitch * 3 + (1 if side > 0 else 2), "Wrong adjoining arena")
	var origin: PackedByteArray = model.core.snapshot()
	var positions: Array = state.wallBreakX.duplicate()
	var landing := {}
	var last_receiver := Vector2.ZERO
	var peak_height := 0.0
	var touchdown_x := Vector2.ZERO
	var last_skid_x := Vector2.ZERO
	var down_ticks := 0
	var saw_adjoining := false
	for tick in int(state.wallBreakDuration):
		var now := model.state()
		var travel := StageTravel.describe(now)
		check(travel.source == shot.source and travel.target == shot.target, "Route changed across reset")
		check(now.wallBreakX == positions and now.remaining == state.remaining, "Travel lost origin or advanced round timer")
		var attacker := StageTravel.fighter(now, shot.actor, bounds, false)
		var steady := StageTravel.fighter(now, shot.actor, bounds, true)
		var view := StageTravel.compose(now, bounds, false)
		var quiet := StageTravel.compose(now, bounds, true)
		var receiver := StageTravel.fighter(now, 1 - int(shot.actor), bounds, false, view)
		if view.pan > 0.0 and view.pan < 1.0:
			var field := ArenaStage.layer_rect(bounds, ArenaStage.PLATE_SIZE, ArenaStage.DEPTHS[2], view.depart.center, view.zoom)
			var from := ArenaStage.floor_rows(bounds, view.depart.center, view.zoom) - Vector3(view.row_travel) * float(view.pan)
			var to := ArenaStage.floor_rows(bounds, view.arrive.center, view.zoom) + Vector3(view.row_travel) * (1.0 - float(view.pan))
			var gap := Vector3.ONE * field.size.x - (to - from) * float(side)
			check(gap.distance_to(Vector3.ONE * field.size.x * ArenaStage.TRAVEL_EDGE_FADE) < 0.01, "Adjoining pitch strips lost their overlap")
		if int(state.wallBreakY[shot.actor]) == 0:
			check(absf(attacker.position.y - view.ground) < 0.01 and absf(steady.position.y - quiet.ground) < 0.01, "Grounded attacker left the floor")
		check(quiet.pan == float(travel.progress >= StageTravel.STEADY_CUT), "Reduced motion added a camera sweep")
		var quiet_receiver := StageTravel.fighter(now, 1 - int(shot.actor), bounds, true, quiet)
		var skid_x := Vector2(receiver.position.x, quiet_receiver.position.x)
		if tick >= 48 and tick < 55:
			check(receiver.reel_key == 5 and quiet_receiver.reel_key == 5, "Missing landing drawing")
			check((attacker.position.x - bounds.x * 0.5) * side < -bounds.x and attacker.run_key < 0, "Attacker entered before touchdown")
		if tick == 48: touchdown_x = skid_x
		if tick >= 48 and tick < 83:
			check(absf(receiver.position.y - view.ground) < 0.01 and absf(quiet_receiver.position.y - quiet.ground) < 0.01, "Skid lifted off the floor")
			if tick > 48:
				var forward := (skid_x - last_skid_x) * side
				check(forward.x > 0.0 and forward.y > 0.0, "Ground skid stopped or reversed early")
			last_skid_x = skid_x
			if receiver.phase == FighterArt.PHASES.find("knockdown_back") and receiver.pose == 0: down_ticks += 1
		if tick == 55: check(attacker.run_key == 0 and (attacker.position.x - bounds.x * 0.5) * side < -bounds.x, "Run-in must start offscreen after landing")
		if tick == 83:
			var distance := (skid_x - touchdown_x) * side / bounds.x
			check(distance.x >= 0.299 and distance.y >= 0.219 and down_ticks >= 27, "Skid or prone hold was shortened")
			check(receiver.pose == 1, "Defender should begin getting up after the skid")
		if tick == 95: check(attacker.run_key < 0 and receiver.reel_key < 0 and receiver.phase < 0, "Fighters did not settle before control")
		check(view.floor_travel * side > 0.0 and view.mid_travel * side > 0.0, "Pan went against the broken side")
		if not travel.changed and view.pan > 0.25 and view.pan < 0.9: saw_adjoining = true
		if tick > 0: check(receiver.position.distance_to(last_receiver) < bounds.x * 0.065, "Receiver jumped between districts")
		last_receiver = receiver.position
		peak_height = maxf(peak_height, view.ground - receiver.position.y)
		for player in 2:
			var presentation := StageTravel.fighter(now, player, bounds, false)
			check(is_finite(presentation.position.x) and is_finite(presentation.scale), "Non-finite presentation")
			if tick == 0:
				var origin_camera := ArenaStage.camera(state, bounds)
				var expected: Vector2 = origin_camera.offset + Vector2(state.players[player].x * bounds.x / 100000.0, ArenaStage.floor_line(bounds) - state.players[player].y * bounds.x / 100000.0) * origin_camera.zoom
				check(presentation.position.distance_to(expected) < 0.1, "Travel jumps away from the gameplay camera")
			if tick == int(state.wallBreakDuration) - 1:
				landing[player] = presentation
				landing[player + 2] = StageTravel.fighter(now, player, bounds, true)
		model.step(1 | 16, 2 | 32)
	check(saw_adjoining and peak_height > bounds.y * 0.11, "Missing visible crossing or airborne receiver")
	var final_hash: int = model.core.checksum()
	var fighters: Array = model.state().players
	check(absi(int(fighters[0].x) - int(fighters[1].x)) == 16000, "Wrong restart distance")
	check(int(fighters[0].x) + int(fighters[1].x) == (150000 if side > 0 else 50000), "Wrong restart midpoint")
	for player in 2:
		check(fighters[player].x == state.wallBreakLandingX[player], "Presentation disagrees with the combat restart")
	var camera := ArenaStage.camera(model.state(), bounds)
	for player in 2:
		var expected: Vector2 = camera.offset + Vector2(model.state().players[player].x * bounds.x / 100000.0, ArenaStage.floor_line(bounds)) * camera.zoom
		check(landing[player].position.distance_to(expected) < 0.1 and absf(landing[player].scale - camera.zoom) < 0.001, "Landing jumps when gameplay resumes")
		check(landing[player + 2].position.distance_to(expected) < 0.1 and absf(landing[player + 2].scale - camera.zoom) < 0.001, "Reduced-motion landing jumps when gameplay resumes")
	check(model.core.restore(origin), "Travel snapshot rejected")
	for _tick in int(state.wallBreakDuration): model.step(1 | 16, 2 | 32)
	check(model.core.checksum() == final_hash, "Travel rollback diverged")
	var venue: Dictionary = ArenaStage.PITCHES[pitch]
	var end_id: String = venue.left if side < 0 else venue.right
	check(ArenaStage.wall_guild(shot.source, side) == end_id and ArenaStage.area_name(shot.target) == ArenaStage.GUILDS[end_id].end, "Room and wall identify different guilds")
	check(ArenaStage.camera(model.state(), bounds, true) == camera, "Reduced motion changes essential fighter framing")
	model.reset()
	check(model.state().stage == pitch * 3, "Practice reset lost the selected pitch")

func check_picker() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.motion.instant = true
	for pitch in ArenaStage.PITCHES.size():
		var activity: String = ["local", "training", "development"][pitch]
		game.choose_activity(activity)
		if activity == "local": game.confirm_sides()
		var selection: FighterSelect = game.menus.selection
		check(selection.pitch_choice.item_count == 3, "Missing pitch selector")
		selection.pitch_choice.select(pitch)
		selection.pitch_choice.item_selected.emit(pitch)
		var midfield := pitch * CombatModel.AREAS_PER_PITCH
		check(selection.field_textures.size() == ArenaStage.LAYERS.size(), "Pitch backdrop is missing layers")
		for layer in selection.field_textures.size():
			check(selection.field_textures[layer] == ArenaStage.texture(ArenaStage.plane_file(midfield, layer)), "Picker backdrop does not show the selected midfield")
		game.confirm_selection()
		await game.wait_for_match_entry()
		check(game.model.state().stage == midfield and game.match_entry.entrance.stage == midfield, "Fighter select, entrance and live pitch disagree")
		game.reset_round()
		check(game.model.state().stage == midfield, "Round reset lost the pitch")
	game.choose_activity("local")
	game.confirm_sides()
	game.menus.selection.pitch_choice.select(2)
	game.confirm_selection()
	await game.wait_for_match_entry()
	game.next_scrum()
	await game.wait_for_match_entry()
	check(game.model.state().stage == 6, "Next Scrum lost Tideforge")
	game.match_score.record(0)
	game.match_score.record(0)
	game.show_screen("results", true)
	game.menu_action("rematch")
	check(game.screen == "play" and game.model.state().stage == 6, "Instant rematch lost Tideforge")
	game.queue_free()
	await process_frame
	await process_frame
