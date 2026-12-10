extends SceneTree
## Play real local bouts and re-sample the simulation for the two slow replays.
const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const TITLES := ["Forward throw", "Back throw", "Forward throw replay", "Back throw replay", "Solo throw"]
const NOTES := ["Hearth lifts. Alloy meets the launch with a knee and a side kick.",
	"Player two turns the grip over. Alloy cartwheels into a descending kick.",
	"Half speed","Half speed","Alloy is recovering from a punished Hatchet."]
const LIVE := Bout.Defense.HOLD+54
const HALF_SPEED := 2*Bout.Defense.HOLD+56
const LENGTHS := [LIVE,LIVE,HALF_SPEED,HALF_SPEED,LIVE]
var scene: Bout
var chapter := -1
var tick := 0
var contacts := 0
var released := false
var captions: Array[Label] = []

func _initialize() -> void: setup.call_deferred()

func setup() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	next_take()
	physics_frame.connect(advance)

func label(words: String, y: int, font_size: int, color: Color) -> void:
	var title := Label.new()
	title.position = Vector2(53,y)
	title.text = words
	title.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	title.add_theme_font_size_override("font_size",font_size)
	title.add_theme_color_override("font_color",color)
	title.add_theme_constant_override("outline_size",6)
	scene.add_child(title)
	captions.append(title)

func press(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	scene._input(e)

func next_take() -> void:
	if scene:
		if not released or contacts != (0 if chapter==4 else 2):
			printerr("Incomplete throw in ",TITLES[chapter]," (",contacts," partner contacts)")
			quit(1)
			return
		root.remove_child(scene)
		scene.free()
	chapter += 1
	if chapter == TITLES.size():
		print("All five gameplay takes verified")
		quit()
		return
	tick = 0
	contacts = 0
	released = false
	captions.clear()
	var back := chapter in [1,3]
	scene = Mirror.new() if back else Bout.new()
	if DisplayServer.get_name()=="headless": scene.effects_gain = 0
	scene.area = 7 if back else 6
	root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.set_physics_process(false)
	scene.reset_round(true)
	scene.start_fighting()
	scene.age = 70
	if back: scene.def_place(1,614,529,-1)
	else: scene.def_place(0,406,491,1)
	if chapter == 4:
		scene.calls.use_this("hatchet",scene.calls.foe_x,"block")
		for n in 110:
			scene.sample = scene.calls.next_frame()
			if scene.sample.vulnerable and scene.calls.confirm_opponent_hit(scene.sample): break
		if scene.calls.phase != "knockdown":
			printerr("Could not stage the Hatchet punish")
			quit(1)
			return
	label(TITLES[chapter],110,32,Color("ffd196"))
	label(NOTES[chapter],153,20,Color("fff4dc"))

func advance() -> void:
	var back := chapter in [1,3]
	if tick == 16:
		var direction := KEY_D if back else KEY_RIGHT
		var punch := KEY_V if back else KEY_J
		var kick := KEY_F if back else KEY_K
		for key: Key in [direction,punch,kick]: press(key,true)
		for key: Key in [kick,punch,direction]: press(key,false)
	if chapter not in [2,3] or tick % 2 == 0:
		scene._physics_process(1.0/60)
		if scene.defense.owner >= 0:
			if scene.defense.motion.joined and scene.defense.tick in [Bout.Defense.Throw.FIRST,Bout.Defense.Throw.LAST]:
				contacts += 1
		elif not released and absf(scene.def_x(1)-scene.def_x(0)) >= 339:
			released = scene.def_hp(0 if back else 1) == 910
	scene.hint.hide()
	for title in captions:
		title.visible = scene.defense.owner < 0 or scene.defense.tick < Bout.Defense.Throw.JOIN
	tick += 1
	if tick >= LENGTHS[chapter]: next_take()
