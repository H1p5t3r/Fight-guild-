extends SceneTree

# The reel runs the match selector's actual spotlight clock, sound and artwork.
const PAIRS := [[0,1],[1,2],[2,3],[3,4],[4,5],[5,0]]
var entry: MatchEntry
var audio: CombatAudio

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	audio = CombatAudio.new()
	root.add_child(audio)
	entry = MatchEntry.new()
	entry.entrance.audio_settings = audio
	root.add_child(entry)
	entry.set_process(false)
	var args := OS.get_cmdline_user_args()
	var stills := args.has("--stills")
	var folder := ""
	if stills: folder = args[args.find("--stills")+1]
	for pair: Array in PAIRS:
		entry.characters = pair.duplicate()
		entry.modulate.a = 1.0
		entry.show()
		entry.intro_player = 0
		entry.set_phase("intro")
		var frame := 0
		while entry.phase == "intro":
			if stills:
				if frame in [70,101,178,261,350,380,458,535]:
					await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg(folder+"/%d-%d-%03d.jpg"%[pair[0],pair[1],frame],.9)
			else:
				await process_frame
			entry._process(1.0/60.0)
			frame += 1
		if not stills: print("Completed entrance pair ",pair," frame count ",frame)
	entry.cancel()
	# The mixer releases stopped samples on its next audio callback.
	for tick in 12: await process_frame
	root.remove_child(entry)
	entry.free()
	root.remove_child(audio)
	audio.free()
	quit()
