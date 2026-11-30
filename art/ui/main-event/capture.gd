extends SceneTree
## Native production camera for the short title film. The exhibit inputs run on a private sim.
## From the repo root: godot --path godot --write-movie /tmp/shot.avi --fixed-fps 60 --script "$PWD/art/ui/main-event/capture.gd" -- --test --pair 0

const Arena = preload("res://scripts/arena.gd")
var model := CombatModel.new()
var arena := Arena.new()
var foley := CombatAudio.new()

func _initialize() -> void: call_deferred("shoot")

func shoot() -> void:
	var args := OS.get_cmdline_user_args()
	var index := int(args[args.find("--pair")+1])
	var recipe: String = get_script().resource_path.get_base_dir().path_join("exchanges.json")
	var cards: Array = JSON.parse_string(FileAccess.get_file_as_string(recipe))
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	var error := model.load_file("res://data/workshop/"+str(source.file))
	if not error.is_empty():
		printerr(error)
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = Vector2i(1280,720)
	root.add_child(arena)
	arena.size = Vector2(1280,720)
	arena.diagnostics = false
	arena.hud_layer.hide()
	var grade := Shader.new()
	grade.code = """
	shader_type canvas_item;
	render_mode unshaded;
	varying vec4 tint;
	void vertex() { tint=COLOR; }
	void fragment() {
		vec4 tex=texture(TEXTURE,UV)*tint;
		float l=dot(tex.rgb,vec3(.25,.57,.18));
		vec3 shadow=vec3(.018,.027,.077);
		vec3 exposed=mix(vec3(l),tex.rgb,0.83)*vec3(.76,.80,1.05);
		COLOR=vec4(mix(shadow,exposed,smoothstep(.02,.52,l)) + vec3(.11,.055,.012)*smoothstep(.54,.87,l),tex.a);
	}"""
	var material := ShaderMaterial.new()
	material.shader = grade
	arena.material = material
	root.add_child(foley)
	foley.enabled = true
	foley.volume = .94
	var card: Dictionary = cards[index]
	for shot: Dictionary in card.shots:
		model.reset(card.fighters)
		foley.silence()
		var tick := 0
		for run: Array in shot.runs:
			for j in int(run[0]):
				model.step(int(run[1]),int(run[2]))
				tick += 1
				if tick<int(shot.first): continue
				var state := model.state()
				arena.refresh(model,state,false,false)
				var u := inverse_lerp(float(shot.first),float(shot.last),float(tick))
				var zoom := lerpf(shot.lens[0],shot.lens[1],smoothstep(0,1,u))
				var center := arena.sprites[0].position.lerp(arena.sprites[1].position,shot.focus)
				center.y -= 218
				var offset := Vector2(639,389)-center*zoom
				arena.position = Vector2(clampf(offset.x,1280*(1-zoom),0),clampf(offset.y,720*(1-zoom),0))
				arena.scale = Vector2.ONE*zoom
				foley.consume(model,model.frame()-1,true)
				await process_frame
				await RenderingServer.frame_post_draw
	print("Captured ",card.card)
	foley.silence()
	for voice in foley.voices: voice.stream = null
	foley.queue_free()
	arena.queue_free()
	await process_frame
	await create_timer(.12).timeout
	quit()
