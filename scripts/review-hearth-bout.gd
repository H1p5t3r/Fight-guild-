extends SceneTree
## A 60 Hz input replay of the local DLC bout. Each chapter sets only starting
## positions, guard timing or health. All attacks and returns run in the bout.
const Bout := preload("res://scripts/hearth_bout.gd")
var bout := Bout.new()
var chapter := -1
var tick := 0
var hits := 0
var tag := Label.new()
var last_health := 100
var pickup := false
var demonstrated := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	if DisplayServer.get_name() == "headless" and Engine.get_write_movie_path().is_empty():
		bout.effects_gain = 0
	root.add_child(bout)
	bout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bout.set_physics_process(false)
	bout.add_child(tag)
	tag.position = Vector2(52,105)
	tag.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	tag.add_theme_font_size_override("font_size",21)
	tag.add_theme_constant_override("outline_size",5)
	begin(0)
	physics_frame.connect(advance)

func press(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	bout._input(e)

func begin(segment: int) -> void:
	if (chapter in [1,2,3] and hits != 4) or (chapter in [4,5] and not demonstrated):
		push_error("Review chapter %d did not reproduce its expected outcome" % chapter)
		quit(1)
		return
	demonstrated = false
	chapter = segment
	tick = 0
	hits = 0
	pickup = false
	print("Chapter %d, %d display frames" % [segment,Engine.get_physics_frames()])
	if segment == 0: return
	bout.reset_round(false, -1 if segment == 3 else 1)
	bout.age = 60
	bout.attack_age = 0
	var gap := 205
	match segment:
		1:
			gap = 97
			tag.text = "Close Slash  ·  Far Slash  ·  Heavy Slash"
		2: tag.text = "Daggers  ·  Broadsword  ·  Far Slash"
		3: tag.text = "Same confirm, facing left"
		4:
			bout.attack_age = 60
			tag.text = "Hatchet on guard"
		5:
			# Anvil's missed shield check passes before Alloy reappears with the scythe.
			bout.attack_age = 20
			tag.text = "Scythe"
		6:
			gap = 170
			bout.rival_hp = 43
			tag.text = ""
	bout.calls.foe_x = bout.calls.hearth_x + gap * bout.calls.hearth_face
	last_health = bout.rival_hp

func advance() -> void:
	tick += 1
	match chapter:
		0:
			if tick > Bout.ENTRANCE_END+10: begin(1)
		1:
			if tick == 5: press(KEY_L)
			if tick >= 103: begin(2)
		2,3:
			if tick == 5: press(KEY_L)
			if hits == 3 and not pickup and bout.calls.clock - bout.calls.contact_at >= 10:
				press(KEY_L)
				pickup = true
			if (chapter == 2 and tick > 205) or (chapter == 3 and tick > 145):
				begin(chapter+1)
		4:
			if tick == 3: press(KEY_3)
			# This training defender stands his ground until the overhead arrives.
			if bout.normal_stun == 0 and tick <= 38: bout.attack_age = 60
			if tick >= 122: begin(5)
		5:
			if tick == 5: press(KEY_2)
			if tick >= 100: begin(6)
		6:
			if tick == 5: press(KEY_1)
			if hits == 1 and bout.calls.confirmed and bout.calls.calls == 1: press(KEY_4)
			if tick > 305 and bout.phase == "fight" and bout.round_fade.phase == "clear":
				print("DLC review complete")
				bout.free()
				quit()
				return
	bout._physics_process(1.0/60)
	if chapter == 4 and bout.sample.down_age == 0: demonstrated = true
	if chapter == 5 and not bout.sample.strike.is_empty():
		demonstrated = bout.sample.strike.weapon == "scythe" and bout.sample.strike.result == "hit"
	if chapter in [1,2,3,6] and bout.rival_hp < last_health:
		last_health = bout.rival_hp
		hits += 1
		print("Chapter %d, hit %d at tick %d" % [chapter,hits,tick])
		if chapter == 1:
			if hits == 1: press(KEY_L)
			if hits == 3: press(KEY_I)
		elif chapter in [2,3]:
			if hits == 1: press(KEY_1)
			if hits == 2: press(KEY_4)
