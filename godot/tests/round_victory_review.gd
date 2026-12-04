extends SceneTree

# Run headless for assertions, or use --write-movie and -- --test --victory-film
# to record the same fixed-tick performance through the native versus arena.
const STEP := 1.0 / 60.0
const WINNER_HP := [[750, 310], [830, 360], [625, 420], [860, 240], [705, 380], [760, 500]]
const FINISHERS := [3, 3, 2, 3, 2, 3]
var game
var capture: bool
var baseline: Dictionary
var failures := 0
var completed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("Round victory: ", detail)

func mark(beat: String, character: int, take: int) -> void:
	if capture: print("VICTORY ", beat, " ", character, " ", take, " ", Engine.get_frames_drawn())

func display_frame() -> void:
	game._process(STEP)
	if capture:
		await process_frame
		await RenderingServer.frame_post_draw

func place_pair() -> void:
	game.model.core.preview_place(0, 45400, 0, 0)
	game.model.core.preview_place(1, 54600, 0, 0)

func setup_hit(attacker: int) -> void:
	place_pair()
	game.model.core.preview_begin(attacker, 0)
	for _tick in 100: game.model.step(0, 0)

func perform(character: int, take: int) -> void:
	var side := take
	var opponent := (character + 1 + take) % CombatModel.CHARACTERS.size()
	var pair := [character, opponent] if side == 0 else [opponent, character]
	var title := str(RoundVictory.clips(character)[take].title)
	# Only the two setup hits are edited. The filmed finisher uses the shipping move.
	var fixture := baseline.duplicate(true)
	for p in 2:
		var setup: Dictionary = fixture.characters[pair[p]].moves[0]
		setup.damage = 975 if p == side else (1000 - int(WINNER_HP[character][take]))
		setup.reach = 50000
		setup.bottom = 0
		setup.height = 20000
		setup.hitboxTimeline = {"multiHit": false, "keys": []}
	check(game.model.load_data(fixture) == "", title + " fixture")
	game.model.reset(pair, [false, false], false, character % 3)
	game.round_resolved = false
	game.match_score.reset()
	game.round_number = 1
	game.arena.entrance_steels.clear()
	game.screen = "play"
	setup_hit(1 - side)
	setup_hit(side)
	place_pair()
	var start: Dictionary = game.model.state()
	check(start.players[side].health == int(WINNER_HP[character][take]) and start.players[1-side].health == 25, title + " health setup " + str([start.players[side].health, start.players[1-side].health]))
	mark("START", character, take)
	for _tick in 8:
		game.model.step(0, 0)
		await display_frame()
	game.model.core.preview_begin(side, FINISHERS[character])
	var slow := 0
	var grounded := 0
	var acting := 0
	var poses := {}
	var prop_cues := 0
	var record: Array = game.match_score.wins.duplicate()
	var landed := false
	for _tick in 430:
		game.model.step(0, 0)
		var state: Dictionary = game.model.state()
		if state.resultReady: break
		if state.knockoutTime:
			slow += 1
			if slow == 1: mark("KO", character, take)
		if state.victoryPhase == RoundVictory.LANDED:
			grounded += 1
			landed = state.players[1 - side].reaction == 2 and state.players[1 - side].y == 0
			if grounded == 1: mark("DOWN", character, take)
		await display_frame()
		if state.victoryPhase == RoundVictory.PERFORMING:
			var sprite: Sprite2D = game.arena.sprites[side]
			if acting == 0:
				mark("ACT", character, take)
				check(landed and grounded == 12 and slow == 48, title + " started before the grounded hold")
			check(state.winner == side and state.victoryTake == take and (sprite.scale.x > 0) == (side == 0), title + " wrong winner, health branch or facing")
			check(sprite.get_meta("victory_title", "") == title and sprite.material == null, title + " missing acting drawing")
			check(game.arena.sprites[1-side].get_meta("phase", "") in ["knockdown", "knockdown_back"] and state.players[1-side].y == 0, title + " opponent stood up")
			poses[int(sprite.get_meta("pose"))] = true
			for event in game.model.cues.events_at(game.model.frame() - 1):
				if event.has("victory_sound"):
					check(game.combat_audio.streams.has(str(event.victory_sound)), title + " missing foley")
					prop_cues += 1
			acting += 1
		if game.screen != "play" or game.match_score.wins != record:
			check(false, title + " score advanced during performance")
			break
	check(acting == 150 and poses.size() == 12 and game.model.state().resultReady, title + " missed cels or incomplete finish " + str([acting, poses.size(), game.model.state().players[1-side].health]))
	check(prop_cues == RoundVictory.clips(character)[take].foley.size(), title + " missing prop cue")
	mark("END", character, take)
	# The actual result lifecycle must record exactly one Scrum after the hold.
	game._process(0.0)
	check(game.match_score.wins[side] == 1, title + " missing score")
	completed += 1

func run() -> void:
	capture = OS.get_cmdline_user_args().has("--victory-film")
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	await process_frame
	game.motion.instant = true
	game.load_workshop_draft()
	game.choose_activity("local")
	game.confirm_sides()
	game.confirm_selection()
	await game.wait_for_match_entry()
	root.grab_focus()
	baseline = game.model.data()
	for character in 6:
		for take in 2:
			await perform(character, take)
			if failures: quit(1); return
	check(completed == 12, "Missing roster performance")
	game.combat_audio.silence()
	game.fighter_music.stop_playback()
	print("Round victories: 12 performances, both sides, 144 cels, both health branches, 48-tick finish, grounded knockdown and score handoff, ", failures, " failures")
	game.queue_free()
	await process_frame
	quit(failures)
