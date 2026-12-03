extends SceneTree

const STEP := 1.0 / 60.0
const Fixtures := preload("res://scripts/match_entry_verification.gd")

var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("Round finish: ", message)

func finish(outcome: int, title: String, clinches: bool) -> void:
	var index: int = game.round_number
	var before: Array = game.match_score.wins.duplicate()
	for i in 5: game.model.step(16 if outcome == 2 else 0, 16)
	check(game.model.state().knockoutTime == 48, "Takeout must start on lethal contact")
	var acting := 0
	for i in 500:
		if game.model.state().resultReady: break
		game._process(0.0)
		check(game.screen == "play" and not game.round_fade.visible and game.match_score.wins == before, "Early call or fade")
		if game.model.state().victoryPhase == RoundVictory.PERFORMING: acting += 1
		game.model.step(0, 0)
	check(acting == (0 if outcome == 2 else 150), "Victory drawing duration")
	game._process(0.0)
	check(game.match_entry.phase == "score" and game.match_entry.win_call() == title, "Winner text or draw")
	check(not game.round_fade.visible, "Name hidden at first presentation")
	var score: Array = game.match_score.wins.duplicate()
	game.finish_scrum(game.model.state())
	check(game.match_score.wins == score, "Recorded the same result twice")
	for i in 60:
		game.match_entry._process(STEP)
		check(game.match_entry.phase == "score" and not game.round_fade.visible, "Winner name held for less than a second")
	for i in 12:
		if game.match_entry.phase != "score": break
		game.match_entry._process(STEP)
	check(game.round_fade.phase == "closing" and game.round_fade.color.a == 0, "Fade did not start over live winner")
	var previous_alpha := 0.0
	for i in 24:
		check(game.screen == "entry" and game.round_number == index and game.model.state().resultReady, "Scene changed before black")
		game.round_fade._process(STEP)
		check(game.round_fade.color.a >= previous_alpha, "Non-monotonic fade out")
		previous_alpha = game.round_fade.color.a
		if game.round_fade.phase == "black_frame": break
	check(game.round_fade.color == Color.BLACK and game.round_fade.phase == "black_frame", "Missing fully black frame")
	game.round_fade._process(STEP)
	check(game.round_fade.phase == "opening" and game.round_fade.color == Color.BLACK, "New scene did not start covered")
	if clinches:
		check(game.screen == "results" and game.match_score.match_wins == [0, 1], "Deciding round did not open the match record")
	else:
		check(game.screen == "entry" and game.match_entry.phase == "opening" and game.model.frame() == 0, "Missing fresh round under black")
		check(game.round_number == index + (0 if outcome == 2 else 1), "Wrong Scrum after cover")
	for i in 28:
		if game.round_fade.phase == "clear": break
		game.round_fade._process(STEP)
		check(game.round_fade.color.a <= previous_alpha, "Non-monotonic reveal")
		previous_alpha = game.round_fade.color.a
	check(not game.round_fade.visible, "Stale curtain")
	if not clinches: game.match_entry.finish_opening()

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	game.motion.instant = true
	game.model.load_data(Fixtures.new().knockout_data(game.model, [0, 1]))
	game.choose_activity("local")
	game.confirm_sides()
	for p in 2: game.menus.selection.choose_fighter(p, p)
	game.confirm_selection()
	game.motion.instant = false
	finish(1, "Hammer wins!", false)
	finish(2, "Draw", false)
	game.motion.reduced = true
	finish(1, "Hammer wins!", true)
	game.menu_action("rematch")
	check(game.screen == "play" and not game.round_fade.visible and game.match_score.wins == [0, 0], "Rematch retained the curtain")
	game.activity = "online"
	game.match_score.record(1)
	game.match_score.record(1)
	game.round_resolved = true
	game.show_screen("entry", true)
	game.match_entry.begin_intermission(1, game.match_score.wins, [0, 1])
	game.on_network_ended()
	check(game.match_entry.phase == "score" and game.match_entry.win_call() == "Hammer wins!", "A departing peer erased a confirmed win")
	game.match_entry._process(1.2)
	game.round_fade._process(0.31)
	game.round_fade._process(STEP)
	check(game.screen == "results" and game.menus.results.actions.rematch.disabled, "Offline opponent was offered a rematch")
	game.go_home()
	game.round_fade.close(false)
	game.round_fade._process(1.0)
	game.go_home()
	check(not game.round_fade.visible and game.round_fade.phase == "clear", "Leaving an intermission retained black")
	print("Round ending: lethal frame, full victory, name hold, draw, opaque scene swaps, reduced motion, match record and instant rematch, ", failures, " failures")
	game.quit_game(failures)
