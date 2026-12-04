extends SceneTree

# Capture the same selector, scene, audio buses, countdown and frame-zero handoff
# players receive. The log gives the editor exact in/out movie frames per matchup.
const PAIRS := [[4,0],[0,4],[3,1],[1,3],[2,5],[5,2]]
var game: Control

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	root.grab_focus()
	game.motion.instant = true
	game.finish_menu_motion()
	var args := OS.get_cmdline_user_args()
	var stills := args.has("--stills")
	var folder := args[args.find("--stills")+1] if stills else ""
	var pairs: Array = PAIRS
	if args.has("--shark-anvil"): pairs = [[4,0],[0,4]]
	if args.has("--captains"): pairs = [[3,1],[1,3]]
	if args.has("--storyboards"): pairs = [[2,5],[5,2]]
	if args.has("--pair"):
		var argument := args[args.find("--pair")+1].split(",")
		pairs = [[int(argument[0]),int(argument[1])]]
	for pair: Array in pairs:
		game.motion.instant = true
		game.go_home()
		game.choose_activity("local")
		game.confirm_sides()
		for side in 2: game.menus.selection.choose_fighter(side,pair[side])
		game.finish_menu_motion()
		game.motion.instant = false
		game.confirm_selection()
		var entry: MatchEntry = game.match_entry
		while entry.phase == "loading": await process_frame
		var shot := entry.entrance
		var start := Engine.get_process_frames()
		print("PITCH_START ",pair[0],",",pair[1]," ",start," choreography ",shot.speech_ticks," finish ",shot.finish_tick," announcer ",shot.end_tick)
		if stills:
			entry.set_process(false)
			var samples := [40,shot.speech_ticks[0]+22,shot.entries[1]+40,shot.speech_ticks[1]+16,shot.speech_ticks[2]+21,shot.finish_tick+22,shot.end_tick-1]
			for side in 2:
				var arrival: int = shot.entries[side]+shot.approach_length(side)
				if pair[side] == 0:
					var pull := shot.finish_tick+int(FighterEntrance.art.fighters.anvil.blocking.unlodge)
					samples.append_array([0,shot.entries[side]+24,arrival+8,pull-2,pull+3,pull+12])
				if pair[side] == 4:
					var kick := shot.finish_tick+int(FighterEntrance.art.fighters.shark.blocking.kick)
					samples.append_array([shot.entries[side]+22,arrival+11,arrival+28,kick-5,kick,kick+15,kick+31])
				if pair[side] == 5:
					var release := shot.steel_event(side,"release")
					var stick := shot.steel_event(side,"stick")
					samples.append_array([arrival+20,release-1,release+9,roundi((release+stick)*.5),stick,stick+8,shot.finish_tick+44])
				if pair[side] == 2:
					samples.append_array([shot.entries[side]+9,arrival-9,arrival+20,shot.finish_tick+42,shot.finish_tick+69])
			samples.sort()
			for sample_tick: int in samples:
				entry.elapsed = sample_tick/60.0
				shot.advance(entry.elapsed)
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(folder+"/%s-%04d.jpg"%[FighterEntrance.pair_id(pair),sample_tick],.91)
			entry._process(.05)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(folder+"/%s-announcer.jpg"%FighterEntrance.pair_id(pair),.91)
			entry.request_skip()
			entry.cancel()
			entry.set_process(true)
		else:
			var checked_mix := false
			while entry.phase in ["intro","waiting","opening","ready","release"]:
				await process_frame
				if not checked_mix and entry.phase=="opening" and entry.elapsed>.25:
					checked_mix = true
					print("PITCH_MIX ",pair," theme ",game.fighter_music.current_character," focused ",game.fighter_music.focused," levels ",game.fighter_music.levels," announcer ",shot.announcer.playing)
			print("PITCH_END ",pair[0],",",pair[1]," ",Engine.get_process_frames())
	await game.quit_game()
