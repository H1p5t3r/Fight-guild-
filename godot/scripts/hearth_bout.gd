extends Control
## Local DLC bout on Tideforge. Acting and weapon calls share the pitch and clock.

signal finished
signal main_menu_requested
const Study := preload("res://scripts/alloy_controller.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const Personal := preload("res://scripts/hearth_personal.gd")
const Capture := preload("res://scripts/hearth_capture.gd")
const FieldArt := preload("res://scripts/hearth_field_art.gd")
const Defense := preload("res://scripts/hearth_defense.gd")
# Face landmarks in the unmirrored paintings, ordered from left to right.
# Instruction shows Hearth giving the signal. Skewered! leads with Alloy.
const INSTRUCTION_FACES: Array[Rect2] = [Rect2(.25, .115, .112, .285), Rect2(.802, .125, .069, .230)]
const SKEWERED_FACES: Array[Rect2] = [Rect2(.207, .098, .139, .405), Rect2(.687, .109, .133, .377)]
const WEAPONS := ["daggers", "scythe", "hatchet", "broadsword"]
const TAKEOUT_TICKS := 48
const FALL_TICKS := 22
const DOWN_HOLD := 12
const VICTORY_TICKS := 150
const WINNER_HOLD := 72
const CONTACT_SOUNDS := {
	"body":preload("res://assets/audio/combat-v2/hit_body.wav"),
	"blunt":preload("res://assets/audio/combat-v2/hit_staff.wav"),
	"cut":preload("res://assets/audio/combat-v2/hit_cut.wav"),
	"pierce":preload("res://assets/audio/combat-v2/hit_spear.wav"),
	"shield":preload("res://assets/audio/combat-v2/hit_shield.wav"),
	"block":preload("res://assets/audio/combat-v2/block.wav"),
}
const MAX_HP := 1000
# The DLC move tables express damage in percentage points of a full life bar.
const HP_PER_POINT := 10
const AREA := Study.AREA
enum Counter { NONE, CHECK_ALLOY, STEP_TO_HEARTH }
const SHIELD_CONTACT := {Counter.NONE:32, Counter.CHECK_ALLOY:7, Counter.STEP_TO_HEARTH:15}
const SHIELD_END := {Counter.NONE:86, Counter.CHECK_ALLOY:25, Counter.STEP_TO_HEARTH:32}
const SHIELD_STEP := 6.0
const SHIELD_STEP_TICKS := 12
const ANVIL_REACH := 110.0
# The raised handoff reaches 247.1 world units. Frame that same height for
# the entire bout so the weapon stays clear of the HUD without a zoom on attack.
const FRAME_HEIGHT := 250.0
# The upright billhook in Jumping Punch reaches 226 units above her flight pivot.
const AIR_HEADROOM := 228.0
const STRIDE := [0, 7, 14, 22, 29, 36]
const FIRST_LINE := 78
const ANVIL_ENTRY := 162
const ANVIL_LINE := 248
const LAST_LINE := 338
const SHARED_FINISH := 406
const POMMEL_KNOCK := 416
const ENTRANCE_END := 477
const HANDOFF := [44, 51, 58, 68, FIRST_LINE, SHARED_FINISH]
const FIRST_SYLLABLES := [[4,10],[15,20],[26,32],[39,48],[58,67]]
const LAST_SYLLABLES := [[3,13],[28,34],[39,49]]
const LOSS := [0, 10, 19, 31, 41, 50, 74, 92]
const CATCH := [0, 14, 23, 32, 41, 56, 72, 90]
const TURN := [0, 14, 26, 44]
const CHECK := [52, 62, 76, 99]

var rival_character := 0
var area := AREA
var ground := Ground.new()
var rival_body := Personal.new()
var sequence := Capture.new()
var flash := SuperFreeze.new()
var slam_takeout := false
var thrown_loser := -1
var flash_left := 0
var flash_owner := 0
var flash_assist: Study
var flash_view := {}
var programming := false
var program_pad := false
var program_pressed := {}
var strip := preload("res://scripts/hearth_instruction_strip.gd").new()
var axis_x := 0
var axis_down := false
var momentum := Label.new()
var left := false
var right := false
var stop_ticks := 0
var normal_stun := 0
var blocked := false
var low_block := false
var hearth_stun := 0
var hearth_guarded := false
var pending_counter := Counter.NONE
var counter := Counter.NONE
var check_face := -1
var impact := {}
var reduced_motion := false
var result_take := ""
var fall_start := 0.0
var joined_acting := false
var round_fade := RoundFade.new()
var buffered := ""
var triggers := {}
var recoil := "chest"
var stun_duration := 0
var art := FieldArt.new()
var calls: Study
var sample: Dictionary
var anvil := Sprite2D.new()
var phase := "arrival"
var age := 0
var hp := MAX_HP
var rival_hp := MAX_HP
var effects_gain := 0.65
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var guard := false
var attack_age := -1
var score := MatchScore.new()
var caption := Label.new()
var hint := Label.new()
const RackDisplay := preload("res://scripts/hearth_rack_display.gd")
const CONTROL_GUIDE := "Move  ← →     Guard  ↓     Hop  ↑     Dash  Space / L3\nNormals  J K L I     Use This!  1–4     Throw  ←/→ + J+K     Burst  N / R3"
const PAD_GUIDE := "Pad     Move  D-pad / stick     Normals  B A LT RT     Use This!  X Y LB RB\nThrow  ←/→ + B+A     Burst  R3"
const SECOND_GUIDE := "P2     Move  A D     Guard  S     Hop  W     Dash  E\nNormals  V F G H     Use This!  R T Y U     Throw  A/D + V+F     Burst  B"
var inventory := RackDisplay.new()
var controls := Label.new()
var bars: Array[ProgressBar] = []
var defense := Defense.new()
var lamps := BurstScoreboard.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for i in 6:
		var voice := AudioStreamPlayer.new()
		if AudioServer.get_bus_index("Combat") >= 0: voice.bus = "Combat"
		add_child(voice)
		voices.append(voice)
	art.canvas = self
	material = art.palette()
	art.load_match_art()
	add_child(anvil)
	anvil.hide() # Draw the current rival cel between the gameplay layers.
	for side in 2:
		var bar := ProgressBar.new()
		bar.position = Vector2(52 + side * 674, 50)
		bar.size = Vector2(500, 19)
		bar.max_value = MAX_HP
		bar.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("ef832e") if side == 0 else Color("d2bd86")
		bar.add_theme_stylebox_override("fill", fill)
		var track := StyleBoxFlat.new()
		track.bg_color = Color("252735")
		bar.add_theme_stylebox_override("background", track)
		bars.append(bar)
		add_child(bar)
		var nameplate := Label.new()
		add_child(nameplate)
		nameplate.position = Vector2(bar.position.x, 15)
		nameplate.add_theme_constant_override("outline_size", 4)
		nameplate.text = "Hearth" if side == 0 else CombatModel.CHARACTERS[rival_character]
		nameplate.add_theme_font_override("font", GuildTheme.SEMIBOLD)
		nameplate.add_theme_font_size_override("font_size", 26)
	caption.add_theme_constant_override("outline_size", 5)
	add_child(caption)
	caption.position = Vector2(70, 88)
	caption.size = Vector2(1140, 44)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 30)
	hint.add_theme_constant_override("outline_size", 4)
	add_child(hint)
	hint.position = Vector2(52, 677)
	hint.add_theme_font_size_override("font_size", 20)
	inventory.position = Vector2(52,72)
	add_child(inventory)
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	controls.add_theme_font_size_override("font_size",20)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("1b1d20fa")
	for edge in [SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM,SIDE_LEFT]: panel.set_content_margin(edge,24)
	controls.add_theme_stylebox_override("normal",panel)
	controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	controls.grow_vertical = Control.GROW_DIRECTION_BOTH
	controls.z_index = 10
	controls.hide()
	add_child(controls)
	momentum.position = Vector2(52,638)
	momentum.size = Vector2(1176,30)
	momentum.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	momentum.add_theme_font_size_override("font_size",20)
	momentum.add_theme_constant_override("outline_size",4)
	add_child(momentum)
	lamps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lamps.position = Vector2(0,-48)
	lamps.size = Vector2(1280,100)
	add_child(lamps)
	add_child(flash)
	flash.add_child(strip)
	add_child(round_fade)
	round_fade.covered.connect(change_scrum)
	get_window().focus_exited.connect(release_directions)
	reset_round(true)

func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null

func release_directions() -> void:
	for f in defense.fighters:
		f.pressed.clear()
		f.request = ""
	left = false
	right = false
	guard = false
	triggers.clear()
	program_pressed.clear()
	axis_x = 0
	axis_down = false
	ground.body.clear_input()

func reset_round(entrance: bool, facing := 1) -> void:
	defense.reset(entrance)
	calls = Study.new(art.data, area)
	art.study = calls
	calls.hearth_face = facing
	if facing < 0:
		calls.hearth_x = 1000.0 - Study.HEARTH_X
		calls.foe_x = 1000.0 - Study.OPPONENT
		calls.ax = calls.hearth_x
	sample = calls.next_frame()
	hp = MAX_HP
	rival_hp = MAX_HP
	release_directions()
	stop_ticks = 0
	hearth_stun = 0
	hearth_guarded = false
	ground.start_reaction(0,false)
	low_block = false
	pending_counter = Counter.NONE
	counter = Counter.NONE
	impact.clear()
	result_take = ""
	joined_acting = false
	normal_stun = 0
	blocked = false
	buffered = ""
	ground.interrupt()
	ground.body.reset()
	rival_body.reset()
	sequence.owner = -1
	reset_flash()
	slam_takeout = false
	thrown_loser = -1
	attack_age = -1
	age = 0
	phase = "arrival" if entrance else "fight"
	update_hud()

func walking() -> int:
	return clampi(int(right)-int(left)+axis_x,-1,1)

func crouching() -> bool:
	return guard or axis_down

func leave_event(event: InputEvent) -> bool:
	if phase == "fight" and event is InputEventJoypadButton:
		return event.pressed and event.button_index == JOY_BUTTON_BACK
	return event.is_action_pressed("ui_cancel")

func controls_event(event: InputEvent, mirror := false) -> bool:
	if phase != "fight": return false
	var toggle: bool = (event is InputEventKey and event.keycode == KEY_F1) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START)
	if toggle and event.is_pressed() and not event.is_echo():
		controls.visible = not controls.visible
		if controls.visible:
			release_directions()
			controls.text = "Paused\n\n" + CONTROL_GUIDE + ("\n\n" + SECOND_GUIDE if mirror else "") + "\n\n" + PAD_GUIDE + "\n\nF1 / Start   Resume"
			controls.reset_size()
	elif controls.visible and leave_event(event):
		controls.hide()
	elif not controls.visible:
		return false
	get_viewport().set_input_as_handled()
	return true

func _input(event: InputEvent) -> void:
	if controls_event(event): return
	if leave_event(event):
		if phase == "result" and score.finished():
			main_menu_requested.emit()
		get_viewport().set_input_as_handled()
		finished.emit()
		return
	if phase == "fight" and flash_left > 0 and programming:
		var button := weapon_button(event)
		if button >= 0:
			enter_program(0,WEAPONS[button],event.is_pressed(),event.is_echo(),event is InputEventJoypadButton)
			get_viewport().set_input_as_handled()
			return
	if phase == "fight" and event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_LEFT_X: axis_x = int(signf(event.axis_value)) if absf(event.axis_value) > .45 else 0
		if event.axis == JOY_AXIS_LEFT_Y: axis_down = event.axis_value > .45
	if phase == "fight" and event.is_action("ui_left") and not event is InputEventJoypadMotion:
		left = event.is_pressed()
	if phase == "fight" and event.is_action("ui_right") and not event is InputEventJoypadMotion:
		right = event.is_pressed()
	if event.is_action("ui_down") and not event is InputEventJoypadMotion:
		guard = event.is_pressed()
	if phase == "fight":
		ground.body.sample_direction(walking(),crouching(),calls.hearth_face)
		var twice := ground.body.horizontal_tap(walking())
		var button := defense_button(event)
		if not button.is_empty() and not event.is_echo():
			var chord := defense.chord(0,button,event.is_pressed(),walking()*calls.hearth_face)
			if not chord.is_empty(): defense.request(0,chord,self)
			if not chord.is_empty() or button in ["burst","drive"]:
				get_viewport().set_input_as_handled()
				return
		if defense.locked(0): return
		if sequence.owner >= 0 or flash_left > 0: return
		var dash_button: bool = (event is InputEventKey and event.keycode == KEY_SPACE) or (
			event is InputEventJoypadButton and event.button_index == JOY_BUTTON_LEFT_STICK)
		if twice or (dash_button and event.is_pressed() and not event.is_echo()):
			var side := walking() if walking() != 0 else calls.hearth_face
			if hearth_stun == 0 and ground.can_air_dash():
				if stop_ticks > 0: buffered = "dash_left" if side < 0 else "dash_right"
				else: ground.air_dash(side, calls.hearth_face, calls.hearth_x)
			if dash_button:
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("ui_up") or (event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y and event.axis_value < -.55 and not triggers.get("up",false)):
			if hearth_stun == 0 and ground.move.is_empty():
				if stop_ticks > 0: buffered = "jump"
				else: ground.body.jump(walking())
			triggers.up = true
		elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y and event.axis_value > -.35: triggers.up = false
	if phase == "fight" and event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var held: bool = event.axis_value > 0.5
		if held and not triggers.get(event.axis, false):
			request_normal("Slash" if event.axis == JOY_AXIS_TRIGGER_LEFT else "Heavy")
		triggers[event.axis] = held
		get_viewport().set_input_as_handled()
		return
	if event.is_echo() or not event.is_pressed(): return
	if phase == "fight":
		var normal := ""
		if event is InputEventKey:
			normal = {KEY_J:"punch", KEY_K:"kick", KEY_L:"Slash", KEY_I:"Heavy"}.get(event.keycode, "")
		elif event is InputEventJoypadButton:
			normal = {JOY_BUTTON_A:"kick",JOY_BUTTON_B:"punch"}.get(event.button_index,"")
		if not normal.is_empty():
			request_normal(normal)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_accept"):
		if phase == "arrival":
			start_fighting()
		elif phase == "result":
			close_scrum()
		get_viewport().set_input_as_handled()
		return
	if phase != "fight" or hearth_stun > 0: return
	var index := weapon_button(event)
	if index >= 0:
		if ground.can_call():
			if stop_ticks > 0:
				buffered = WEAPONS[index]
			else:
				call_weapon(WEAPONS[index])
		get_viewport().set_input_as_handled()

func weapon_button(event: InputEvent) -> int:
	if event is InputEventKey and event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
		return event.keycode-KEY_1
	if event is InputEventJoypadButton:
		return [JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER].find(event.button_index)
	return -1

func reset_flash() -> void:
	flash_left = 0
	programming = false
	flash_assist = null
	flash_view = {}
	program_pressed.clear()
	strip.hide()
	flash.clear()

func enter_program(owner: int, kind: String, pressed: bool, echo: bool, gamepad: bool) -> void:
	if not programming or owner != flash_owner or echo: return
	if not pressed:
		program_pressed.erase(kind)
		return
	if program_pressed.has(kind): return
	program_pressed[kind] = true
	program_pad = gamepad
	if flash_assist.instruction.enter(kind):
		play_foley(preload("res://assets/audio/victories/tap.wav"),-16)
		strip.present(flash_assist.instruction.program,owner,program_pad,float(flash_left)/Study.Instruction.FREEZE)

func request_normal(id: String) -> void:
	if hearth_stun > 0 or sequence.owner >= 0 or flash_left > 0 or defense.locked(0): return
	id = ground.resolve_button(id,crouching(),absf(calls.foe_x-calls.hearth_x))
	if stop_ticks == 0 or id == "follow.S":
		begin_move(ground,calls,sample,id,0)
	elif ground.move.is_empty() or ground.recovery_complete() or ground.can_chain(id):
		buffered = id

func begin_move(moves: Ground, assist: Study, view: Dictionary, id: String, player: int) -> bool:
	if flash_left > 0 or defense.locked(player): return false
	if id == Ground.INSTRUCTION and not assist.instruction.can_start(assist.phase): return false
	if not moves.start(id): return false
	if id == Ground.INSTRUCTION:
		assist.instruction.begin(assist,view)
		flash_owner = player
		flash_assist = assist
		flash_view = view
		programming = true
		program_pad = Input.get_connected_joypads().size() > player
		program_pressed.clear()
		flash_left = Study.Instruction.FREEZE
		play_foley(preload("res://assets/audio/combat-v2/armor.wav"),-4)
	elif id == Ground.SUPER:
		assist.recall_for_super(view)
		moves.personal_pose("checks","rise_load")
		flash_owner = player
		flash_left = SuperFreeze.DEFAULT_TICKS
		play_foley(preload("res://assets/audio/combat-v2/armor.wav"),-4)
	return true

func advance_flash(direction: int) -> void:
	var alternate := flash_owner == 1
	flash.reduced_motion = reduced_motion
	var total := Study.Instruction.FREEZE if programming else SuperFreeze.DEFAULT_TICKS
	var portrait: Texture2D
	if programming:
		portrait = preload("res://assets/fighters/hearth/instruction-alt.webp") if alternate else preload("res://assets/fighters/hearth/instruction.webp")
		flash_view.instruction_throw = 0 if total-flash_left < 46 else 1
		strip.present(flash_assist.instruction.program,flash_owner,program_pad,float(flash_left)/total)
	else:
		portrait = preload("res://assets/fighters/hearth/skyhook-alt.webp") if alternate else preload("res://assets/fighters/hearth/skyhook.webp")
	flash.present_art(portrait, Color("408f99") if alternate else Color("dd732e"),
		direction, total - flash_left, "Instruction" if programming else "Skewered!", total,
		INSTRUCTION_FACES if programming else SKEWERED_FACES)
	flash_left -= 1
	if flash_left == 0:
		if programming:
			flash_assist.instruction.launch(flash_assist,flash_view)
			play_foley(preload("res://assets/audio/combat-v2/swing_staff.wav"),-7)
		reset_flash()

func meter_label(points: int) -> String:
	return "Momentum   %d%%" % roundi(points / 100.0) + ("    •    SUPER READY" if points >= Personal.SUPER_COST else "")

func call_weapon(id: String) -> void:
	if sequence.owner < 0 and flash_left == 0 and hearth_stun == 0 and not defense.locked(0) and ground.call_alloy(calls,id):
		play_foley(preload("res://assets/entrances/pitch/smoke-in.wav"), -10)

func start_fighting() -> void:
	phase = "fight"
	age = 0
	update_hud()
	queue_redraw()

func defense_button(event: InputEvent) -> String:
	if event is InputEventKey:
		return {KEY_J:"punch",KEY_K:"kick",KEY_L:"Slash",KEY_I:"Heavy",KEY_O:"drive",KEY_N:"burst"}.get(event.keycode,"")
	if event is InputEventJoypadButton:
		return {JOY_BUTTON_A:"kick",JOY_BUTTON_B:"punch",JOY_BUTTON_RIGHT_STICK:"burst"}.get(event.button_index,"")
	return ""

func def_moves(i: int) -> Ground: return ground if i == 0 else null
func def_assist(i: int) -> Study: return calls if i == 0 else null
func def_body(i: int) -> Personal: return ground.body if i == 0 else rival_body
func def_x(i: int) -> float: return calls.hearth_x if i == 0 else calls.foe_x
func def_hp(i: int) -> int: return hp if i == 0 else rival_hp
func def_stun(i: int) -> int: return hearth_stun if i == 0 else normal_stun

func def_super_lock() -> bool:
	return sequence.owner >= 0 or flash_left > 0 or ground.move == Ground.SUPER or not calls.instruction.state.is_empty()

func def_neutral(i: int) -> bool:
	if i == 0: return (ground.guard_ready() or ground.air_throw_tick == Study.THROW_RELEASE) and ground.body.down_left == 0
	return rival_body.down_left == 0 and (attack_age < 0 or attack_age >= 60)

func def_guard(i: int) -> bool:
	if defense.locked(i): return false
	if i == 0: return def_neutral(i) and (hearth_stun == 0 or hearth_guarded) and (walking()*calls.hearth_face < 0 or crouching() or hearth_guarded and hearth_stun > 0)
	return (normal_stun == 0 or blocked) and rival_stance()[0] in ["block","crouch_idle"]

func def_react(i: int, duration: int, guarding: bool) -> void:
	if i == 0:
		hearth_stun = duration
		hearth_guarded = guarding
		if not guarding and duration>0: ground.start_reaction(duration,crouching())
	else:
		normal_stun = duration
		stun_duration = duration
		blocked = guarding
		low_block = false
		recoil = "chest"

func def_interrupt(i: int) -> void:
	if i == 0:
		buffered = ""
		ground.interrupt()
		ground.body.interrupt_dash()
	else:
		attack_age = -1
		counter = Counter.NONE
		pending_counter = Counter.NONE

func def_place(i: int, home: float, target: float, face: int) -> void:
	calls.hearth_x = home if i == 0 else target
	calls.foe_x = target if i == 0 else home
	calls.hearth_face = face if i == 0 else -face

func def_separate(i: int, direction: int, gap: float) -> void:
	var distance := minf(gap,880)
	var near := clampf(def_x(i) if direction > 0 else def_x(i)-distance,60,940-distance)
	def_place(i,near if direction > 0 else near+distance,near+distance if direction > 0 else near,direction)

func wall_margin(player: int) -> float:
	return 60.0 if player == 0 else 25.0

# Local combat uses pitch units (the roster core uses hundredths). Direct
# contacts spend any travel lost at the wall on recoil for the attacker.
func guard_push(owner: int, direction: int, distance: float, detached := false) -> void:
	var home := def_x(owner)
	var before := def_x(1-owner)
	var side := 1 if before >= home else -1
	var margin := wall_margin(1-owner)
	var target := clampf(before+direction*distance,margin,1000-margin)
	if (target-home)*side < 80:
		target = home+80*side
	if not detached:
		var unused := maxf(0.0,distance-(target-before)*direction)
		margin = wall_margin(owner)
		home = clampf(home-direction*unused,margin,1000-margin)
	def_place(owner,home,target,side)

func def_pair_assists() -> void:
	update_rack(calls,ground)
	sample = calls.next_frame()
	partner_foley(calls,sample)

func def_throw_damage(i: int, damage: int) -> void:
	def_body(i).earn(damage,true,false)
	def_body(1-i).earn(damage,false,false)
	if i == 0: rival_hp = maxi(0,rival_hp-damage*HP_PER_POINT)
	else: hp = maxi(0,hp-damage*HP_PER_POINT)
	if rival_hp == 0 or hp == 0:
		thrown_loser = 1-i
		end_round(rival_hp == 0)

func def_cpu_decision() -> void:
	# Anvil saves his defensive Burst for sustained pressure late in a scrum.
	if rival_hp <= 30*HP_PER_POINT and normal_stun >= 20 and not blocked and attack_age < 0 and age % 19 == 0:
		defense.request(1,"burst",self)

func fight_frame() -> void:
	var health_before := [def_hp(0),def_hp(1)]
	var was_air := [def_body(0).air_tick >= 0,def_body(1).air_tick >= 0]
	def_cpu_decision()
	defense.begin_tick(self)
	if defense.owner >= 0:
		defense.advance_pair(self)
	else:
		fight_tick()
		if phase == "fight" and sequence.owner < 0 and flash_left == 0:
			defense.finish_tick(self,was_air)
	for i in 2:
		var moves := def_moves(i)
		if moves and phase == "fight": defense.pose(moves,i)
		var f := defense.fighters[i]
		f.charge = mini(CombatModel.BURST_MAX,f.charge + 2 * maxi(0,int(health_before[i])-def_hp(i)))

func update_lamps() -> void:
	lamps.visible = phase == "fight"
	if lamps.visible:
		lamps.present({"players":[{"burstCharge":defense.fighters[0].charge},{"burstCharge":defense.fighters[1].charge}],
			"burstLocked":def_super_lock() or defense.grab_lock()})

func pressure_ring(canvas: Control, i: int, at: Vector2, units: float, face: int, front: bool) -> void:
	var f := defense.fighters[i]
	if f.burst_left <= 0: return
	var center := Vector2(0,-81)
	var g := def_moves(i)
	if g and g.clip == "burst": center = Study.xy(g.frame().chest)
	var cue := {"character":0,"kind":2 if f.gold else 1,"tick":f.burst_age,"facing":face,
		"center":at+Study.signed_vector(center,face)*units}
	CombatBurst.draw_rings(canvas,[cue],units,front,reduced_motion)

func close_scrum() -> void:
	if round_fade.phase != "clear": return
	round_fade.close(false)
	round_fade.set_process(false)

func change_scrum() -> void:
	var rematch := score.finished()
	if rematch: score.reset_match()
	reset_round(rematch, calls.hearth_face)
	round_fade.reveal(false)
	round_fade.set_process(false)

func _physics_process(_delta: float) -> void:
	if controls.visible: return
	if round_fade.phase != "clear":
		round_fade._process(1.0/60.0)
		return
	if not impact.is_empty():
		impact.screen_age += 1
		if impact.screen_age >= 19: impact.clear()
	if phase == "fight":
		ground.body.sample_direction(walking(),crouching(),calls.hearth_face,true)
	if flash_left > 0:
		advance_flash(calls.hearth_face)
		update_hud()
		queue_redraw()
		return
	if phase == "fight" and stop_ticks > 0:
		stop_ticks -= 1
		queue_redraw()
		return
	age += 1
	match phase:
		"arrival":
			if age == ANVIL_ENTRY: play_foley(preload("res://assets/entrances/pitch/anvil-in.wav"),-7)
			if age == SHARED_FINISH: play_foley(preload("res://assets/entrances/pitch/anvil-out.wav"),-7)
			if age == POMMEL_KNOCK: play_foley(preload("res://assets/audio/victories/tap.wav"))
			if age >= ENTRANCE_END: start_fighting()
		"fight":
			fight_frame()
		"takeout":
			settle_final_drop(calls)
			# Let the finishing swing clear impact on the roster’s one-in-three
			# clock. The locked result cannot take damage or spend more stock.
			if age % 3 == 0:
				advance_result_bodies()
				sample = calls.next_frame()
			if age == TAKEOUT_TICKS:
				phase = "fall"
				age = 0
				fall_start = calls.foe_x
		"fall":
			advance_result_bodies()
			advance_after_hit()
			if result_take != "loss" and not slam_takeout and thrown_loser < 0 and age <= FALL_TICKS:
				calls.foe_x = clampf(fall_start + 38.0 * calls.hearth_face * ease(float(age)/FALL_TICKS,0.55),25,975)
			if age == FALL_TICKS and not slam_takeout and thrown_loser < 0: play_foley(preload("res://assets/audio/combat-v2/land.wav"), -5)
			if age == FALL_TICKS + DOWN_HOLD:
				phase = result_take
				age = 0
		"loss", "catch", "turn":
			if age == acting_departure():
				calls.release_load(sample)
				joined_acting = true
				play_foley(preload("res://assets/entrances/pitch/smoke-in.wav"), -6)
			advance_after_hit()
			if age == VICTORY_TICKS:
				phase = "result"
				age = 0
		"result":
			if age >= WINNER_HOLD and not score.finished(): close_scrum()
	update_hud()
	queue_redraw()

func acting_departure() -> int:
	return {"catch":23, "turn":52, "loss":12}[result_take]

func advance_result_bodies() -> void:
	var travel := ground.advance_round_end(calls.hearth_face)
	if not is_zero_approx(travel): step_hearth(travel)
	update_rack(calls, ground)
	if rival_body.air_tick >= 0 or rival_body.down_left > 0:
		calls.foe_x = clampf(calls.foe_x + rival_body.advance(), 25, 975)

func advance_after_hit() -> void:
	if joined_acting:
		calls.rack.step()
		sample.props = calls.loose(calls.rack)
	else:
		var target := calls.foe_x
		sample = calls.next_frame()
		calls.foe_x = target

func play_foley(sound: AudioStream, gain_db := -3.0) -> void:
	if effects_gain <= 0: return
	var voice := voices[next_voice]
	next_voice = (next_voice+1) % voices.size()
	voice.stream = sound
	voice.volume_db = linear_to_db(effects_gain) + gain_db
	voice.play()

func partner_foley(assist: Study, view: Dictionary) -> void:
	var tick := assist.clock-1
	if view.attack != "" and tick-assist.strike_start==assist.beat(view.attack,"turn"):
		play_foley(preload("res://assets/audio/combat-v2/swing_cut_2.wav"),-10)
	if tick-assist.instruction.launch_clock==Study.Instruction.SPLIT and assist.instruction.has_packed_weapon():
		play_foley(preload("res://assets/audio/combat-v2/armor_2.wav"),-7)
	if not view.get("vault",{}).is_empty() and view.vault.age==21:
		play_foley(preload("res://assets/audio/combat-v2/swing_spear.wav"),-5)

func contact_feedback(point: Vector2, surface: String, guarded: bool, face: int, strength: int, arc := "") -> void:
	impact = {"kind":2 if guarded else 1, "age":0, "screen_age":0, "surface":"blunt" if surface in ["body","shield"] else surface, "arc":arc,
		"character":-1,"move":0,"actor":0,"strength":strength,"facing":face,"point":point}
	play_foley(CONTACT_SOUNDS["block" if guarded else surface])

func step_hearth(distance: float) -> void:
	var side := calls.hearth_face
	var x := calls.hearth_x if side > 0 else 1000.0 - calls.hearth_x
	var foe := calls.foe_x if side > 0 else 1000.0 - calls.foe_x
	x = clampf(x + distance * side, 60, minf(850, foe - 80))
	calls.hearth_x = x if side > 0 else 1000.0 - x

func start_block_counter(side: int) -> void:
	var target := pending_counter
	pending_counter = Counter.NONE
	if target == Counter.STEP_TO_HEARTH:
		if absf(calls.foe_x-calls.hearth_x) > ANVIL_REACH + SHIELD_STEP*SHIELD_STEP_TICKS: return
		check_face = -side
	else:
		if not sample.vulnerable or absf(float(sample.x)-calls.foe_x) > ANVIL_REACH: return
		check_face = 1 if sample.x >= calls.foe_x else -1
	counter = target
	attack_age = 0

func fight_tick() -> void:
	if sequence.owner >= 0:
		advance_capture()
		return
	var side := 1 if calls.foe_x >= calls.hearth_x else -1
	calls.hearth_face = side
	if hearth_stun > 0: hearth_stun -= 1
	if ground.recovery_complete(): ground.interrupt()
	if not buffered.is_empty():
		if buffered == "jump":
			if hearth_stun == 0 and ground.move.is_empty(): ground.body.jump(walking())
		elif buffered in ["dash_left", "dash_right"]:
			if hearth_stun == 0: ground.air_dash(-1 if buffered == "dash_left" else 1, side, calls.hearth_x)
		elif Ground.MOVES.has(buffered) or buffered == Ground.INSTRUCTION:
			begin_move(ground,calls,sample,buffered,0)
		else:
			call_weapon(buffered)
		buffered = ""
	if flash_left > 0: return
	var before := calls.hearth_x
	var distance := ground.advance_fighter(0 if defense.locked(0) else walking(), crouching(), hearth_stun, side)
	air_foley(ground)
	step_hearth(distance)
	var step := (calls.hearth_x - before) * side
	if ground.move.is_empty(): ground.step_motion(step, crouching())
	else:
		ground.trace_step = step
		swing_foley(ground)
		if distance * side < 0 and ground.confirmed and ground.body.air_tick < 0:
			# At Hearth's wall the catching opponent absorbs unused recoil.
			calls.foe_x = clampf(calls.foe_x + (step - distance * side) * side,25,975)
	update_rack(calls, ground)
	if calls.phase == "super" and ground.move != Ground.SUPER: calls.finish_super(calls.hearth_x)
	if normal_stun > 0: normal_stun -= 1
	advance_rival(side)
	var stance := rival_stance()
	var enemy_face := check_face if counter != Counter.NONE else -side
	var boxes: Array[Rect2] = []
	if rival_body.down_left == 0 and not defense.fighters[1].invulnerable():
		boxes = rival_boxes(stance,enemy_face)
		for i in boxes.size(): boxes[i].position.y += rival_body.y
	sample = calls.next_frame(boxes, stance[0] == "block", stance[0] == "crouch_idle")
	partner_foley(calls,sample)
	var limit := calls.hearth_x + 80 * side
	calls.foe_x = clampf(calls.foe_x, limit,975) if side > 0 else clampf(calls.foe_x,25,limit)
	if not sample.strike.is_empty():
		var event: Dictionary = sample.strike
		var move_data := Study.Instruction.strike_data(event,Study.STRIKES[event.weapon])
		blocked = event.result == "block"
		if blocked: guard_push(0,sample.face,move_data.block_push,true)
		defense.cancel(1)
		low_block = blocked and stance[0] == "crouch_idle"
		normal_stun = int(move_data.guard if blocked else move_data.stun)
		stun_duration = normal_stun
		recoil = "chest"
		pending_counter = Counter.CHECK_ALLOY if blocked else Counter.NONE
		counter = Counter.NONE
		attack_age = -1
		stop_ticks = 3 if event.weapon == "daggers" else 5
		contact_feedback(event.point, move_data.surface, blocked, sample.face, 1 if event.weapon == "daggers" else 3,
			"drop" if event.get("finisher",false) else {"scythe":"rise","hatchet":"drop"}.get(event.weapon, ""))
		if not event.get("instruction",false): ground.body.earn(move_data.damage,true,blocked)
		if not blocked:
			var reserve := 1 if event.get("last",false) else 0
			rival_hp = maxi(reserve,rival_hp - int(move_data.damage)*HP_PER_POINT)
			if move_data.has("down"):
				rival_body.knockdown(move_data.down,sample.face)
				calls.pushed = false
		if rival_hp == 0:
			end_round(true)
			return
	if not ground.move.is_empty() and ground.strike_number() > ground.last_hit and (ground.move != Ground.SUPER or rival_body.air_tick >= 0):
		var strike := ground.world_strike(calls.hearth_x, side)
		for body in boxes:
			var overlap := strike.intersection(body)
			if not overlap.has_area(): continue
			var attack: Dictionary = Ground.MOVES[ground.move]
			blocked = (stance[0] == "crouch_idle" and not attack.get("overhead", false)) or (stance[0] == "block" and not attack.get("low",false))
			defense.cancel(1)
			var move_data := ground.confirm_contact(blocked)
			if blocked: guard_push(0,side,move_data.block_push)
			low_block = blocked and stance[0] == "crouch_idle"
			stop_ticks = maxi(stop_ticks, move_data.stop)
			normal_stun = int(move_data.get("blockstun",7)) if blocked else int(move_data.stun)
			stun_duration = normal_stun
			recoil = "legs" if move_data.get("low",false) else "chest"
			var surface := ground.surface()
			contact_feedback(overlap.get_center(),surface,blocked,side,3 if surface == "cut" else 1)
			if ground.move != Ground.SUPER: ground.body.earn(move_data.damage,true,blocked)
			if not blocked and move_data.has("down"):
				rival_body.knockdown(move_data.down,side)
				calls.pushed = false
			if not blocked and ground.move == Ground.SUPER:
				sequence.start(0,side,overlap.get_center(),art.izuna.anvil.outline)
				rival_body.air_tick = -1
			if not blocked: rival_hp = maxi(1 if sequence.owner >= 0 else 0,rival_hp - int(move_data.damage)*HP_PER_POINT)
			attack_age = -1
			counter = Counter.NONE
			pending_counter = Counter.STEP_TO_HEARTH if blocked and ground.move in ["5Hs","2Hs",Ground.ENDER,Ground.SUPER] else Counter.NONE
			if rival_hp == 0 and sequence.owner < 0: end_round(true)
			break
	if phase != "fight": return
	resolve_rival_attack(side,enemy_face)

func advance_rival(side: int) -> void:
	if age % 240 == 150 and normal_stun == 0 and counter == Counter.NONE and attack_age not in range(24,46) and absf(calls.hearth_x-calls.foe_x) < 300:
		if rival_body.jump(-side): attack_age = -1
	calls.foe_x = clampf(calls.foe_x+rival_body.advance(),25,975)
	if normal_stun == 0 and rival_body.air_tick < 0 and rival_body.down_left == 0 and not defense.locked(1):
		if pending_counter != Counter.NONE: start_block_counter(side)
		if attack_age < 0:
			calls.foe_x = move_toward(calls.foe_x, calls.hearth_x + 94 * side, 1.35)
			if absf(calls.foe_x - calls.hearth_x) <= 95: attack_age = 0
		else:
			attack_age += 1
	if counter == Counter.STEP_TO_HEARTH and attack_age > 0 and attack_age <= SHIELD_STEP_TICKS:
		calls.foe_x = move_toward(calls.foe_x, calls.hearth_x + side*94.0, SHIELD_STEP)

func rival_boxes(stance: Array, facing: int) -> Array[Rect2]:
	return ground.rival_hurtboxes(calls.foe_x,stance[0],stance[1],facing)

func resolve_rival_attack(side: int,enemy_face: int) -> void:
	# Anvil can turn to check a blocked cross-up with his seven-frame jab.
	if attack_age == SHIELD_CONTACT[counter]:
		var reach := (float(sample.x) - calls.foe_x) * enemy_face
		var front := (calls.hearth_x - calls.foe_x) * enemy_face
		var shield := Ground.rect([0,-105,ANVIL_REACH,-21], calls.foe_x, enemy_face)
		if counter != Counter.STEP_TO_HEARTH and sample.vulnerable and reach >= 0 and reach <= ANVIL_REACH and (front < 0 or reach <= front):
			if calls.confirm_opponent_hit(sample):
				contact_feedback(Vector2(sample.x,-80), "shield",false,enemy_face,2)
		elif front >= 0 and front <= ANVIL_REACH and not defense.fighters[0].invulnerable() and ground.takes_hit(calls.hearth_x,shield,side):
			var guarding := not defense.locked(0) and (walking()*side < 0 or (ground.body.air_tick < 0 and crouching())) and ground.guard_ready()
			defense.cancel(0)
			ground.body.earn(10,false,guarding)
			hp = maxi(0, hp - (2 if guarding else 10)*HP_PER_POINT)
			def_react(0,9 if guarding else 16,guarding)
			if guarding: guard_push(1,enemy_face,9)
			buffered = ""
			ground.interrupt()
			ground.body.interrupt_dash()
			contact_feedback(Vector2(calls.hearth_x + side*18,-80),"shield",guarding,enemy_face,2)
		if hp == 0:
			end_round(false)
			return
	if attack_age >= SHIELD_END[counter]:
		counter = Counter.NONE
		attack_age = -1

func air_foley(moves: Ground) -> void:
	if moves.air_throw_tick >= 0: return
	if moves.body.dash_age == moves.body.dash_pause + 1:
		play_foley(preload("res://assets/audio/combat-v2/air_dash.wav"), -10)
	elif moves.body.air_tick < 0 and moves.body.landing_pose == 4:
		play_foley(preload("res://assets/audio/combat-v2/land.wav"), -12)

func swing_foley(moves: Ground) -> void:
	var m: Dictionary = Ground.MOVES[moves.move]
	if moves.tick != int(m.startup)-1 and (not m.has("second_hit") or moves.tick != int(m.second_hit.startup)-1): return
	var sound: AudioStream = preload("res://assets/audio/combat-v2/swing_cut.wav")
	if moves.move in ["j.P", "j.K", "5P", "2P"]: sound = preload("res://assets/audio/combat-v2/swing_body.wav")
	elif moves.move in ["5K", "2K"] or (moves.move == "c.S" and moves.tick < int(m.startup)):
		sound = preload("res://assets/audio/combat-v2/swing_staff.wav")
	play_foley(sound, -10)

func update_rack(assist: Study, moves: Ground) -> void:
	moves.update_throw_hand(assist)
	var frame := moves.frame()
	var pack := Study.PACK - Vector2(Study.HEARTH_X,0)
	var socket_from_eye := pack - Study.RACK_EYE
	assist.rack_offset = Study.xy(frame.rack) + Study.signed_vector(socket_from_eye,int(frame.get("rack_face",1))) - pack + Vector2.DOWN*moves.body.y
	if assist.clock - assist.last_throw in range(8) and moves.move.is_empty() and moves.body.air_tick < 0:
		assist.rack_offset = Vector2.ZERO

func advance_capture() -> void:
	sequence.tick += 1
	calls.rack.step()
	sample.props = calls.loose(calls.rack)
	update_capture_pose(ground)
	var damage := int(Capture.STRIKES.get(sequence.tick,0))
	if damage:
		rival_hp = maxi(0 if sequence.tick == Capture.SLAM else 1,rival_hp-damage*HP_PER_POINT)
		capture_impact()
	if sequence.tick == Capture.SLAM:
		calls.foe_x = sequence.landing
		if rival_hp == 0:
			slam_takeout = true
			ground.interrupt()
			sequence.owner = -1
			rival_body.y = 0
			end_round(true)
			return
	if sequence.tick >= Capture.FINISH:
		calls.finish_super(sequence.landing)
		ground.interrupt()
		rival_body.y = 0
		rival_body.knockdown(Capture.DOWN-(Capture.FINISH-Capture.SLAM),sequence.side)
		rival_body.down_length = Capture.DOWN
		normal_stun = rival_body.down_left
		stun_duration = normal_stun
		blocked = false
		attack_age = -1
		counter = Counter.NONE
		sequence.owner = -1

func update_capture_pose(moves: Ground) -> void:
	moves.trace_from.clear()
	if sequence.tick < Capture.HANDOFF: moves.personal_pose("thorn","skewer")
	elif sequence.tick < 68: moves.personal_pose("thorn","lower")
	else: moves.replant((sequence.tick-68)/2)

func capture_impact() -> void:
	var slam := sequence.tick == Capture.SLAM
	contact_feedback(Vector2(sequence.landing,-5) if slam else sequence.victim_point(),"blunt" if slam else "body",false,sequence.side,4 if slam else 2)
	play_foley(preload("res://assets/audio/combat-v2/heavy.wav") if slam else preload("res://assets/audio/combat-v2/swing_body_2.wav"),-4 if slam else -12)
	stop_ticks = 7 if slam else 3

func settle_final_drop(assist: Study) -> void:
	if not slam_takeout or phase != "takeout": return
	sequence.tick = Capture.SLAM + mini(age/3,12)
	if age == 36: assist.finish_super(sequence.landing)

func show_final_drop() -> bool:
	return slam_takeout and phase == "takeout" and age < 36

func end_round(won: bool) -> void:
	calls.instruction.round_ended(calls,sample)
	score.record(0 if won else 1)
	result_take = ("catch" if hp * 2 <= MAX_HP else "turn") if won else "loss"
	phase = "takeout"
	stop_ticks = 0
	buffered = ""
	release_directions()
	age = 0
	update_hud()

func update_hud() -> void:
	update_lamps()
	momentum.visible = phase == "fight"
	momentum.text = meter_label(ground.body.meter)
	bars[0].value = hp
	bars[1].value = rival_hp
	inventory.visible = phase != "arrival"
	if inventory.visible:
		inventory.present(calls,sample,phase=="fight")
	if phase == "arrival":
		caption.text = ""
		if age >= FIRST_LINE and age < ANVIL_ENTRY: caption.text = "Hearth: Give me my pole, lad."
		if age >= ANVIL_LINE and age < LAST_LINE: caption.text = "Anvil: Take your time, Hearth."
		if age >= LAST_LINE and age < SHARED_FINISH: caption.text = "Hearth: There. Your turn."
		hint.text = "Enter / A   Skip entrance"
	elif phase == "fight":
		caption.text = MatchCeremony.round_call(score.next_number()) if age < 50 else ""
		hint.text = ""
		if flash_left > 0: caption.text = ""
	else:
		caption.text = ""
		hint.text = ""
		if phase == "result":
			hint.text = "Scrums  %d – %d" % [score.wins[0],score.wins[1]]
			if score.finished():
				hint.text += "       Match record  %d – %d       Enter / A  Rematch       Esc / B  Main menu" % [score.match_wins[0],score.match_wins[1]]

func key(starts: Array, t: int) -> int:
	return maxi(0, starts.bsearch(t, false) - 1)

func handoff_key(at: int) -> int:
	var pose := key(HANDOFF, at)
	if pose != 4: return pose
	var spans := FIRST_SYLLABLES if at < ANVIL_ENTRY else LAST_SYLLABLES
	var elapsed := at - (FIRST_LINE if at < ANVIL_ENTRY else LAST_LINE)
	for syllable: Array in spans:
		if elapsed >= syllable[0] and elapsed < syllable[1]: return 4
	return 6

func draw_anvil_entrance(at: Vector2, units: float, face: int) -> void:
	# Anvil's roster entrance starts with his boot and a planted shield. Let
	# him finish his own preparation and speak before the two fighters settle.
	var info: Dictionary = FighterEntrance.art.fighters.anvil
	var clip := "walk"
	var t := maxi(0, age - ANVIL_ENTRY)
	if age >= SHARED_FINISH:
		t = age - SHARED_FINISH
		if t >= int(info.blocking.guard_start):
			draw_rival(at,units)
			return
		clip = "finish"
	elif age >= LAST_LINE:
		clip = "idle"
		t = age - LAST_LINE
	elif age >= ANVIL_LINE:
		clip = "speak"
		t = floori((age-ANVIL_LINE)*float(info.clips.speak[1])/(LAST_LINE-ANVIL_LINE))
	elif t >= int(info.clips.walk[1]):
		t -= int(info.clips.walk[1])
		clip = "arrive"
	var sequence: Array = info.clips[clip]
	var cel: Array = info.frames[int(sequence[0]) + t % int(sequence[1])]
	var file := FighterEntrance.DIRECTORY + "pitch/anvil-%02d.webp" % int(cel[0])
	if not art.acting_sheets.has(file): art.acting_sheets[file] = load(file)
	var region := Rect2(cel[1],cel[2],cel[3],cel[4])
	draw_set_transform(at,0,Vector2(face,1)*units/float(FighterEntrance.art.unit))
	draw_texture_rect_region(art.acting_sheets[file],Rect2(-Vector2(cel[5],cel[6]),region.size),region)
	draw_set_transform(Vector2.ZERO)

# The prone Anvil has two visible wrists. Use the hand on his shield at wide
# spacing. At close range Alloy can kneel on the other side of the near wrist
# without standing over Hearth. Both marks come from Anvil’s first prone cel.
func wrist_check() -> Dictionary:
	var side := calls.hearth_face
	var gap := absf(calls.foe_x - calls.hearth_x)
	var face := side if gap >= 236.0 else -side
	var wrist := 92.0 if face == side else 12.0
	var knee := calls.foe_x - side*wrist - face*68.0
	if knee < 30.0 or knee > 970.0:
		knee = calls.foe_x - side*92.0 - face*68.0
	return {"x":knee, "face":face}

func camera_actor(x: float, moves: Ground) -> Dictionary:
	# Use the room already above the grounded rack before widening for a hop.
	# All drawings at the same height share one scale.
	var rise := maxf(0, AIR_HEADROOM - FRAME_HEIGHT - moves.body.y) if moves.body.air_tick >= 0 else 0.0
	return {"x":x*100, "y":rise*100}

func _draw() -> void:
	if sample.is_empty() or size.x <= 0 or size.y <= 0: return
	var side := calls.hearth_face
	var camera := ArenaStage.camera({"players":[camera_actor(calls.hearth_x, ground),{"x":calls.foe_x * 100}]}, size, reduced_motion, FRAME_HEIGHT)
	var units := size.x * float(camera.zoom) / 1000.0
	var zero := Vector2(size.x * (0.5 - camera.center * camera.zoom), ArenaStage.floor_line(size))
	var hearth := zero + Vector2.RIGHT * calls.hearth_x * units
	var rival := zero + Vector2.RIGHT * calls.foe_x * units
	var seat := Study.perch_projection(art.standby, area, size, camera, sample.seat)
	var lane := Study.rear_offset(size, camera)
	ArenaStage.draw(self, false, area, camera.center, camera.zoom)
	art.shadow(hearth,units)
	art.shadow(rival,units*1.12)
	match phase:
		"fight","takeout":
			draw_play(hearth,rival,zero,units,seat,lane)
		"arrival":
			draw_anvil_entrance(rival, units, -side)
			if age < HANDOFF[0]:
				var walk_x := lerpf(-100, 0, float(age) / HANDOFF[0]) * side
				art.acting_cel("stride", key(STRIDE, age), hearth + Vector2.RIGHT * walk_x*units, units, side)
			elif age < POMMEL_KNOCK:
				art.acting_cel("handoff", handoff_key(age), hearth, units, side)
			else:
				art.hearth_actor(sample,hearth,units,side)
				if age < POMMEL_KNOCK + 16:
					art.smoke_cel({"age":age-POMMEL_KNOCK, "x":calls.hearth_x-55*side, "kind":"out", "direction":side, "plane":"pitch"}, seat, zero, units)
				if age >= POMMEL_KNOCK + 12: art.show_perch(sample, seat)
		_:
			# Keep discarded weapons at their actual landing marks throughout the result.
			for prop: Dictionary in sample.props:
				art.weapon(prop, zero + Vector2(lane.x * float(prop.rear_parallax), 0), units, zero.y)
			var acting_age := VICTORY_TICKS if phase == "result" else age
			var departure := acting_departure()
			if phase == "fall" or acting_age < departure:
				art.show_perch(sample,seat)
				if sample.plane == "rear": art.draw_retriever(sample,zero,units,lane)
				art.show_alloy(sample,zero + Vector2.RIGHT*calls.ax*units,units)
			elif acting_age < departure + 12 and sample.plane != "hidden":
				art.smoke_cel({"age":acting_age-departure, "x":sample.x, "kind":"out", "direction":sample.face, "plane":sample.plane}, seat, zero, units, lane)
			draw_rival(rival + Vector2.DOWN * rival_body.y * units, units)
			if phase == "fall":
				hearth.y += ground.body.y * units
				if result_take == "loss":
					art.result_actor("loss", mini(3,key(LOSS,age*2)), hearth, units, side, sample.stock)
				else:
					art.ground_actor(ground,sample.stock,hearth,units,side)
			elif result_take == "loss":
				art.result_actor("loss",key(LOSS,acting_age+19),hearth,units,side,sample.stock)
			elif result_take == "catch":
				art.result_actor("catch",key(CATCH,acting_age),hearth,units,side,sample.stock)
			else:
				art.result_actor("turn",key(TURN,acting_age),hearth,units,side,sample.stock)
				if acting_age >= CHECK[0]:
					var check := wrist_check()
					var knee := zero + Vector2.RIGHT*float(check.x)*units
					art.acting_cel("turn",4 + key(CHECK,acting_age),knee,units,check.face)
	if not impact.is_empty():
		var spec := CombatImpacts.drawing(impact)
		if not spec.is_empty():
			CombatImpacts.draw_sprite(self,spec,zero + Vector2(impact.point)*units,units,spec.facing)
	if phase in ["takeout","result"]:
		var scale_factor := minf(size.x/1280.0,size.y/720.0)
		var center := size * Vector2(.5,.30)
		var alpha := 1.0-smoothstep(TAKEOUT_TICKS-9,TAKEOUT_TICKS,age) if phase == "takeout" else 1.0
		var word: String = "Takeout!" if phase == "takeout" else (CombatModel.CHARACTERS[rival_character] + " wins!" if result_take == "loss" else "Hearth wins!")
		CombatTypography.rule(self,center+Vector2.DOWN*52*scale_factor,320*scale_factor,CombatTypography.COUNTER,alpha)
		CombatTypography.word(self,word,center,roundi(84*scale_factor),size.x*.8,CombatTypography.PAPER,alpha,-.055,5*scale_factor)

func rival_stance() -> Array:
	if defense.locked(1): return ["ready",0]
	if rival_body.air_tick >= 0:
		var jump: Dictionary = FighterArt.catalog().fighters[0].attack_animations["17"]
		var pose: Dictionary = jump.windup[1] if rival_body.air_tick < 25 else jump.recovery.back()
		return [pose.phase,pose.pose]
	if normal_stun > 0:
		if blocked: return ["crouch_idle" if low_block else "block", 0]
		return ["ready", 0]
	if counter == Counter.STEP_TO_HEARTH:
		if attack_age <= 10: return ["walk", mini(attack_age/2,FighterArt.sheet(0,"walk").frames.size()-1)]
	if counter != Counter.NONE: return ["windup" if attack_age < SHIELD_CONTACT[counter] else "active", 0]
	if attack_age >= 60: return ["crouch_idle" if attack_age >= 80 else "block", 0]
	if attack_age >= 0 and attack_age < 48: return ["windup" if attack_age < 32 else "active", 0]
	if attack_age < 0: return ["walk", (age / 9) % FighterArt.sheet(0,"walk").frames.size()]
	return ["idle", 0]

func rival_facing() -> int:
	return check_face if counter != Counter.NONE else -calls.hearth_face

func draw_rival(at: Vector2, units: float) -> void:
	var facing := rival_facing()
	anvil.position = Vector2.ZERO
	if defense.owner == 0:
		var t := defense.tick
		var motion := defense.motion
		var rotation := 0.0
		if motion.at_grip(t):
			CombatGrabs.apply_frame(anvil,CombatGrabs.frame_for(rival_character,3 if t < 22 else 4),units,facing)
			at.y += defense.height*units
		elif t < Defense.Throw.FLOOR_TICK-3:
			var cel := 0
			if t >= Defense.Throw.LIFT+12: cel = 1
			if t >= Defense.Throw.FIRST: cel = 2
			if t >= Defense.Throw.LAST: cel = 3
			if t >= Defense.Throw.LAST+9: cel = 4
			if t >= Defense.Throw.FLOOR_TICK-11: cel = 5
			# The native reel is drawn head-first on its left; the grounded
			# sheet is head-first on its right. Carry that side through contact.
			facing = motion.direction
			FighterArt.apply(anvil,rival_character,"wall_reel",cel,units,facing)
			rotation = motion.receiver_turn(t)*.32
			var chest := Study.signed_vector(Study.xy(Defense.Throw.sheets.anvil_chests[str(cel)]),facing)
			at += (motion.chest(t)-Vector2(def_x(1),0)-chest.rotated(rotation))*units
		else:
			FighterArt.apply(anvil,rival_character,"knockdown",0,units,-motion.direction)
			at.y += defense.height*units
		draw_set_transform(at,rotation,anvil.scale)
		draw_texture_rect(anvil.texture,Rect2(anvil.offset,anvil.texture.get_size()),false)
		draw_set_transform(Vector2.ZERO)
		return
	var b := defense.fighters[1]
	if b.burst_left > 0 and phase == "fight":
		CombatBurst.warm(rival_character)
		anvil.position = at
		var cue := CombatBurst.present(anvil,{"character":rival_character,"age":b.burst_age,"burstTime":b.burst_left,"burstAirBlocked":b.air_blocked,"burstKind":2 if b.gold else 1,"facing":facing},units)
		CombatBurst.draw_rings(self,[cue],units,false,reduced_motion)
		draw_set_transform(at,0,anvil.scale)
		draw_texture_rect(anvil.texture,Rect2(anvil.offset,anvil.texture.get_size()),false)
		draw_set_transform(Vector2.ZERO)
		CombatBurst.draw_rings(self,[cue],units,true,reduced_motion)
		anvil.position = Vector2.ZERO
		return
	if (slam_takeout or thrown_loser == 1) and phase in ["takeout","fall"]:
		FighterArt.apply(anvil,rival_character,"knockdown",0,units,facing)
	elif phase == "fall" and result_take != "loss" and age < FALL_TICKS:
		var t := float(age) / FALL_TICKS
		at.y -= 4.0 * t * (1.0-t) * 22 * units
		FighterArt.apply(anvil,rival_character,"wall_reel",mini(4,1+age/6),units,facing)
	elif phase in ["fall","turn","catch","loss","result"] and result_take != "loss":
		FighterArt.apply(anvil, rival_character, "knockdown", 0, units, facing)
	elif phase in ["loss","result"] and result_take == "loss":
		RoundVictory.apply(anvil,{"character":rival_character,"facing":facing},0 if rival_hp * 2 > MAX_HP else 1,
			VICTORY_TICKS if phase == "result" else age,units)
	elif phase == "fight" and rival_body.down_left > 0:
		var k := rival_body.fall_pose()
		if k == 3: FighterArt.apply(anvil,rival_character,"knockdown",0,units,facing)
		else: FighterArt.apply(anvil,rival_character,"wall_reel",k+1,units,facing)
	elif phase in ["fight","takeout"] and normal_stun > 0 and not blocked:
		var recoil_age := age / 3 if phase == "takeout" else stun_duration-normal_stun
		CombatReactions.apply_frame(anvil, rival_character, recoil, recoil_age, units, facing)
	elif phase in ["fight","takeout"]:
		var stance := rival_stance()
		if stance[0] == "idle":
			anvil.centered = false
			PoseTransitions.idle(anvil,rival_character,"stand",age,units,facing)
		else:
			FighterArt.apply(anvil, rival_character, stance[0], stance[1], units, facing)
	else:
		PoseTransitions.idle(anvil, rival_character, "stand", age, units, facing)
	draw_set_transform(at + anvil.position, 0, anvil.scale)
	draw_texture_rect(anvil.texture, Rect2(anvil.offset, anvil.texture.get_size()), false)
	draw_set_transform(Vector2.ZERO)

func draw_play(hearth: Vector2, rival: Vector2, zero: Vector2, units: float, seat: Dictionary, lane: Vector2) -> void:
	art.show_perch(sample, seat)
	art.instruction_bag(sample,zero,units,true)
	if sample.plane == "rear": art.draw_retriever(sample, zero, units, lane)
	for fx: Dictionary in sample.smoke:
		if fx.plane != "seat": art.smoke_cel(fx, seat, zero, units, lane)
	if sequence.owner >= 0:
		var focus := zero+sequence.victim_point()*units
		if sequence.tick >= Capture.SLAM:
			FighterArt.apply(anvil,rival_character,"knockdown",0,units,-sequence.side)
			draw_set_transform(zero+Vector2.RIGHT*sequence.landing*units,0,anvil.scale)
		else:
			FighterArt.apply(anvil,rival_character,"wall_reel",2,units,-sequence.side)
			var offset := -Study.xy(art.izuna.anvil.anchor)*Vector2(-sequence.side,1)*units
			draw_set_transform(focus+offset.rotated(sequence.rotation()),sequence.rotation(),anvil.scale)
		draw_texture_rect(anvil.texture,Rect2(anvil.offset,anvil.texture.get_size()),false)
		draw_set_transform(Vector2.ZERO)
	else: draw_rival(rival+Vector2.DOWN*rival_body.y*units,units)
	hearth.y += ground.body.y*units
	art.air_wake(ground, zero, units)
	pressure_ring(self,0,hearth,units,calls.hearth_face,false)
	if ground.clip in ["burst","throw-forward","throw-back"]:
		art.ground_actor(ground,sample.stock,hearth,units,calls.hearth_face)
	elif hearth_stun > 0 and not hearth_guarded:
		art.hit_reaction(ground,hearth_stun,sample.stock,hearth,units,calls.hearth_face)
	elif sample.get("instruction_throw",-1) >= 0 and ground.move.is_empty() and (programming or (ground.direction == 0 and ground.body.air_tick < 0 and not crouching())):
		art.instruction_throw(sample.instruction_throw,sample.stock,hearth,units,calls.hearth_face)
	elif sample.cast and ground.move.is_empty() and ground.direction == 0 and ground.body.air_tick < 0 and not guard:
		art.hearth_actor(sample, hearth, units,calls.hearth_face)
	else:
		art.ground_actor(ground, sample.stock, hearth, units,calls.hearth_face)
	pressure_ring(self,0,hearth,units,calls.hearth_face,true)
	for prop: Dictionary in sample.props:
		art.weapon(prop, zero + Vector2(lane.x * float(prop.rear_parallax), 0), units, zero.y)
	var tell := hatchet_tell(sample,calls,zero,units)
	CombatOverhead.draw_behind(self,tell,units)
	art.show_alloy(sample, zero + Vector2.RIGHT * calls.ax * units, units)
	if defense.owner == 0: art.throw_partner(defense.motion,defense.tick,zero,units)
	if sequence.owner >= 0 or show_final_drop():
		art.super_partner(sequence,zero,units)
	CombatOverhead.draw_front(self,tell,units)
	art.instruction_bag(sample,zero,units)
	art.landing_dust(sample,zero,units,lane)
	if not sample.throw.is_empty(): art.airborne_weapon(sample.throw,zero,units)

func hatchet_tell(s: Dictionary,owner: Study,zero: Vector2,units: float) -> Array:
	var tell: Array = []
	if s.attack == "hatchet" and not s.frame.is_empty():
		var t := owner.clock - 1 - owner.strike_start
		var contact := owner.beat("hatchet","contact")
		if t < contact + 2:
			var foot := zero + Vector2.RIGHT * owner.ax * units
			tell.append({"age":t, "key":2 if t >= contact else (1 if t >= 4 or reduced_motion else 0),
				"alpha":0.5 if reduced_motion else 0.75, "flash":0.0 if reduced_motion else maxf(0,1.0-t/8.0),
				"reduced":reduced_motion,"facing":s.face,"root":foot+Vector2.UP*20*units,"chest":foot+Vector2.UP*98*units})
	return tell
