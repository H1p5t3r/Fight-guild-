extends SceneTree

# Play real inputs through the current Workshop build. Capture with --write-movie.
const CASES := [
	["CROWN SPLIT", "214S then 2K   /   airborne overhead", 5, 30, 14600, 1],
	["CROWN SPLIT", "Blocked   /   Fillet lands at −12", 5, 30, 14600, -1],
	["ANKLE SLICE", "214S then wait   /   sliding low", 5, 29, 14200, 1],
	["DIVING CUT", "214S then K   /   early diving strike", 5, 36, 14000, 1],
	["EMPTY LANDING", "214S then P   /   empty landing", 5, 35, 16800, 1],
	["TIDEBREAK", "236P   /   full travel", 4, 15, 40700, 1],
	["TIDEBREAK", "Point-blank hit   /   first crest", 4, 15, 7300, -1],
	["TIDEBREAK", "Long-range hit   /   fifth crest", 4, 15, 32400, 1],
	["TIDEBREAK", "Blocked   /   backwash at the guard", 4, 15, 20800, -1, true],
]

var model := CombatModel.new()
var arena: Control
var sound := CombatAudio.new()
var caption := Label.new()
var failure := false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var batch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	var error := model.load_file("res://data/workshop/" + str(batch.file))
	if not error.is_empty():
		printerr(error)
		quit(1)
		return
	root.size = Vector2i(960, 540)
	arena = preload("res://scripts/arena.gd").new()
	root.add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arena.diagnostics = false
	root.add_child(sound)
	caption.position = Vector2(23, 102)
	caption.add_theme_font_override("font", CombatTypography.FONT)
	caption.add_theme_font_size_override("font_size", 17)
	caption.add_theme_constant_override("outline_size", 7)
	root.add_child(caption)
	await process_frame
	for take in CASES:
		var character := int(take[2])
		if "--tidebreak" in OS.get_cmdline_user_args() and character != 4: continue
		var branch := int(take[3])
		var facing := int(take[5])
		var distance := int(take[4])
		var defended: bool = (branch == 30 and facing == -1) or (take.size() > 6 and take[6] == true)
		model.reset([character, 9-character])
		model.core.preview_place(0, 50000-facing*distance/2, 0, 0)
		model.core.preview_place(1, 50000+facing*distance/2, 0, 0)
		sound.silence()
		caption.text = str(take[0]) + "\n" + str(take[1])
		var saw_drawing := false
		var saw_active := false
		var saw_landing := false
		var guarded := false
		var top_phase := -1
		var wash_ticks := 0
		var last_crest := PackedByteArray()
		var last_center := 0
		var water_contact := false
		for tick in 102:
			var actor: Dictionary = model.state().players[0]
			var button := 0
			var dir := 2 if (character == 4) == (facing > 0) else 1
			match tick:
				12: button = 4
				13: button = 4 | dir
				14: button = dir | (16 if character == 4 else 64)
				22:
					if branch == 30: button = 4 | 32
					elif branch == 36: button = 32
					elif branch == 35: button = 16
			var guard := 1 if defended and int(actor.move) == 30 and int(actor.age) >= 14 else 0
			if character == 4 and defended: guard = 4 | (2 if facing > 0 else 1)
			model.step(button, guard)
			if DisplayServer.get_name() == "headless" and tick in [18, 22, 34, 46, 60]:
				var snapshot := model.core.snapshot()
				var hash_before := model.state_hash()
				if not model.core.restore(snapshot) or model.state_hash() != hash_before:
					printerr(take[0], " snapshot failed on review tick ", tick)
					failure = true
			var state := model.state()
			var f: Dictionary = state.players[0]
			var opponent: Dictionary = state.players[1]
			arena.refresh(model, state, false, false)
			sound.consume(model, model.frame()-1, DisplayServer.get_name() != "headless")
			if int(f.move) == branch:
				saw_drawing = saw_drawing or arena.sprites[0].get_meta("phase", "") == "kit_specials"
				if branch == 30 and int(f.age) >= 16 and int(f.age) <= 18:
					saw_active = true
					failure = failure or int(f.y) <= 0
				if branch == 30 and int(f.age) >= 23 and int(f.y) == 0: saw_landing = true
			if int(opponent.guarding) and int(opponent.blockAdvantage) == -12: guarded = true
			if character == 4:
				for event in model.cues.events_at(int(state.frame) - 1):
					if int(event.kind) in [1, 2] and int(event.get("flags", 0)) & 1:
						water_contact = true
						if int(event.kind) == 2: guarded = true
				var pool := model.cues.tidebreak_wash_at(int(state.frame))
				if not pool.is_empty():
					failure = failure or pool.size() != 1 or int(pool[0].age) != wash_ticks
					wash_ticks += 1
			for shot in state.projectiles:
				top_phase = maxi(top_phase, (int(shot.age)-1)/6)
				if int(shot.life) == 2 and distance == 40700 and DisplayServer.get_name() == "headless":
					last_crest = model.core.snapshot()
					last_center = int(shot.x)
			await process_frame
		var health := int(model.state().players[1].health)
		if not saw_drawing or (branch == 30 and (not saw_active or not saw_landing or (defended and not guarded))):
			failure = true
		if branch == 35 or distance == 40700:
			failure = failure or health != 1000
		else:
			failure = failure or health >= 1000
		if character == 4:
			var whiff := distance == 40700
			failure = failure or (whiff and (top_phase != 4 or wash_ticks != 9)) or (not whiff and wash_ticks != 0)
			failure = failure or water_contact == whiff or guarded != defended
			if whiff and DisplayServer.get_name() == "headless": check_last_crest(last_crest, last_center)
		print(take[0], " / final HP ", health, " / cel ", saw_drawing, " / guard ", guarded, " / crest ", top_phase)
	sound.silence()
	arena.queue_free()
	sound.queue_free()
	caption.queue_free()
	await process_frame
	await process_frame
	print("Fillet and Shark kit presentation: %d failures" % int(failure))
	quit(1 if failure else 0)

# Replay a clean expiry, then replace the same prediction with a last-tick hit.
func check_last_crest(snapshot: PackedByteArray, center: int) -> void:
	if snapshot.is_empty() or not model.core.restore(snapshot):
		failure = true
		return
	for tick in 12:
		model.step(0, 0)
		var wash := model.cues.tidebreak_wash_at(model.frame())
		if tick >= 1 and tick <= 9:
			if wash.size() != 1 or int(wash[0].age) != tick - 1: failure = true
		elif not wash.is_empty(): failure = true
	if not model.core.restore(snapshot):
		failure = true
		return
	model.core.preview_place(1, center, 0, 0)
	for _tick in 25:
		model.step(0, 0)
		if not model.cues.tidebreak_wash_at(model.frame()).is_empty(): failure = true
	if int(model.state().players[1].health) >= 1000: failure = true
