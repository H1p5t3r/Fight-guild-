extends SceneTree

const CHORD := 256 | 16 # Drive + Punch
var model := CombatModel.new()
var arena = preload("res://scripts/arena.gd").new()
var failures := 0
var checks := 0
var output := ""
var marks := {}
var pixels := {}

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr(message)

func refresh() -> Dictionary:
	var state := model.state()
	arena.refresh(model, state, false, false)
	return state

func capture(key: String, count: int, player: int) -> void:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	var point: Vector2 = arena.sprites[player].position
	var size_world: float = arena.size.x / 1000.0 * arena.camera_zoom
	var fighter: Dictionary = arena.view.players[player]
	var tick := int(fighter.age) if int(fighter.burstTime) > 0 else -1
	var sounds := []
	for cue in model.cues.events_at(model.frame() - 1):
		sounds.append_array(CombatAudio.layers(cue))
	marks[key].append([snappedf(point.x, 0.01), snappedf(point.y, 0.01), snappedf(size_world, 0.001), tick, sounds,
		fighter.y, fighter.burstTime, arena.view.players[1-player].stun, fighter.health, fighter.burstAirBlocked, arena.view.hitstop])
	check(im.save_jpg(output.path_join("%s-%02d.jpg" % [key, count]), 0.93) == OK, "Could not write review frame")

func validate_anchor(character: int, sprite: Sprite2D, cue: Dictionary) -> void:
	var tex := sprite.texture as AtlasTexture
	var loc := (Vector2(cue.center) - sprite.position) / sprite.scale - sprite.offset
	var clip: Dictionary = CombatBurst.catalog.fighters[character]
	var expected_scale: float = arena.size.x / 1000.0 * arena.camera_zoom / float(CombatBurst.catalog.pixels_per_unit)
	check(sprite.scale.abs().is_equal_approx(Vector2.ONE * expected_scale), "Burst changed a fighter's proportions or zoom")
	check(sprite.offset == -Vector2(CombatBurst.catalog.sole[0], CombatBurst.catalog.sole[1]), "A foot origin moved between Burst drawings")
	if sprite.get_meta("burst_cel") == 1:
		check(clip.centers[1][1] - clip.centers[0][1] >= 15.0, "The coil did not lower the torso at game scale")
	if not pixels.has(character):
		var image := Image.new()
		check(image.load_webp_from_buffer(FileAccess.get_file_as_bytes(CombatBurst.DIRECTORY + str(clip.file))) == OK, "Cannot decode Burst artwork")
		pixels[character] = image
	var art: Image = pixels[character]
	check(Rect2(Vector2.ZERO, tex.region.size).has_point(loc), "Ring origin left the fighter's drawing")
	var pigment := art.get_pixelv(Vector2i(tex.region.position + loc))
	check(pigment.a > 0.60, "%s cel %s has its ring centered in empty space" % [clip.file, sprite.get_meta("burst_cel")])

func scenario(character: int, owner: int, defensive: bool) -> void:
	var kind := 1 if defensive else 2
	var characters := [1, 1]
	characters[owner] = character
	model.reset(characters)
	model.core.preview_place(0, 46000, 0, 0)
	model.core.preview_place(1, 53200, 0, 0)
	var state := refresh()
	check(arena.burst_scoreboard.charge_columns == [BurstScoreboard.COLUMNS.size()-1, BurstScoreboard.COLUMNS.size()-1], "New Scrum review did not start full")
	var record := not output.is_empty() and owner == (1 if defensive else 0)
	var key := "%s-%s" % [CombatModel.CHARACTERS[character].to_lower(), "blue" if defensive else "gold"]
	if record: marks[key] = []
	if defensive:
		model.core.preview_begin(1-owner, 0)
		for i in 45:
			model.step(0, 0)
			if model.state().players[owner].stun > 0: break
		state = refresh()
		check(state.players[owner].stun > 0, "Expected a real strike before defensive Burst")
	if record: await capture(key, 0, owner)
	model.step(CHORD if owner == 0 else 0, CHORD if owner == 1 else 0)
	var seen := {}
	var contact := false
	var previous_time := -1
	var previous_cel := -1
	var saved := PackedByteArray()
	var at_contact: Vector2
	var contact_hash := 0
	for i in 56:
		state = refresh()
		var f: Dictionary = state.players[owner]
		var sprite: Sprite2D = arena.sprites[owner]
		var cel: int = sprite.get_meta("burst_cel")
		if f.burstTime > 0:
			check(f.burstKind == kind and arena.burst_cues.size() == 1 and cel >= 0, "Missing Burst drawing or wrong colorway")
			if arena.burst_cues.size() != 1: return
			var cue: Dictionary = arena.burst_cues[0]
			if not seen.has(cel): validate_anchor(character, sprite, cue)
			seen[cel] = true
			check(arena.burst_scoreboard.charge_columns[owner] == 0, "Lamps did not empty on activation")
			if f.burstTime == previous_time: check(cel == previous_cel, "Pose advanced during hitstop")
			if int(cue.tick) == CombatBurst.IMPACT_TICK:
				check(cel == 3 and state.players[1-owner].stun > 0, "Release pose missed the actual pulse")
				if not contact:
					saved = model.core.snapshot()
					at_contact = cue.center
					contact_hash = model.state_hash()
				contact = true
			previous_time = f.burstTime
			previous_cel = cel
		else:
			check(cel == -1 and arena.burst_cues.is_empty(), "Burst leaked into recovery or guard")
		if f.burstTime and f.age >= 2 and f.age <= 6:
			check(cel == 1, "The new curl must be visible for five live frames before release")
		if record: await capture(key, i+1, owner)
		model.step(0, 0)
	check(seen.size() == CombatBurst.catalog.fighters[character].ticks.size() and contact, "Clip did not expose all authored drawings")
	if not saved.is_empty():
		check(model.core.restore(saved), "Mid-release restore failed")
		refresh()
		check(model.state_hash() == contact_hash and at_contact.is_equal_approx(arena.burst_cues[0].center), "Rollback changed Burst origin")

func block_punish(character: int, opponent: int, height: int, owner: int) -> void:
	var participants := [character, opponent] if owner == 0 else [opponent, character]
	model.reset(participants)
	model.core.preview_place(0, 47000, height if owner == 0 else 0, 0)
	model.core.preview_place(1, 52300, height if owner == 1 else 0, 0)
	var defender_back := 2 if owner == 0 else 1
	var own_back := 1 if owner == 0 else 2
	var key := "blocked-air" if height else "blocked-ground"
	var record := not output.is_empty() and owner == 0 and ((character == 4 and opponent == 1 and not height) or (character == 2 and opponent == 5 and height))
	var state := refresh()
	if record:
		marks[key] = []
		await capture(key, 0, owner)
	var pulse := false
	var landed := false
	var heavy := false
	var punished := false
	for i in 68:
		var before := state
		var source_input := CHORD if i == 0 else own_back
		var defender_input := 4 | defender_back if not pulse else 0
		var f: Dictionary = state.players[owner]
		var punish_now: bool = (landed and f.burstTime == 26) if height else (pulse and f.burstTime == 40)
		if punish_now and not heavy:
			defender_input = 128 # A fresh standing Heavy Slash, delayed after guard.
			heavy = true
		model.step(source_input if owner == 0 else defender_input, defender_input if owner == 0 else source_input)
		state = refresh()
		f = state.players[owner]
		var blocker: Dictionary = state.players[1-owner]
		if not pulse and f.age == CombatModel.BURST_STARTUP and f.burstTime > 0:
			pulse = true
			check(blocker.guarding and blocker.stun == 6 and arena.sprites[owner].get_meta("burst_cel") == 3,
				"Real match missed the shared eighth-frame block or its release drawing")
			check(f.burstAirBlocked if height else (f.burstTime == 51 and blocker.blockAdvantage == -45), "Wrong block penalty")
			var lab := TrainingLab.new()
			var raw := Vector2i(source_input, defender_input) if owner == 0 else Vector2i(defender_input, source_input)
			lab.observe(model, before, raw)
			var trace: Array = lab.trace.back().players
			check(trace[owner].contact and trace[owner].phase == "ACTIVE" and trace[owner].moveName == "Burst", "Frame lab missed Burst contact")
			check(trace[1-owner].airBurstBlock if height else trace[1-owner].advantage == -45, "Frame lab reported the wrong block recovery")
			var snapshot := model.core.snapshot()
			var fingerprint := model.state_hash()
			model.step(0, 0)
			check(model.core.restore(snapshot) and model.state_hash() == fingerprint, "Guarded Burst rollback rejected")
			state = refresh()
		if height and pulse and not landed and f.y == 0:
			landed = true
			check(f.burstAirBlocked and f.burstTime == 30 and TrainingLab.phase(model, f) == "LAND", "First grounded frame lost the air penalty")
			check(model.core.restore(model.core.snapshot()), "Touchdown snapshot rejected")
		if blocker.get("hitNotice", 0) == 4 and f.health < 1000:
			punished = true
		if record: await capture(key, i+1, owner)
	check(pulse and heavy and punished, "Actual workshop standing heavy failed to punish %s / %s at height %d" % [character, opponent, height])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--output"):
		output = args[args.find("--output") + 1]
		DirAccess.make_dir_recursive_absolute(output)
	root.add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arena.diagnostics = false
	arena.round_label = "SCRUM 1"
	await process_frame
	var batch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	check(model.load_file("res://data/workshop/" + str(batch.file)).is_empty(), "Workshop combat data failed to load")
	for character in 6:
		for owner in 2:
			for defensive in [false, true]:
				await scenario(character, owner, defensive)
		for opponent in 6:
			await block_punish(character, opponent, 0, (character + opponent + 1) % 2)
		await block_punish(character, (character+3) % 6, 12500, 0)
	model.reset([4, 3])
	model.core.preview_place(0, 43000, 14500, 0)
	model.core.preview_place(1, 57000, 11000, 0)
	model.step(CHORD, CHORD)
	var airborne := refresh()
	check(arena.burst_cues.size() == 2 and airborne.players[0].y > 0 and airborne.players[1].y > 0, "Airborne simultaneous Bursts need two independent origins")
	if arena.burst_cues.size() == 2:
		for p in 2: validate_anchor(int(airborne.players[p].character), arena.sprites[p], arena.burst_cues[p])
		check(arena.burst_cues[0].center != arena.burst_cues[1].center, "Airborne rings shared an origin")
	# Drive real gauge depletion/recharge, then exercise the red X at partial charge.
	model.reset([0, 2])
	model.step(CHORD, 0)
	for i in 1730: model.core.step(0, 0, true)
	refresh()
	var partial: int = arena.burst_scoreboard.charge_columns[0]
	check(partial > 0 and partial < BurstScoreboard.COLUMNS.size()-1, "Partial gauge did not light an intermediate column")
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("scoreboard.png"))
	model.core.preview_begin(1, CombatModel.MOVE_IDS.find("6P+K"))
	refresh()
	check(arena.burst_scoreboard.locked and arena.burst_scoreboard.charge_columns[0] == partial, "Lockout changed or concealed charge state")
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("lockout.png"))
		var trace := FileAccess.open(output.path_join("marks.json"), FileAccess.WRITE)
		trace.store_string(JSON.stringify(marks))
	print("Burst presentation: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
