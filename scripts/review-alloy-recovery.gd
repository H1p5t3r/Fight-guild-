extends SceneTree
## Record the playable mirror, a blocked Hatchet punish, and the same roll enlarged.
const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Art := preload("res://scripts/hearth_field_art.gd")
const Study := preload("res://scripts/alloy_controller.gd")
const STEP := 1.0/60
var scene: Control
var mirror: Mirror
var bout: Bout
var art := Art.new()
var chapter := -1
var tick := 0
var total := 0
var chained := false
var caught: Array[String] = []
var saw_block := false
var saw_down := false
var saw_wake := false
var roll: Array[Dictionary] = []
var comparisons: Array[Dictionary] = []

func _initialize() -> void:
	begin.call_deferred()

func begin() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	art.load_match_art()
	art.study = Study.new(art.data)
	for result in ["block","hit"]:
		var sim := Study.new(art.data)
		sim.use_this("hatchet",sim.foe_x,result)
		var sample := {}
		for age in Study.FLIGHT+sim.beat("hatchet","contact")+2:
			sample = sim.next_frame()
		comparisons.append(sample)
	next_chapter()
	physics_frame.connect(advance)

func next_chapter() -> void:
	if chapter == 0 and (not chained or caught.size()!=3):
		printerr("Mirror did not show all three catches: ",caught)
		quit(1)
		return
	if chapter == 1 and (not saw_block or not saw_wake or roll.size()<40):
		printerr("Missing the blocked Hatchet, knockdown or exit: ",[saw_block,saw_down,saw_wake,roll.size()])
		quit(1)
		return
	if is_instance_valid(scene):
		root.remove_child(scene)
		scene.free()
	chapter += 1
	tick = 0
	match chapter:
		0:
			mirror = Mirror.new()
			mirror.area = 8
			scene = mirror
		1:
			bout = Bout.new()
			bout.area = 6
			scene = bout
		2:
			scene = Control.new()
			scene.material = art.palette()
		_:
			print("Verified three mirror catches, the Hatchet punish and the complete protected roll in ",total," frames")
			quit()
			return
	if scene is Bout and DisplayServer.get_name()=="headless": scene.effects_gain=0
	root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.set_physics_process(false)
	if chapter == 0:
		mirror.reset_round(false)
		mirror.age = 65
		tag("Use This!   /   Local mirror")
	elif chapter == 1:
		bout.reset_round(false)
		bout.calls.hearth_x = 275
		bout.calls.foe_x = 635
		bout.age = 65
		tag("Hatchet   /   Block and punish")
	else:
		art.canvas = scene
		scene.draw.connect(draw_replay)
		scene.queue_redraw()

func tag(line: String) -> void:
	var label := Label.new()
	label.position = Vector2(52,108)
	label.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	label.add_theme_font_size_override("font_size",22)
	label.add_theme_constant_override("outline_size",5)
	label.text = line
	scene.add_child(label)

func press(target: Control,code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	target._input(event)

func advance() -> void:
	tick += 1
	total += 1
	match chapter:
		0:
			if tick==22: press(mirror,KEY_1)
			if mirror.teams[0].assist.confirmed and not chained:
				chained=true
				press(mirror,KEY_4)
			if tick==149: press(mirror,KEY_T)
			mirror._physics_process(STEP)
			for player in mirror.teams:
				var id: String = player.view.attack
				if id!="" and id not in caught: caught.append(id)
			if tick>=232: next_chapter()
		1:
			if tick==22: press(bout,KEY_3)
			# Have Anvil stand-block the opener. His counter and all later movement
			# run through the ordinary opponent controller.
			if not saw_block: bout.attack_age=65
			bout._physics_process(STEP)
			var s := bout.sample
			if not s.strike.is_empty() and s.strike.result=="block": saw_block=true
			if s.down_age==0: saw_down=true
			if saw_down and s.down_age<0: saw_wake=true
			if s.down_age>=Study.ROLL_START-8:
				roll.append(s.duplicate(true))
			if tick>=369: next_chapter()
		2:
			scene.queue_redraw()
			if tick>=roll.size()*3+36: next_chapter()

func label(line: String, at: Vector2, pixels: int, tint: Color) -> void:
	scene.draw_string(GuildTheme.SEMIBOLD,at,line,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,tint)

func draw_replay() -> void:
	var ink := Color("282729")
	var note := Color("675f58")
	scene.draw_rect(Rect2(0,0,1280,720),Color("efeade"))
	scene.draw_rect(Rect2(40,108,700,554),Color("ded8ca"))
	scene.draw_rect(Rect2(756,108,484,554),Color("e4ded1"))
	label("Alloy",Vector2(44,69),48,ink)
	label("Shoulder roll",Vector2(66,167),34,ink)
	label("⅓ speed",Vector2(69,208),23,note)
	label("Punish window",Vector2(783,167),34,ink)
	label("Hatchet follow-through",Vector2(784,208),23,note)
	var frame := clampi((tick-12)/3,0,roll.size()-1)
	var s := roll[frame]
	var units := 2.55
	var zero := Vector2(450-float(roll[0].x)*units,525)
	var lane := Vector2(0,Study.REAR_Y)*units
	scene.draw_line(Vector2(65,526),Vector2(709,526),Color("b9ad98"),2)
	var view := Study.return_projection(s,zero,units,lane)
	if s.plane=="rear":
		art.draw_retriever(s,zero,units,lane)
	else:
		art.shadow(view.at,units)
		art.show_alloy(s,view.at,units)
	for i in 2:
		var foot := Vector2(868+221*i,527)
		art.shadow(foot,1.1)
		art.show_alloy(comparisons[i],foot,1.12)
		label("Exposed" if i==0 else "Invincible",Vector2(796+219*i,589),25,ink)
