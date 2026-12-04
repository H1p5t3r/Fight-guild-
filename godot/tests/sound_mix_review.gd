extends SceneTree
## Record actual presentation cues, with one resolved simulation tick per movie frame.
const CASES := [
	["Tapper", "Bare knuckle", 3, 0, "hit", 74, ["hit_body"]],
	["Tapper", "Wood and brass", 3, 3, "hit", 88, ["hit_staff"]],
	["Anvil", "Riveted shield", 0, 3, "hit", 85, ["hit_shield"]],
	["Hammer", "Stone maul", 1, 3, "hit", 88, ["hit_hammer"]],
	["Shark", "Hook and line", 4, 7, "hit", 96, ["hit_spear"]],
	["Shark", "Tidebreak", 4, 15, "wave", 100, ["swing_water","hit_water"]],
	["Fillet", "Twin blades", 5, 3, "hit", 80, ["hit_cut"]],
	["Fillet", "Blocked blade", 5, 3, "block", 84, ["block"]],
	["Fillet", "Faultless Defense", 5, 3, "faultless", 84, ["faultless"]],
	["Smoke", "Vapour", 2, 15, "gas", 130, ["hit_gas"]],
	["Smoke", "Air-dash startup", 2, -1, "dash", 92, ["air_dash"]],
	["Hammer", "Boot on turf", 1, -1, "run", 76, ["run_start"]],
	["Shark", "Gold Burst", 4, -1, "gold", 98, ["burst_intake","burst_gold"]],
	["Tapper", "Defensive Burst", 3, -1, "blue", 108, ["burst_intake","burst_blue"]],
	["Anvil", "Sky Foundry", 0, 16, "super", 254, ["sky_foundry_clamp","sky_foundry_lift","sky_foundry_fall","sky_foundry_slam"]],
	["Anvil", "Through the wall", 0, 16, "corner", 295, ["wall_break"]],
]
var model := CombatModel.new()
var mix: CombatAudio
var arena
var freeze: SuperFreeze
var evidence := []
var label: Label

func _initialize() -> void:
	call_deferred("run")

func menu_excerpt() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for tick in 360:
		if tick == 288: game.menus.home_front.commands[1].grab_focus()
		if tick == 310: game.menus.home_front.commands[0].grab_focus()
		if tick == 329: game.menus.home_front.commands[0].pressed.emit()
		await process_frame
		await RenderingServer.frame_post_draw
	game.menus.home_poster.finish_title()
	game.queue_free()
	await process_frame
	quit()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--menu"):
		await menu_excerpt()
		return
	var render_movie := not args.has("--verify")
	var batch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	if not model.load_file("res://data/workshop/"+str(batch.file)).is_empty():
		quit(1)
		return
	arena = preload("res://scripts/arena.gd").new()
	freeze = SuperFreeze.new()
	mix = CombatAudio.new()
	label = Label.new()
	root.add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arena.diagnostics = false
	arena.add_child(freeze)
	root.add_child(mix)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("182029f2")
	style.border_color = Color("f6b858")
	style.border_width_left = 5
	style.content_margin_left = 15
	style.content_margin_right = 15
	style.content_margin_top = 3
	style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel",style)
	panel.add_child(label)
	label.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	label.add_theme_color_override("font_color",Color("fff0d4"))
	label.add_theme_font_size_override("font_size",25)
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.position = Vector2(24, root.get_visible_rect().size.y - 59)
	await process_frame
	var failures := 0
	var frames := 0
	for item in CASES:
		var actor := int(item[2])
		var move := int(item[3])
		var action := str(item[4])
		var duration := int(item[5])
		var opponent := 1 if actor != 1 else 5
		model.reset([actor,opponent])
		mix.silence()
		var attacker_x := 46500
		var defender_x := 53700
		var defender_height := 0
		if action in ["run", "dash"]: defender_x = 84000
		if action == "wave": defender_x = 71500
		if action in ["super", "corner"]:
			attacker_x = 88000 if action == "corner" else 35000
			defender_x = attacker_x + 12000
			defender_height = 16000
		model.core.preview_place(0, attacker_x, 0, 10000)
		model.core.preview_place(1, defender_x, defender_height, 10000)
		label.text = "%s   /   %s" % [item[0],item[1]]
		arena.round_label = "SOUND MIX"
		var requested := false
		var events := []
		var startup: int = model.move(actor,move).startup if move >= 0 else 0
		for tick in duration:
			var left := 0
			var right := 0
			if tick == 16 and move >= 0:
				if action in ["super", "corner"]: model.core.preview_place(1,defender_x,16000,0)
				model.core.preview_begin(0,move)
			if action in ["block","faultless"] and tick >= 16 + startup - 2:
				right = 2050 if action=="faultless" else 2
			match action:
				"gold":
					if tick==22: left = 256|16
				"blue":
					if tick==16: model.core.preview_begin(1,0)
					if not requested and model.core.read_value(0,6)>0:
						left = 256|16
						requested = true
				"dash":
					if tick==15: left = 8
					if tick==27: left = 512
				"run":
					if tick==18: left = 512
					elif tick>18 and tick<41: left = 2
			model.step(left,right)
			for event in model.cues.events_at(model.frame()-1):
				events.append({"tick":tick,"cue":event,"layers":CombatAudio.layers(event)})
			if render_movie:
				mix.consume(model,model.frame()-1,true)
				var state := model.state()
				arena.refresh(model,state,false,false)
				if state.superFreezeTime > 0:
					var player: Dictionary = state.players[int(state.superFreezeActor)]
					freeze.present(int(player.character),int(player.facing),int(state.superFreezeDuration)-int(state.superFreezeTime),int(state.superFreezeDuration),"Sky Foundry")
				else: freeze.clear()
				await process_frame
				await RenderingServer.frame_post_draw
		var heard := PackedStringArray()
		for event in events:
			for sound in event.layers: heard.append(str(sound.file).get_file().get_basename())
		for expected in item[6]:
			var found := false
			for actual in heard:
				if actual == expected or actual.begins_with(str(expected)+"_"): found = true
			if not found:
				failures += 1
				printerr(item[1], " did not play ", expected)
		evidence.append({"fighter":item[0],"name":item[1],"action":action,"frame":frames,"duration":duration,"events":events})
		frames += duration
	if args.has("--output"):
		var file := FileAccess.open(args[args.find("--output")+1],FileAccess.WRITE)
		file.store_string(JSON.stringify(evidence,"\t"))
	mix.silence()
	print("Native sound review recorded ",frames," ticks across ",evidence.size()," situations with ",failures," missing cues.")
	quit(1 if failures else 0)
