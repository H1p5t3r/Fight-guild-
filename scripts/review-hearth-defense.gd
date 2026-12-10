extends SceneTree
## Capture Hearth's local combat controller at its real 60 Hz, including contact hitstop.
const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const TITLES := ["Aerial Use This!", "Forward throw", "Back throw", "Blue Burst", "Gold Burst", "Guarded air Burst", "Back air dash", "Airborne weapon call"]
const NOTES := ["Jumping Heavy into Hatchet. Hearth recoils, then jabs while Alloy travels.",
	"From close guard, Hearth sends Anvil down the pitch.",
	"Player two throws past her own corner and switches sides.",
	"Hearth breaks out of a hit before the next swing.",
	"A clean hit fills the Momentum gauge.",
	"Hearth lands with 30 frames of recovery.",
	"A back air dash covers the distance between the two pitch marks.",
	"The throw covers the same 24 units and holds her jump height through release."]
const LENGTHS := [125,Bout.Defense.HOLD+64,Bout.Defense.HOLD+70,85,86,102,74,93]
const ORDER := [0,6,7,1,2,3,4,5]
var scene: Bout
var chapter_index := -1
var chapter := -1
var tick := 0
var triggered := false
var saw_contact := false
var passed := false

func _initialize() -> void: setup.call_deferred()

func setup() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	change()
	physics_frame.connect(advance)

func press(k: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = down
	scene._input(e)

func label(copy: String, y: int, font_size: int, colour: Color) -> void:
	var line := Label.new()
	line.text = copy
	line.position = Vector2(53,y)
	line.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	line.add_theme_font_size_override("font_size",font_size)
	line.add_theme_constant_override("outline_size",6)
	line.add_theme_color_override("font_color",colour)
	scene.add_child(line)

func change() -> void:
	if scene:
		if not passed:
			printerr("Missed live contact in ",TITLES[chapter])
			quit(1)
			return
		root.remove_child(scene)
		scene.free()
	chapter_index += 1
	if chapter_index >= ORDER.size():
		print("Eight live chapters verified")
		quit()
		return
	chapter = ORDER[chapter_index]
	tick = 0
	triggered = false
	saw_contact = false
	passed = false
	scene = Bout.new() if chapter == 1 else Mirror.new()
	if DisplayServer.get_name() == "headless": scene.effects_gain = 0
	scene.area = [6,3,7,4,8,6,6,6][chapter]
	root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.set_physics_process(false)
	scene.reset_round(true)
	scene.start_fighting()
	scene.age = 70
	if chapter == 2: scene.def_place(1,879,793,-1)
	else: scene.def_place(0,430,430+[166,92,86,92,130,130,240,240][chapter],1)
	label(TITLES[chapter],109,32,Color("ffd196"))
	label(NOTES[chapter],154,20,Color("fff4dc"))
	if chapter in [6,7]:
		var marks := Control.new()
		marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scene.add_child(marks)
		marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		marks.draw.connect(draw_marks.bind(marks))

func draw_marks(marks: Control) -> void:
	var cam := (scene as Mirror).framing()
	var units := scene.size.x*float(cam.zoom)/1000
	var zero := scene.size.x*(0.5-float(cam.center)*float(cam.zoom))
	var floor_y := ArenaStage.floor_line(scene.size)+float(cam.get("lift",0.0))+8
	for x in [406.0,430.0]:
		var at := Vector2(zero+x*units,floor_y)
		marks.draw_line(at,at+Vector2.DOWN*9,Color("ffe6a9"),2.5,true)
	marks.draw_line(Vector2(zero+406*units,floor_y+7),Vector2(zero+430*units,floor_y+7),Color("efb968"),1.5,true)

func advance() -> void:
	match chapter:
		0:
			if tick == 14:
				press(KEY_UP)
				press(KEY_I)
			if not triggered and scene.ground.confirmed:
				press(KEY_3)
				triggered = true
			if scene.ground.air_throw_tick == 4:
				saw_contact = true
				press(KEY_J)
			if saw_contact and scene.ground.move == "j.P" and not scene.calls.pending.is_empty(): passed = true
		1,2:
			if tick == 15:
				var direction := KEY_RIGHT if chapter==1 else KEY_D
				var p := KEY_J if chapter==1 else KEY_V
				var k := KEY_K if chapter==1 else KEY_F
				press(direction)
				press(p)
				press(k)
				press(k,false)
				press(p,false)
				press(direction,false)
			if absf(scene.def_x(0)-scene.def_x(1)) >= 339 and scene.def_hp(1 if chapter==1 else 0)==910: passed = true
		3:
			if tick == 15: press(KEY_F)
			if not triggered and scene.def_stun(0) > 0:
				press(KEY_N)
				triggered = true
			if triggered and not scene.defense.fighters[0].gold and scene.def_stun(1) == 28: passed = true
		4:
			if tick == 15: press(KEY_N)
			if scene.ground.body.meter == 10000: passed = true
		5:
			if tick == 12:
				press(KEY_UP)
				press(KEY_D)
			if tick == 28: press(KEY_N)
			if scene.ground.body.air_tick < 0 and scene.defense.fighters[0].air_blocked: passed = true
		6,7:
			if tick == 12: press(KEY_UP)
			if tick == 33:
				if chapter == 6:
					press(KEY_LEFT)
					press(KEY_SPACE)
					press(KEY_LEFT,false)
				else: press(KEY_4)
			if is_equal_approx(scene.def_x(0),406): passed = true
			(scene.get_child(-1) as Control).queue_redraw()
	scene._physics_process(1.0/60.0)
	scene.hint.hide()
	tick += 1
	if tick == LENGTHS[chapter]: change()
