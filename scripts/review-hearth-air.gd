extends SceneTree
## Record the local mirror and compare Hearth's live controller with native Smoke.
const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Probe := preload("res://tests/hearth_smoke_probe.gd")
const CHAPTERS := [
	["Hearth’s short hop", "Empty hop, forward air dash, then back air dash", 208],
	["Jumping Punch", "Meet the other captain in the air", 76],
	["Jumping Kick", "Drop the lead boot onto a grounded opponent", 76],
	["Jumping Slash", "Cut with the billhook tip, then dash back on block", 91],
	["Jumping Heavy", "Bring the axe head down on the standing opponent", 88],
	["Smoke   ·   Venom Sabre", "The empty hop gets caught", 92],
	["Smoke   ·   Venom Sabre", "Forward air dash at the crest", 98],
	["Smoke   ·   Far Obsidian", "Back air dash clears the edge of the pillar", 179]]
const BUTTONS := [KEY_J, KEY_K, KEY_L, KEY_I]
const GAPS := [99, 92, 201, 166]
const LIFT := 12
var scene: Bout
var mirror: Mirror
var study: SmokeSpacing
var chapter := -1
var tick := 0
var contacts := 0
var departures := 0
var canceled := false

# Smoke runs the shipping combat model. The off-screen native dummy defines
# facing only. Compare those active boxes directly with the DLC captain.
class SmokeSpacing extends Bout:
	var probe := Probe.new()
	var paint := {}
	var sound := CombatAudio.new()
	var hit := false
	var active_seen := false
	var above := false
	var slot: int

	func _ready() -> void:
		super._ready()
		for node in get_children():
			if node is Label and node.text == "Anvil": node.text = "Smoke"
		add_child(sound)
		sound.enabled = true
		sound.volume = effects_gain
		move_child(anvil, 0)
		anvil.show()

	func place(x: float, move_id: int) -> void:
		slot = move_id
		calls.hearth_x = x
		calls.foe_x = 670
		probe.reset(1)
		paint = probe.model.state()

	func fight_tick() -> void:
		hearth_stun = maxi(0, hearth_stun - 1)
		var dx := ground.advance_fighter(walking(), crouching(), hearth_stun, 1)
		calls.hearth_x += dx
		ground.step_motion(dx, false)
		air_foley(ground)
		update_rack(calls, ground)
		sample = calls.next_frame()
		probe.model.step(0, 0)
		paint = probe.model.state()
		sound.consume(probe.model, probe.model.frame()-1, effects_gain > 0)
		calls.foe_x = float(paint.players[0].x) * .01
		for box in probe.attack_boxes():
			active_seen = true
			for hurt in ground.hurtboxes(calls.hearth_x, 1):
				if hurt.end.x > box.position.x and hurt.position.x < box.end.x and hurt.end.y <= box.position.y:
					above = true
				if not hit and hurt.intersects(box):
					hit = true
					hearth_stun = 14
					contact_feedback(hurt.intersection(box).get_center(), "cut", false, -1, 2)

	func draw_rival(at: Vector2, units: float) -> void:
		if paint.is_empty(): return
		var actor: Dictionary = paint.players[0]
		var frame := FighterArt.attack_pose(probe.model, actor)
		var sheet: String = frame.get("phase", FighterArt.PHASES[actor.posePhase])
		var pose: int = frame.get("pose", actor.poseIndex)
		FighterArt.apply(anvil, 2, sheet, pose, units, actor.facing, actor.idleTime)
		CombatMovement.apply(anvil, actor, probe.model.movement(2), units, probe.model.locomotion.at(paint.frame, 0))
		anvil.position = at - Vector2.DOWN * float(actor.y) * .01 * units
		for q: Dictionary in paint.projectiles:
			var cel := FighterArt.projectile_art(2, q.move, q.life, q.age)
			if not FighterArt.textures.has(cel.file): FighterArt.textures[cel.file] = load(FighterArt.DIRECTORY + str(cel.file))
			var tex: Texture2D = FighterArt.textures[cel.file]
			var r: Array = cel.region
			var extent := Vector2(q.width, q.height) * .01 * units
			var center := at + Vector2(q.x - actor.x, -q.y) * .01 * units
			draw_set_transform(center, 0, Vector2(q.facing, 1))
			draw_texture_rect_region(tex, Rect2(-extent * .5, extent), Rect2(r[0], r[1], r[2], r[3]))
			draw_set_transform(Vector2.ZERO)

func _initialize() -> void:
	setup.call_deferred()

func setup() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	next_chapter()
	physics_frame.connect(advance)

func press(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	scene._input(event)

func tag(copy: String, top: int, font_size: int, ink: Color) -> void:
	var label := Label.new()
	label.text = copy
	label.position = Vector2(52, top)
	label.add_theme_font_override("font", GuildTheme.SEMIBOLD)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_constant_override("outline_size", 5)
	scene.add_child(label)

func verified() -> bool:
	if chapter == 0: return departures == 2 and scene.ground.body.air_tick < 0
	if chapter <= 4: return contacts > 0 and (chapter != 3 or canceled)
	return study.active_seen and study.hit == (chapter == 5) and (chapter == 5 or study.above) and study.ground.body.air_tick < 0

func next_chapter() -> void:
	if chapter >= 0:
		if not verified():
			printerr("Aerial recording missed ", CHAPTERS[chapter][0], " #", chapter)
			set_meta("failed", true)
			quit(1)
			return
		root.remove_child(scene)
		scene.free()
	chapter += 1
	if chapter == CHAPTERS.size():
		print("Eight aerial chapters verified")
		quit()
		return
	tick = 0
	contacts = 0
	departures = 0
	canceled = false
	if chapter <= 4:
		mirror = Mirror.new()
		scene = mirror
	else:
		study = SmokeSpacing.new()
		scene = study
	scene.area = [6, 3, 7, 4, 8, 3, 3, 3][chapter]
	if DisplayServer.get_name() == "headless": scene.effects_gain = 0
	root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.set_physics_process(false)
	scene.reset_round(false)
	scene.age = 70
	if chapter > 0 and chapter <= 4:
		for i in 2:
			var p := mirror.teams[i].assist
			p.hearth_x = 500 + (i - .5) * GAPS[chapter - 1]
			p.foe_x = 1000 - p.hearth_x
	elif chapter >= 5:
		study.place(284 if chapter == 7 else 480, Probe.Cast.FAR_OBSIDIAN if chapter == 7 else Probe.Cast.VENOM_SABRE)
		# The spacing comparison records collision only, not damage exchange.
		for bar: ProgressBar in scene.bars: bar.hide()
	scene.hint.hide()
	scene.momentum.hide()
	tag(CHAPTERS[chapter][0], 624, 30, Color("ffe1a4"))
	tag(CHAPTERS[chapter][1], 667, 21, Color.WHITE)

func advance() -> void:
	if chapter >= CHAPTERS.size() or has_meta("failed"): return
	if chapter == 0:
		if tick in [12, 67, 139]: press(KEY_UP)
		if tick in [88, 160]:
			if tick == 160: press(KEY_LEFT)
			press(KEY_SPACE)
			press(KEY_LEFT, false)
			if scene.ground.body.dash_age == 0: departures += 1
	elif chapter <= 4:
		var id := chapter - 1
		if tick == LIFT:
			press(KEY_UP)
			if id in [0, 2]: press(KEY_W)
			press(BUTTONS[id])
		var atk := mirror.teams[0].moves
		if id == 2 and atk.move == "j.S" and atk.tick == int(Bout.Ground.MOVES["j.S"].startup)-1:
			press(KEY_D)
		if atk.confirmed:
			contacts += 1
			if id == 2 and atk.last_hit_blocked and not canceled:
				press(KEY_LEFT)
				press(KEY_SPACE)
				press(KEY_LEFT, false)
				press(KEY_D, false)
		if id == 2 and atk.body.dash_age >= 0 and not atk.body.forward_dash: canceled = true
	else:
		if tick == LIFT: press(KEY_UP)
		if tick == LIFT + (8 if chapter == 7 else 20):
			if not study.probe.cast(study.slot): push_error("Smoke cast failed")
		if chapter >= 6 and tick == LIFT + 21:
			if chapter == 7: press(KEY_LEFT)
			press(KEY_SPACE)
			press(KEY_LEFT, false)
	scene._physics_process(1.0 / 60)
	scene.momentum.hide()
	tick += 1
	if tick == int(CHAPTERS[chapter][2]): next_chapter()
