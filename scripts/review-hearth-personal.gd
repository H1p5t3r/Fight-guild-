extends SceneTree
## Record normal inputs in the actual local matches. Positions and meter are staged between clips.
const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const CHAPTERS := [
	["Long Measure","Far Slash confirm into hard knockdown",142],
	["Long Measure","Block and punish",110],
	["Skewered!","Alloy recalled from knockdown",285],
	["Skewered!","Player 2 interrupts a weapon call",255],
	["Ground normals","Standing and crouching Punch",118],
	["Ground normals","Low sweep and rising Heavy",145],
	["Long Measure","Whiff punished by Far Slash",106]]
var scene: Bout
var mirror: Mirror
var chapter := -1
var tick := 0
var seen := false
var fired := false
var v := false


func _initialize() -> void: setup.call_deferred()

func setup() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=root.size
	next()
	physics_frame.connect(advance)

func press(key: Key, held := true) -> void:
	var e:=InputEventKey.new()
	e.keycode=key
	e.pressed=held
	scene._input(e)

func motion(owner: int, twice := false) -> void:
	var forward:=KEY_RIGHT if owner==0 else KEY_A
	var down:=KEY_DOWN if owner==0 else KEY_S
	for i in (2 if twice else 1):
		press(down)
		press(forward)
		press(down,false)
		if twice and i==0: press(forward,false)
	press(KEY_L if owner==0 else KEY_G)
	press(forward,false)

func spacing(gap: int) -> void:
	var a:=mirror.teams[0].assist
	var b:=mirror.teams[1].assist
	a.hearth_x=500-gap*.5
	b.hearth_x=500+gap*.5
	a.foe_x=b.hearth_x
	b.foe_x=a.hearth_x

func next() -> void:
	if chapter >= 0:
		if not seen:
			printerr("Missing recorded action in ",CHAPTERS[chapter][1])
			quit(1)
			return
		root.remove_child(scene)
		scene.free()
	chapter+=1
	if chapter==CHAPTERS.size():
		print("Seven gameplay chapters verified")
		quit()
		return
	tick=0
	seen=false
	fired=false
	v=false
	if chapter in [0,2]:
		scene=Bout.new()
		mirror=null
	else:
		mirror=Mirror.new()
		scene=mirror
	scene.area=[6,5,7,2,8,6,1][chapter]
	if DisplayServer.get_name()=="headless": scene.effects_gain=0
	root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.set_physics_process(false)
	scene.reset_round(false)
	scene.age=60
	match chapter:
		0:
			scene.calls.foe_x=scene.calls.hearth_x+205
			scene.attack_age=0
		1: spacing(160)
		2:
			scene.calls.hearth_x=375
			scene.calls.foe_x=scene.calls.hearth_x+95
			scene.ground.body.meter=Ground.Personal.SUPER_COST
		3:
			spacing(95)
			mirror.teams[1].moves.body.meter=Ground.Personal.SUPER_COST
			mirror.teams[0].health=300
		4: spacing(82)
		5: spacing(171)
		6: spacing(297)
	tag(CHAPTERS[chapter][0],101,26,Color("#ffe3a4"))
	tag(CHAPTERS[chapter][1],134,19,Color.WHITE)

func tag(copy: String, top: int, font_size: int, ink: Color) -> Label:
	var label:=Label.new()
	label.text=copy
	label.position=Vector2(52,top)
	label.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",ink)
	label.add_theme_constant_override("outline_size",5)
	scene.add_child(label)
	return label

func advance() -> void:
	if chapter>=CHAPTERS.size(): return
	match chapter:
		0:
			if tick==8: press(KEY_L)
			if scene.ground.confirmed and not fired:
				motion(0)
				fired=true
			if scene.rival_body.down_left>0: seen=true
		1:
			if tick==6: press(KEY_S)
			if tick==14: motion(0)
			if mirror.teams[1].guarded and not mirror.teams[1].stun and not fired:
				press(KEY_S,false)
				press(KEY_V)
				fired=true
			if mirror.teams[0].health<1000: seen=true
		2:
			if tick==8:
				var reveal:=Bout.Study.FLIGHT-Bout.Study.REVEAL
				scene.attack_age=32-reveal-1
				press(KEY_3)
			if scene.sample.down_age==4:
				scene.rival_body.jump(0)
				v=true
			if v and scene.rival_body.air_tick==5 and not fired:
				motion(0,true)
				fired=true
			if scene.rival_hp==580 and scene.rival_body.down_left>0: seen=true
		3:
			if tick==12: press(KEY_U)
			if tick==21: press(KEY_UP)
			if tick==26: motion(1,true)
			if scene.slam_takeout: seen=true
		4:
			if tick==12: press(KEY_J)
			if tick==53:
				press(KEY_DOWN)
				press(KEY_J)
			if tick==83: press(KEY_DOWN,false)
			if mirror.teams[1].health==940: seen=true
		5:
			if tick==10:
				press(KEY_DOWN)
				press(KEY_L)
			if tick==97:
				spacing(146)
				press(KEY_I)
			if mirror.teams[1].health==780: seen=true
		6:
			if tick==10: motion(0)
			if tick==35: press(KEY_G)
			if mirror.teams[0].health==890: seen=true
	scene._physics_process(1.0/60)
	tick+=1
	if tick==int(CHAPTERS[chapter][2]): next()
