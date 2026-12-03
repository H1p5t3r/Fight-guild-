extends SceneTree

class Recorder extends CombatAudio:
	var heard: Array = []
	func play_cue(cue: Dictionary) -> void: heard.append(cue.duplicate(true))

var failures := 0
func check(value: bool, message: String) -> void:
	if not value: failures += 1; printerr(message)

func _initialize() -> void:
	call_deferred("run")

func fixture() -> CombatModel:
	var model := LegacyFixture.create()
	var data := model.data()
	data.characters[5].moves[0].reach = 40000
	data.characters[5].moves[0].hitstop = 8
	data.characters[5].moves[0].pushback = 0
	check(model.load_data(data).is_empty(), "Feedback fixture rejected")
	model.reset([5, 4])
	return model

func check_burst_feedback() -> void:
	var model := CombatModel.new()
	model.reset([3, 5])
	model.core.preview_place(0, 44000, 0, 0)
	model.core.preview_place(1, 54000, 0, 0)
	var initial := model.state()
	check(not initial.burstLocked and initial.players[0].burstCharge == CombatModel.BURST_MAX, "Full Burst unavailable at round start")
	model.step(256 | 16, 0)
	var state := model.state()
	check(state.players[0].burstKind == 2 and state.players[0].burstTime == CombatModel.BURST_DURATION - 1 and state.players[0].burstCharge == 0, "Gold Burst unavailable in native match state")
	var emitted := model.cues.events_at(0)
	check(emitted.size() == 1 and emitted[0].kind == 14 and model.cues.visible_at(1).is_empty(), "Burst activation leaked a strike spark")
	if not emitted.is_empty():
		var sound := CombatAudio.layers(emitted[0])
		check(sound.size() == 1 and sound[0].file == "burst_intake.wav" and ResourceLoader.exists(CombatAudio.DIRECTORY + str(sound[0].file)), "Missing Burst startup intake")
	var before := model.core.snapshot()
	for tick in CombatModel.BURST_STARTUP - 1: model.step(0, 0)
	var release := model.cues.events_at(model.frame()-1).filter(func(c: Dictionary) -> bool: return c.get("motion_sound") == "burst_gold")
	check(release.size() == 1 and CombatAudio.layers(release[0])[0].file == "burst_gold.wav", "Gold ring missed the active tick")
	var resolved := model.state_hash()
	check(model.state().players[0].momentum == 10000 and model.state().players[1].health == 1000, "Clean Gold reward missing")
	check(model.core.restore(before), "Mid-Burst snapshot rejected")
	for tick in CombatModel.BURST_STARTUP - 1: model.step(0, 0)
	check(model.state_hash() == resolved, "Mid-Burst replay diverged")
	var replayed := model.cues.events_at(model.frame()-1).filter(func(c: Dictionary) -> bool: return c.get("motion_sound") == "burst_gold")
	check(replayed == release, "Rollback duplicated or changed the ring")
	model.reset([3, 5], [false, false], true)
	check(model.state().players[0].burstCharge == 0, "Next Scrum refilled spent Burst")
	model.core.preview_begin(1, CombatModel.MOVE_IDS.find("6P+K"))
	check(model.state().burstLocked, "A live throw failed to expose its lockout to the HUD")

func check_motion_feedback() -> void:
	var model := CombatModel.new()
	model.reset([4, 1])
	model.core.preview_place(0, 10000, 0, 0)
	model.core.preview_place(1, 90000, 0, 0)
	model.step(256 | 16, 0)
	for tick in 34: model.step(0, 0)
	var heard := []
	for frame in model.frame():
		for cue in model.cues.events_at(frame):
			if cue.has("motion_sound"): heard.append([frame, cue.motion_sound])
	check(heard == [[7, "burst_gold"]], "A whiffed Burst must release exactly once on F8")
	model.reset([4, 1])
	model.core.preview_place(0, 47000, 0, 0)
	model.core.preview_place(1, 53500, 0, 0)
	model.core.preview_begin(1, 0)
	for tick in 45:
		model.step(0, 0)
		if model.core.read_value(0, 6) > 0: break
	model.step(256 | 16, 0)
	for tick in 50: model.step(0, 0)
	var rings := 0
	for frame in model.frame():
		for cue in model.cues.events_at(frame):
			if cue.get("motion_sound") == "burst_blue": rings += 1
	check(rings == 1, "Blue Burst should release once across hitstop and recovery")

func run() -> void:
	check_burst_feedback()
	check_motion_feedback()
	var model := fixture()
	var audio := Recorder.new()
	root.add_child(audio)
	var session := RollbackSession.new(model)
	for frame in 8:
		session.submit(0, frame, 16 if frame == 0 else 0)
		session.advance()
	check(model.cues.frames.values().any(func(f: Dictionary) -> bool: return f.events.any(func(c: Dictionary) -> bool: return c.kind == 1)), "Predicted contact was not recorded")
	audio.consume(model, -1, true)
	check(audio.heard.is_empty(), "Predicted hit played before confirmation")
	for frame in 8: session.submit(1, frame, 2)
	check(session.rollbacks > 0 and session.error.is_empty(), "Late guard did not replay")
	audio.consume(model, 7, true)
	check(not audio.heard.any(func(c: Dictionary) -> bool: return c.kind == 1), "Corrected false hit still played")
	check(audio.heard.any(func(c: Dictionary) -> bool: return c.kind == 2), "Confirmed guard sound missing")
	var count := audio.heard.size()
	for _tick in 10: audio.consume(model, 7, true)
	check(audio.heard.size() == count, "Repeated render/confirmation replayed sound")
	var live := model.cues.visible_at(model.frame())
	check(live.size() == 1 and live[0].kind == 2 and live[0].age == 0, "Rollback kept a false hit or hitstop aged the flash")
	for frame in range(8, 15):
		session.submit(0, frame, 0); session.submit(1, frame, 2); session.advance()
	audio.consume(model, 14, false)
	count = audio.heard.size()
	audio.consume(model, 14, true)
	check(audio.heard.size() == count, "Menu/pause resume replayed muted events")
	model.reset([5, 4])
	for frame in 6: model.step(16 if frame == 0 else 0, 0)
	audio.consume(model, model.frame() - 1, true)
	check(audio.heard.size() > count and audio.heard[-1].kind == 1, "New round lost its first contact")
	var sounds := {}
	for character in 6:
		for move in CombatModel.MOVE_IDS.size():
			for kind in range(1, 13):
				var sound := CombatAudio.sound_for({"character": character, "move": move, "kind": kind})
				sounds[sound] = true
	for sound in sounds:
		check(ResourceLoader.exists(CombatAudio.DIRECTORY + sound + ".wav"), "Missing sound: " + sound)
	var wave := {"kind":1, "character":4, "move":15, "serial":1, "actor":0, "strength":2, "flags":1}
	check(CombatAudio.sound_for(wave) == "hit_spear", "Older Shark kit lost its projectile sound")
	wave.tidebreak = true
	check(CombatAudio.sound_for(wave) == "hit_water" and CombatImpacts.family(wave) == "pierce", "Wave contact lost its sound or registered ink")
	wave.kind = 8
	check(CombatAudio.sound_for(wave) == "swing_water", "Missing wave release sound")
	wave.kind = 2
	var guard := CombatAudio.layers(wave)
	check(guard[0].key == "block" and guard[1].key == "backwash" and guard[1].gain < guard[0].gain, "Splash masked the guard transient")
	var cue := {"kind":1, "character":5, "move":3, "serial":7, "actor":0, "strength":3}
	var heavy := CombatAudio.layers(cue)
	check(heavy.size() == 2 and heavy[1].key == "heavy", "Heavy hit lost its low accent")
	check(heavy == CombatAudio.layers(cue), "Sound variation is not deterministic")
	cue.serial += 1
	check(heavy[0].file != CombatAudio.layers(cue)[0].file and heavy[0].pitch != CombatAudio.layers(cue)[0].pitch, "Consecutive attacks still use identical variation")
	cue.frame = 26
	var first_contact: String = CombatAudio.layers(cue)[0].file
	cue.frame = 43
	check(CombatAudio.layers(cue)[0].file != first_contact, "Two contacts of the same attack repeated the same sample")
	cue.kind = 3
	check(CombatAudio.layers(cue).size() == 2 and CombatAudio.layers(cue)[1].key == "hit_cut", "Counter replaced the weapon impact")
	cue.kind = 8
	check(CombatAudio.layers(cue).size() == 1 and CombatAudio.layers(cue)[0].gain < heavy[0].gain - 3, "Swing competes with the contact")
	for character in 6:
		cue.character = character
		for move in CombatModel.MOVE_IDS.size():
			cue.move = move
			for kind in range(1, 13):
				cue.kind = kind
				for layer in CombatAudio.layers(cue):
					check(ResourceLoader.exists(CombatAudio.DIRECTORY + str(layer.file)), "Missing varied sound: " + str(layer.file))
	check(CombatAudio.sound_for({"kind":1,"character":0,"move":31}) == "hit_shield", "Anvil's shield still sounds like a hammer")
	check(CombatAudio.sound_for({"kind":1,"character":2,"move":12}) == "hit_fire", "Flashpoint uses the gas sound")
	check(CombatAudio.sound_for({"kind":1,"character":3,"move":3}) == "hit_staff", "Staff lost its wood and brass contact")
	check(CombatAudio.sound_for({"kind":1,"character":5,"move":0}) == "hit_cut", "Fillet's knife jab sounds like a fist")
	cue.kind = 4
	cue.character = 3
	cue.move = 3
	check(CombatAudio.layers(cue).any(func(layer: Dictionary) -> bool: return layer.key == "punish"), "Punish lost its short second tap")
	# Exercise real pooled playback as well as the confirmation recorder.
	var mixer := CombatAudio.new(); root.add_child(mixer)
	cue = {"kind":3, "character":5, "move":3, "serial":0, "actor":0, "strength":3}
	for i in 8:
		cue.serial = i
		mixer.play_cue(cue)
	check(mixer.voices.size() == 16 and mixer.played == 16, "Contact pool failed to bound layered playback")
	check(mixer.select_voice(1) == -1, "A quiet swing can steal a counter voice")
	mixer.enabled = false
	var heard := mixer.played
	mixer.play_cue(cue)
	check(mixer.played == heard, "Direct preview ignores mute")
	mixer.silence(); mixer.queue_free()
	var game = load("res://scripts/main.gd").new()
	root.add_child(game)
	await process_frame
	game.motion.instant = true
	game.show_sound_settings()
	await process_frame
	check(game.has_open_dialog(), "Sound menu did not open")
	check(game.menus.buttons.has("sound"), "Home sound button missing")
	audio.queue_free()
	print("Feedback history, confirmation, hitstop, sound assets and menu: ", "PASS" if failures == 0 else "FAIL")
	await game.quit_game(1 if failures else 0)
