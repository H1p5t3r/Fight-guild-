extends SceneTree
## A 60 Hz input replay of the local DLC bout. Each chapter sets only starting
## positions, guard timing or health. All attacks and returns run in the bout.
const Bout := preload("res://scripts/hearth_bout.gd")
var bout := Bout.new()
var chapter := -1
var tick := 0
var hits := 0
var tag := Label.new()
var last_health := 1000
var pickup := false
var demonstrated := false
var weapon_pass := false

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
	weapon_pass = OS.get_cmdline_user_args().has("--weapon-pass")
	begin(1 if weapon_pass else 0)
	physics_frame.connect(advance)

func press(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	bout._input(e)

func begin(segment: int) -> void:
	if (chapter in [1,2,3] and hits != 4) or (chapter in [4,5,6,7,8] and not demonstrated):
		push_error("Review chapter %d did not reproduce its expected outcome" % chapter)
		quit(1)
		return
	if segment > 8:
		print("DLC review complete")
		bout.free()
		quit()
		return
	demonstrated = false
	chapter = segment
	tick = 0
	hits = 0
	pickup = false
	print("Chapter %d, %d display frames" % [segment,Engine.get_physics_frames()])
	if segment == 0: return
	bout.reset_round(false,-1 if segment in [3,6,8] else 1)
	bout.age = 60
	bout.attack_age = 0
	var gap := 205
	match segment:
		1:
			gap = 97
			tag.text = "Close Slash  ·  Far Slash  ·  Heavy Slash"
		2: tag.text = "Daggers  ·  Broadsword sendback  ·  Far Slash"
		3: tag.text = "The same confirm from the right"
		4: tag.text = "Hatchet  ·  overhead on guard"
		5: tag.text = "Scythe  ·  rising cut"
		6:
			gap = 208
			tag.text = "Heavy Slash  ·  Anvil blocks"
		7:
			gap = 180
			bout.rival_hp = 430
			tag.text = "Victory  ·  above half health"
		8:
			gap = 205
			bout.rival_hp = 110
			bout.hp = 390
			tag.text = "Victory  ·  below half health"
	bout.calls.foe_x = bout.calls.hearth_x + gap * bout.calls.hearth_face
	last_health = bout.rival_hp

func advance() -> void:
	tick += 1
	match chapter:
		0:
			if tick > Bout.ENTRANCE_END+10: begin(1)
		1:
			if tick == 12: press(KEY_L)
			if tick >= 158: begin(2)
		2,3:
			if tick == 12: press(KEY_L)
			if hits == 3 and not pickup and bout.calls.clock - bout.calls.contact_at >= 10:
				press(KEY_L)
				pickup = true
			if tick >= 200: begin(4 if weapon_pass else chapter+1)
		4:
			if tick == 10: press(KEY_3)
			if hits == 0: bout.attack_age = 60
			if tick >= 113: begin(5)
		5:
			if tick == 8: press(KEY_2)
			if tick >= 110: begin(6)
		6:
			if tick == 10: press(KEY_I)
			if hits == 0: bout.attack_age = 62
			if tick >= 118: begin(7)
		7,8:
			if tick == 10: press(KEY_1 if chapter == 7 else KEY_L)
			if chapter == 7 and hits == 1 and bout.calls.confirmed and bout.calls.calls == 1: press(KEY_4)
			if bout.phase == "result" and bout.age >= 38:
				demonstrated = bout.result_take == ("turn" if chapter == 7 else "catch")
				begin(chapter+1)
				return
			if tick > 470:
				push_error("Victory replay failed to reach the winner call")
				quit(1)
				return
	bout._physics_process(1.0/60)
	if chapter == 4:
		if not bout.sample.strike.is_empty(): hits = 1
		if bout.sample.down_age == 0: demonstrated = true
	if chapter == 5 and not bout.sample.strike.is_empty():
		demonstrated = bout.sample.strike.weapon == "scythe" and bout.sample.strike.result == "hit"
	if chapter == 6:
		if hits == 0 and bout.ground.last_hit_blocked:
			hits = 1
			press(KEY_1)
			press(KEY_DOWN)
		if hits == 1 and bout.hp < Bout.MAX_HP:
			demonstrated = not bout.hearth_guarded and bout.calls.rack.stock("daggers") == 2
			tag.text = "Anvil punishes the recovery"
	if chapter in [1,2,3,7,8] and bout.rival_hp < last_health:
		last_health = bout.rival_hp
		hits += 1
		print("Chapter %d, hit %d at tick %d" % [chapter,hits,tick])
		if chapter == 1:
			if hits == 1: press(KEY_L)
			if hits == 3: press(KEY_I)
		elif chapter in [2,3]:
			if hits == 1: press(KEY_1)
			if hits == 2: press(KEY_4)
