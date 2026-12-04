extends SceneTree

const Bout := preload("res://scripts/hearth_bout.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		failures += 1

func press(bout: Bout, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	bout._input(event)

func play_round(bout: Bout, desired: String) -> void:
	for tick in 3000:
		if desired != "loss" and (desired == "turn" or bout.hp <= 50):
			bout.guard = true
			if bout.calls.phase == "perch": press(bout, KEY_1)
			elif bout.calls.confirmed: press(bout, KEY_4)
		bout._physics_process(0)
		if bout.phase != "fight": break
	check(bout.phase == desired, "Expected %s, got %s at %d HP" % [desired, bout.phase, bout.hp])
	for tick in 120: bout._physics_process(0)

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.menu_action("matches")
	game.menus.versus_poster.choices[2].pressed.emit()
	var bout: Bout
	for child in game.get_children():
		if child is Window and child.title == "Project G · Hearth & Alloy":
			bout = child.get_child(0) as Bout
	if bout == null:
		printerr("DLC match menu could not open the bout")
		quit(1)
		return
	bout.set_physics_process(false)
	check(bout.phase == "arrival", "First scrum needs a supported arrival")
	for tick in 226: bout._physics_process(0)
	check(bout.phase == "fight" and bout.sample.plane == "seat", "Entrance must settle with Alloy perched")
	for take in ["loss", "catch", "turn"]:
		play_round(bout, take)
		press(bout, KEY_ENTER)
	check(bout.score.wins == [0, 0] and bout.phase == "arrival", "Rematch must reset score and replay entrance")
	press(bout, KEY_ENTER)
	check(bout.phase == "fight", "Skip must release into play")
	for hp in [49, 50, 51]:
		bout.reset_round(false)
		bout.hp = hp
		bout.end_round(true)
		check(bout.phase == ("catch" if hp <= 50 else "turn"), "Wrong take at %d HP" % hp)
	press(bout, KEY_ESCAPE)
	await process_frame
	check(not game.has_open_dialog(), "Leaving the bout must return to Matches")
	print("Hearth bout: %d failures" % failures)
	game.quit_game(1 if failures else 0)
