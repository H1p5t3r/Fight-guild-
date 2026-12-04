extends SceneTree
## Record the live DLC bout, then step the same painted strikes for inspection.
const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Art := preload("res://scripts/hearth_field_art.gd")
const Study := preload("res://scripts/alloy_controller.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const IDS := ["daggers","scythe","hatchet","broadsword"]
const TITLES := ["Daggers into Broadsword","Scythe","Hatchet on block","Catch to release","Local Hearth mirror","Hearth’s billhook"]
const LENGTH := [354,154,142,207,397,158]
var scene: Control
var bout: Bout
var mirror: Mirror
var chapter := -1
var tick := 0
var contacted := false
var second := false
var colors := Art.new()
var motion: Study
var frames := {}
var uses := [false,false]
var initial_seats := []
var changed := false
var total := 0
var still := false
var bill_hits: Array[String] = []

func _initialize() -> void:
	begin.call_deferred()

func begin() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	colors.load_match_art()
	motion = Study.new(colors.data)
	colors.study = motion
	for id: String in IDS: frames[id]=motion.attack_samples(id)
	var args := OS.get_cmdline_user_args()
	var bill_sheet := args.has("--billhook-sheet")
	var save_at := args.find("--billhook-sheet" if bill_sheet else "--sheet")
	if save_at >= 0 and save_at+1 < args.size():
		still = true
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1280,720)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		scene = Control.new()
		viewport.add_child(scene)
		scene.size = Vector2(1280,720)
		colors.canvas = scene
		scene.draw.connect(draw_billhook if bill_sheet else draw_study)
		await process_frame
		await RenderingServer.frame_post_draw
		var err := viewport.get_texture().get_image().save_webp(args[save_at+1],true,.95)
		viewport.free()
		quit(err)
		return
	next_scene()
	physics_frame.connect(advance)

func next_scene() -> void:
	if chapter in [0,1,2] and (not contacted or (chapter==0 and not second)):
		printerr("Missing live contact in ",TITLES[chapter])
		quit(1)
		return
	if chapter == 4 and (not changed or not uses.all(func(v):return v)):
		printerr("Mirror failed to show a seat change or one of the two independent calls")
		quit(1)
		return
	if chapter == 5 and bill_hits != ["f.S","5Hs"]:
		printerr("Billhook chapter missed one of its two contacts: ",bill_hits)
		quit(1)
		return
	if is_instance_valid(scene):
		root.remove_child(scene)
		scene.free()
	chapter += 1
	if chapter >= TITLES.size():
		print("Four calls, recovery, mirror owners and both billhook contacts verified in ",total," frames")
		quit()
		return
	print(total,"  ",TITLES[chapter])
	tick = 0
	contacted = false
	if chapter == 3:
		scene = Control.new()
		root.add_child(scene)
		colors.canvas = scene
		scene.draw.connect(draw_study)
	elif chapter == 4:
		mirror = Mirror.new()
		if DisplayServer.get_name()=="headless": mirror.effects_gain=0
		mirror.area = 8
		scene = mirror
		root.add_child(scene)
		mirror.reset_round(false)
		for i in 2:
			var p := mirror.teams[i]
			p.assist.hearth_x = 110+215*i
			p.assist.foe_x = 325-215*i
			p.assist.seat_area = -1
			p.view = p.assist.next_frame()
			initial_seats.append(p.view.seat)
		mirror.age = 60
	else:
		bout = Bout.new()
		if DisplayServer.get_name()=="headless": bout.effects_gain=0
		bout.area = 7 if chapter == 5 else [6,0,3][chapter]
		scene = bout
		root.add_child(scene)
		bout.reset_round(false)
		bout.calls.hearth_x = 325
		bout.calls.foe_x = 530 if chapter == 5 else 563
		bout.attack_age = 0
		bout.age = 60
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.set_physics_process(false)
	if chapter != 3:
		var tag := Label.new()
		tag.position = Vector2(52,111)
		tag.add_theme_font_override("font",GuildTheme.SEMIBOLD)
		tag.add_theme_font_size_override("font_size",23)
		tag.add_theme_constant_override("outline_size",5)
		tag.text = TITLES[chapter]
		scene.add_child(tag)

func keypress(target: Control, code: Key, held := true) -> void:
	var press := InputEventKey.new()
	press.keycode = code
	press.pressed = held
	target._input(press)

func advance() -> void:
	tick += 1
	total += 1
	if chapter == 3:
		scene.queue_redraw()
	elif chapter == 4:
		if tick == 22:
			keypress(mirror,KEY_RIGHT)
			keypress(mirror,KEY_D)
		if tick == 188:
			keypress(mirror,KEY_RIGHT,false)
			keypress(mirror,KEY_D,false)
		if tick == 206: keypress(mirror,KEY_3)
		if tick == 220: keypress(mirror,KEY_R)
		mirror._physics_process(1.0/60)
		for i in 2:
			var s := mirror.teams[i].view
			if s.plane=="seat" and s.seat!=initial_seats[i]: changed=true
			if not s.attack.is_empty(): uses[i]=true
	elif chapter == 5:
		if tick == 20: keypress(bout,KEY_L)
		var hp := bout.rival_hp
		bout._physics_process(1.0/60)
		if hp > bout.rival_hp:
			bill_hits.append(bout.ground.move)
			if bill_hits.size() == 1: keypress(bout,KEY_I)
	else:
		if tick == 17: keypress(bout,[KEY_1,KEY_2,KEY_3][chapter])
		if chapter == 2 and not contacted: bout.attack_age = 60
		if chapter == 0 and bout.calls.confirmed and not second:
			keypress(bout,KEY_4)
		bout._physics_process(1.0/60)
		if not bout.sample.strike.is_empty():
			contacted = true
			if bout.sample.strike.weapon=="broadsword": second=true
	if tick >= LENGTH[chapter]: next_scene()

func words(line: String, at: Vector2, pixels: int, ink: Color) -> void:
	scene.draw_string(GuildTheme.SEMIBOLD,at,line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,ink)

func draw_study() -> void:
	scene.draw_rect(Rect2(0,0,1280,720),Color("ede8db"))
	words("Use This!" if still else "Catch to release",Vector2(44,62),44,Color("24232a"))
	words("Contact poses" if still else "¼ speed",Vector2(1070,58),28,Color("675d56"))
	for i in 4:
		var id: String = IDS[i]
		var x := 30+(i%2)*625
		var y := 87+(i/2)*307
		scene.draw_rect(Rect2(x,y,600,284),Color("ded9ce"))
		words(id.capitalize(),Vector2(x+19,y+37),27,Color("302d32"))
		var angle := PI-.18 if id!="scythe" else PI-.30
		var grip := Vector2(x+91,y+165)
		var prop_zoom := 1.38
		if still:
			# Give the metalwork its own close view alongside the scale-accurate fighter.
			grip = Vector2(x+(140 if id=="scythe" else 116),y+(216 if id=="broadsword" else 196))
			prop_zoom = [4.05,1.85,3.15,2.52][i]
		colors.weapon({"id":id,"point":motion.grip_to_tip(id,angle,1),"angle":angle,"facing":1,"planted":false},grip,prop_zoom)
		var pin := Vector2(x+368,y+255)
		colors.shadow(pin,1.13)
		var t := clampi((tick-20)/4,0,frames[id].size()-1)
		if still: t = motion.beat(id,"contact")+1
		var s: Dictionary = frames[id][t]
		colors.strike_actor(id,s,pin,1.11,1)
		for prop: Dictionary in s.props: colors.weapon(prop,pin,1.11,pin.y)


func draw_billhook() -> void:
	scene.draw_rect(Rect2(0,0,1280,720),Color("ede8db"))
	words("Hearth’s polearm",Vector2(44,63),44,Color("24232a"))
	var stock := {"daggers":2,"scythe":1,"hatchet":1,"broadsword":1}
	var columns := [Rect2(30,88,320,600),Rect2(365,88,365,600),Rect2(745,88,505,600)]
	for box: Rect2 in columns: scene.draw_rect(box,Color("ded9ce"))
	words("Billhook and axe",Vector2(52,135),27,Color("302d32"))
	words("Supported guard",Vector2(387,135),27,Color("302d32"))
	words("Heavy Slash",Vector2(767,135),27,Color("302d32"))
	var g := Ground.new()
	var guard := Vector2(540,605)
	colors.shadow(guard,1.72)
	colors.ground_actor(g,stock,guard,1.72)
	var frame := g.frame()
	var entry: Array = frame.region
	var tip := Vector2(entry[0],entry[1])+Study.xy(frame.pivot)+Study.xy(frame.polearm[1])*float(g.cels.neutral.units)
	var scale := float(g.cels.neutral.units)
	var region := Rect2(tip-Vector2(23.0,1.0)*scale,Vector2(56.0,61.0)*scale)
	scene.draw_texture_rect_region(colors.acting_sheets["ground-neutral"],Rect2(42,231,296,322.43),region)
	g.start("5Hs")
	for _i in 33: g.advance_attack()
	colors.shadow(Vector2(930,565),1.48)
	colors.ground_actor(g,stock,Vector2(930,565),1.48)
