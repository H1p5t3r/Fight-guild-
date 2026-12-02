extends SceneTree

const NAMES := ["Anvil", "Hammer", "Smoke", "Tapper", "Shark", "Fillet"]
const PITCHES := [2, 0, 1, 0, 2, 1]
var game
var captures := ""
var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func draw() -> void:
	game._process(1.0 / 60.0)
	if not captures.is_empty():
		await process_frame
		await RenderingServer.frame_post_draw

func tick(a := 0, b := 0) -> void:
	game.model.step(a, b)
	await draw()

func mark(label: String) -> void:
	if not captures.is_empty(): print("CHAPTER ", Engine.get_frames_drawn(), " ", label)

func place_pair(caster: int, receiver: int, side: int, spacing: int) -> void:
	game.model.reset([caster, receiver], [false, false], false, PITCHES[receiver])
	var x := 100000 if side > 0 else 0
	game.model.core.preview_place(0, x - side * spacing, 0, 10000)
	game.model.core.preview_place(1, x, 0, 10000)

func pinned(character: int, side: int, reduced: bool) -> void:
	game.motion.reduced = reduced
	place_pair(1, character, side, 8500)
	var walk := 2 if side > 0 else 1
	var wall := 1 if side > 0 else 0
	# Deplete the live 2400-health wall with input, then film the separate splatting strike.
	for i in 1000:
		if game.model.state().wallHealth[wall] == 0: break
		game.model.step(walk | 16 if i % 32 == 0 else walk, 0)
	check(game.model.state().wallHealth[wall] == 0, "Failed to deplete wall for " + NAMES[character])
	while game.model.core.read_value(-1, 2) > 0 or game.model.state().players[0].move >= 0: game.model.step(0, 0)
	mark(NAMES[character])
	var pinned_ticks := 0
	var backed_away := false
	for i in 130:
		var a := walk | 16 if pinned_ticks == 0 and i % 34 == 2 else (3 ^ walk) if pinned_ticks > 0 else walk
		if pinned_ticks >= 8 and not backed_away and int(game.model.state().players[0].move) < 0:
			a |= 512
			backed_away = true
		await tick(a)
		var f: Dictionary = game.model.state().players[1]
		if int(f.reaction) == 4:
			pinned_ticks += 1
			var sprite: Sprite2D = game.arena.sprites[1]
			check(sprite.get_meta("phase") == "wall_splat" and int(sprite.get_meta("pose")) == 0, NAMES[character] + " lost its pinned drawing")
			check(signf(sprite.scale.x) == -side, NAMES[character] + " faces into the wall")
			check(not game.arena.weapons[1].visible, "Duplicate weapon on splat")
			if pinned_ticks == 47 and not captures.is_empty():
				root.get_texture().get_image().save_png(captures.path_join(NAMES[character] + ".png"))
			if pinned_ticks == 52: break
	check(pinned_ticks == 52, "Missing sustained splat for " + NAMES[character])

func finish_travel() -> void:
	var boundary := 0
	var flight := false
	var state: Dictionary = game.model.state()
	check(state.wallBreakTime > 0, "Final hit did not start a break")
	while game.model.core.read_value(-1, 4) > 0:
		await draw()
		var defender: Sprite2D = game.arena.sprites[1]
		var phase := str(defender.get_meta("phase"))
		if phase == "wall_splat" and not flight: boundary += 1
		if phase == "wall_reel": flight = true
		game.model.step(0, 0)
	check(boundary > 0 and flight, "Missing splat-to-flight handoff")
	var after: Dictionary = game.model.state()
	check(absi(after.players[0].x - after.players[1].x) == 16000, "Incorrect restart spacing")
	for i in 12: await tick()

func finishers() -> void:
	place_pair(1, 3, 1, 10800)
	mark("Hammer / special into Freemason")
	for i in 9: await tick()
	for input in [4, 6, 2 | 64]: await tick(input)
	for i in 45:
		if game.model.core.read_value(-1, 2) > 0: break
		await tick()
	check(game.model.state().players[0].move == 14 and game.model.state().players[1].health < 1000, "Hammer special did not hit")
	for input in [4, 6, 2, 4, 6, 2 | 64]: await tick(input)
	var seen := false
	for i in 300:
		var state: Dictionary = game.model.state()
		if state.wallBreakTime > 0: break
		if state.pairKind == 8: seen = true
		await tick()
	check(seen, "Special never canceled into Freemason's cinematic")
	await finish_travel()

	place_pair(5, 0, -1, 10000)
	game.model.core.preview_status(1, 1, 70)
	mark("Fillet / bleed cashout")
	for i in 9: await tick()
	for input in [4, 5, 1 | 256]: await tick(input)
	var grabbed := false
	for i in 250:
		var state: Dictionary = game.model.state()
		if state.wallBreakTime > 0: break
		if state.pairKind == 2: grabbed = true
		await tick()
	check(grabbed, "Fillet did not take the bleed cashout")
	await finish_travel()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--captures"): captures = args[args.find("--captures") + 1]
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.motion.instant = true
	game.load_workshop_draft()
	check(game.model.core.can_cancel(1, 14, 12, 1) and not game.model.core.can_cancel(1, 14, 12, 2),
		"Native move inspection confused a guarded special with a clean hit")
	game.choose_activity("local")
	game.confirm_sides()
	game.confirm_selection()
	await game.wait_for_match_entry()
	game.set_process(false)
	game.motion.instant = false
	root.grab_focus()
	for character in NAMES.size():
		var side := -1 if character % 2 == 0 else 1
		await pinned(character, side, false)
		if captures.is_empty(): await pinned(character, -side, true)
	game.motion.reduced = false
	await finishers()
	game.queue_free()
	await process_frame
	print("Wall splat and finisher presentation: ", failures, " failures")
	quit(1 if failures > 0 else 0)
