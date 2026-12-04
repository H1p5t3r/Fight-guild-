extends Control
## Local DLC bout on Tideforge. Acting and weapon calls share the pitch and clock.

signal finished
signal main_menu_requested
const Study := preload("res://scripts/alloy_controller.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const FieldArt := preload("res://scripts/hearth_field_art.gd")
const WEAPONS := ["daggers", "scythe", "hatchet", "broadsword"]
const TAKEOUT_TICKS := 48
const FALL_TICKS := 22
const DOWN_HOLD := 12
const VICTORY_TICKS := 150
const WINNER_HOLD := 72
const CONTACT_SOUNDS := {
	"blunt":preload("res://assets/audio/combat-v2/hit_staff.wav"),
	"cut":preload("res://assets/audio/combat-v2/hit_cut.wav"),
	"pierce":preload("res://assets/audio/combat-v2/hit_spear.wav"),
	"shield":preload("res://assets/audio/combat-v2/hit_shield.wav"),
	"block":preload("res://assets/audio/combat-v2/block.wav"),
}
const MAX_HP := 100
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

var area := AREA
var ground := Ground.new()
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
var inventory := Label.new()
var bars: Array[ProgressBar] = []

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
		nameplate.text = "Hearth" if side == 0 else "Anvil"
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
	inventory.add_theme_font_override("font", GuildTheme.SEMIBOLD)
	inventory.add_theme_font_size_override("font_size", 17)
	inventory.add_theme_constant_override("outline_size", 4)
	inventory.position = Vector2(52,69)
	add_child(inventory)
	add_child(round_fade)
	round_fade.covered.connect(change_scrum)
	get_window().focus_exited.connect(release_directions)
	reset_round(true)

func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null

func release_directions() -> void:
	left = false
	right = false
	guard = false
	triggers.clear()

func reset_round(entrance: bool, facing := 1) -> void:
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
	attack_age = -1
	age = 0
	phase = "arrival" if entrance else "fight"
	update_hud()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if phase == "result" and score.finished():
			main_menu_requested.emit()
		get_viewport().set_input_as_handled()
		finished.emit()
		return
	if phase == "fight" and event.is_action("ui_left"):
		left = event.is_pressed()
	if phase == "fight" and event.is_action("ui_right"):
		right = event.is_pressed()
	if event.is_action("ui_down"):
		guard = event.is_pressed()
	if phase == "fight" and event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var held: bool = event.axis_value > 0.5
		if held and not triggers.get(event.axis, false):
			request_normal("Slash" if event.axis == JOY_AXIS_TRIGGER_LEFT else "5Hs")
		triggers[event.axis] = held
		get_viewport().set_input_as_handled()
		return
	if event.is_echo() or not event.is_pressed(): return
	if phase == "fight":
		var normal := ""
		if event is InputEventKey:
			normal = {KEY_K:"2K" if guard else "5K", KEY_L:"Slash", KEY_I:"5Hs"}.get(event.keycode, "")
		elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
			normal = "2K" if guard else "5K"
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
	var index := -1
	if event is InputEventKey:
		index = event.keycode - KEY_1
	elif event is InputEventJoypadButton:
		index = [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER].find(event.button_index)
	if index >= 0 and index < WEAPONS.size():
		if ground.can_call():
			if stop_ticks > 0:
				buffered = WEAPONS[index]
			else:
				call_weapon(WEAPONS[index])
		get_viewport().set_input_as_handled()

func request_normal(id: String) -> void:
	if hearth_stun > 0: return
	if id == "Slash":
		if ground.move == "c.S" and ground.confirmed and not ground.recovery_complete():
			ground.far_queued = true
			return
		id = "c.S" if absf(calls.foe_x - calls.hearth_x) <= Ground.CLOSE_RANGE else "f.S"
	if stop_ticks == 0:
		ground.start(id)
	elif ground.move.is_empty() or ground.recovery_complete() or ground.can_chain(id):
		buffered = id

func call_weapon(id: String) -> void:
	if hearth_stun == 0 and ground.can_call() and calls.use_this(id, calls.foe_x, "live"):
		play_foley(preload("res://assets/entrances/pitch/smoke-in.wav"), -10)
		ground.interrupt()

func start_fighting() -> void:
	phase = "fight"
	age = 0
	update_hud()
	queue_redraw()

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
	if round_fade.phase != "clear":
		round_fade._process(1.0/60.0)
		return
	if not impact.is_empty():
		impact.screen_age += 1
		if impact.screen_age >= 19: impact.clear()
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
			fight_tick()
		"takeout":
			# Let the finishing swing clear impact on the roster’s one-in-three
			# clock. The locked result cannot take damage or spend more stock.
			if age % 3 == 0:
				if not ground.move.is_empty():
					step_hearth(ground.advance_attack() * calls.hearth_face)
				sample = calls.next_frame()
			if age == TAKEOUT_TICKS:
				phase = "fall"
				age = 0
				fall_start = calls.foe_x
		"fall":
			advance_after_hit()
			if result_take != "loss" and age <= FALL_TICKS:
				calls.foe_x = clampf(fall_start + 38.0 * calls.hearth_face * ease(float(age)/FALL_TICKS,0.55),25,975)
			if age == FALL_TICKS: play_foley(preload("res://assets/audio/combat-v2/land.wav"), -5)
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

func contact_feedback(point: Vector2, surface: String, guarded: bool, face: int, strength: int, arc := "") -> void:
	impact = {"kind":2 if guarded else 1, "age":0, "screen_age":0, "surface":"blunt" if surface == "shield" else surface, "arc":arc,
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
	var side := 1 if calls.foe_x >= calls.hearth_x else -1
	calls.hearth_face = side
	if hearth_stun > 0: hearth_stun -= 1
	if ground.recovery_complete(): ground.interrupt()
	if not buffered.is_empty():
		if Ground.MOVES.has(buffered):
			ground.start(buffered)
		else:
			call_weapon(buffered)
		buffered = ""
	if ground.move.is_empty():
		var drive := int(right) - int(left)
		var previous := calls.hearth_x
		if not guard and hearth_stun == 0:
			var stride := 1.55 if drive * side > 0 else 1.10
			step_hearth(drive * stride)
		ground.step_motion((calls.hearth_x - previous) * side, guard)
	else:
		var before := calls.hearth_x
		var step := ground.advance_attack()
		step_hearth(step * side)
		ground.trace_step = (calls.hearth_x - before) * side
		var stroke: Dictionary = Ground.MOVES[ground.move]
		if ground.tick == int(stroke.startup)-1 or (stroke.has("second_hit") and ground.tick == int(stroke.second_hit.startup)-1):
			var swing: AudioStream = preload("res://assets/audio/combat-v2/swing_cut.wav")
			if ground.move in ["5K","2K"] or (ground.move == "c.S" and ground.tick < int(stroke.startup)):
				swing = preload("res://assets/audio/combat-v2/swing_staff.wav")
			play_foley(swing,-9)
		if step < 0 and ground.confirmed:
			# At Hearth's wall the catching opponent absorbs unused recoil.
			var remainder := ground.trace_step - step
			calls.foe_x = clampf(calls.foe_x + remainder * side,25,975)
	calls.rack_offset = Study.xy(ground.frame().rack) - Vector2(-38,-112)
	if calls.clock - calls.last_throw in range(0,8) and ground.move.is_empty(): calls.rack_offset = Vector2.ZERO
	if normal_stun > 0:
		normal_stun -= 1
	if normal_stun == 0:
		if pending_counter != Counter.NONE: start_block_counter(side)
		if attack_age < 0:
			calls.foe_x = move_toward(calls.foe_x, calls.hearth_x + 94 * side, 1.35)
			if absf(calls.foe_x - calls.hearth_x) <= 95: attack_age = 0
		else:
			attack_age += 1
	if counter == Counter.STEP_TO_HEARTH and attack_age > 0 and attack_age <= SHIELD_STEP_TICKS:
		calls.foe_x = move_toward(calls.foe_x, calls.hearth_x + side*94.0, SHIELD_STEP)
	var stance := rival_stance()
	var enemy_face := check_face if counter != Counter.NONE else -side
	var boxes := ground.rival_hurtboxes(calls.foe_x, stance[0], stance[1], enemy_face)
	sample = calls.next_frame(boxes, stance[0] == "block", stance[0] == "crouch_idle")
	if sample.attack != "" and calls.clock - 1 - calls.strike_start == calls.beat(sample.attack,"turn"):
		play_foley(preload("res://assets/audio/combat-v2/swing_cut_2.wav"), -10)
	var limit := calls.hearth_x + 80 * side
	calls.foe_x = clampf(calls.foe_x, limit,975) if side > 0 else clampf(calls.foe_x,25,limit)
	if not sample.strike.is_empty():
		var event: Dictionary = sample.strike
		var move_data: Dictionary = Study.STRIKES[event.weapon]
		blocked = event.result == "block"
		low_block = blocked and stance[0] == "crouch_idle"
		normal_stun = int(move_data.guard if blocked else move_data.stun)
		stun_duration = normal_stun
		recoil = "chest"
		pending_counter = Counter.CHECK_ALLOY if blocked else Counter.NONE
		counter = Counter.NONE
		attack_age = -1
		stop_ticks = 3 if event.weapon == "daggers" else 5
		contact_feedback(event.point, move_data.surface, blocked, sample.face, 1 if event.weapon == "daggers" else 3,
			{"scythe":"rise","hatchet":"drop"}.get(event.weapon, ""))
		if not blocked: rival_hp = maxi(0, rival_hp - int(move_data.damage))
		if rival_hp == 0:
			end_round(true)
			return
	if not ground.move.is_empty() and ground.strike_number() > ground.last_hit:
		var strike := Ground.rect(ground.frame().strike, calls.hearth_x, side)
		for body in boxes:
			var overlap := strike.intersection(body)
			if not overlap.has_area(): continue
			blocked = stance[0] == "crouch_idle" or (stance[0] == "block" and ground.move != "2K")
			var move_data := ground.confirm_contact(blocked)
			low_block = blocked and stance[0] == "crouch_idle"
			stop_ticks = maxi(stop_ticks, move_data.stop)
			normal_stun = int(move_data.get("blockstun",7)) if blocked else int(move_data.stun)
			stun_duration = normal_stun
			recoil = "legs" if ground.move == "2K" else "chest"
			var pommel := ground.move in ["5K","2K"] or (ground.move == "c.S" and ground.last_hit == 1)
			contact_feedback(overlap.get_center(), "blunt" if pommel else "cut", blocked, side, 1 if pommel else 3)
			if not blocked: rival_hp = maxi(0, rival_hp - int(move_data.damage))
			attack_age = -1
			counter = Counter.NONE
			pending_counter = Counter.STEP_TO_HEARTH if blocked and ground.move == "5Hs" else Counter.NONE
			if rival_hp == 0: end_round(true)
			break
	if phase != "fight": return
	# Anvil can turn to check a blocked cross-up with his seven-frame jab.
	if attack_age == SHIELD_CONTACT[counter]:
		var reach := (float(sample.x) - calls.foe_x) * enemy_face
		var front := (calls.hearth_x - calls.foe_x) * enemy_face
		var shield := Ground.rect([0,-105,ANVIL_REACH,-21], calls.foe_x, enemy_face)
		if counter != Counter.STEP_TO_HEARTH and sample.vulnerable and reach >= 0 and reach <= ANVIL_REACH and (front < 0 or reach <= front):
			if calls.confirm_opponent_hit(sample):
				contact_feedback(Vector2(sample.x,-80), "shield",false,enemy_face,2)
		elif front >= 0 and front <= ANVIL_REACH and ground.takes_hit(calls.hearth_x,shield,side):
			var guarding := guard and ground.move.is_empty()
			hp = maxi(0, hp - (2 if guarding else 10))
			hearth_guarded = guarding
			hearth_stun = 9 if guarding else 16
			buffered = ""
			ground.interrupt()
			contact_feedback(Vector2(calls.hearth_x + side*18,-80),"shield",guarding,enemy_face,2)
		if hp == 0:
			end_round(false)
			return
	if attack_age >= SHIELD_END[counter]:
		counter = Counter.NONE
		attack_age = -1

func end_round(won: bool) -> void:
	score.record(0 if won else 1)
	result_take = ("catch" if hp * 2 <= MAX_HP else "turn") if won else "loss"
	phase = "takeout"
	stop_ticks = 0
	buffered = ""
	release_directions()
	age = 0
	update_hud()

func update_hud() -> void:
	bars[0].value = hp
	bars[1].value = rival_hp
	inventory.visible = phase != "arrival"
	if inventory.visible:
		inventory.text = "Rack"
		for id: String in WEAPONS: inventory.text += "    %s ×%d" % [id.capitalize(), sample.stock[id]]
	if phase == "arrival":
		caption.text = ""
		if age >= FIRST_LINE and age < ANVIL_ENTRY: caption.text = "Hearth: Give me my pole, lad."
		if age >= ANVIL_LINE and age < LAST_LINE: caption.text = "Anvil: Take your time, Hearth."
		if age >= LAST_LINE and age < SHARED_FINISH: caption.text = "Hearth: There. Your turn."
		hint.text = "Enter / A   Skip entrance"
	elif phase == "fight":
		caption.text = MatchCeremony.round_call(score.next_number()) if age < 50 else ""
		if sample.down_age >= 0:
			var ticks_left := Study.KNOCKDOWN_TICKS - int(sample.down_age)
			caption.text = "Alloy down   %.1f s" % (ceilf(ticks_left / 6.0) / 10.0)
		hint.text = "← →  Walk     ↓  Guard / low Kick     K / A  Kick     L / LT  Slash     I / RT  Heavy     1–4 / X, Y, LB, RB  Call     Esc  Leave"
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

func _draw() -> void:
	if sample.is_empty() or size.x <= 0 or size.y <= 0: return
	var side := calls.hearth_face
	var camera := ArenaStage.camera({"players":[{"x":calls.hearth_x * 100},{"x":calls.foe_x * 100}]}, size, reduced_motion, FRAME_HEIGHT)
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
			draw_rival(rival, units)
			if phase == "fall":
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
		var word := "Takeout!" if phase == "takeout" else ("Anvil wins!" if result_take == "loss" else "Hearth wins!")
		CombatTypography.rule(self,center+Vector2.DOWN*52*scale_factor,320*scale_factor,CombatTypography.COUNTER,alpha)
		CombatTypography.word(self,word,center,roundi(84*scale_factor),size.x*.8,CombatTypography.PAPER,alpha,-.055,5*scale_factor)

func rival_stance() -> Array:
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

func draw_rival(at: Vector2, units: float) -> void:
	var facing := check_face if counter != Counter.NONE else -calls.hearth_face
	anvil.position = Vector2.ZERO
	if phase == "fall" and result_take != "loss" and age < FALL_TICKS:
		var t := float(age) / FALL_TICKS
		at.y -= 4.0 * t * (1.0-t) * 22 * units
		FighterArt.apply(anvil,0,"wall_reel",mini(4,1+age/6),units,facing)
	elif phase in ["fall","turn","catch","loss","result"] and result_take != "loss":
		FighterArt.apply(anvil, 0, "knockdown", 0, units, facing)
	elif phase in ["loss","result"] and result_take == "loss":
		RoundVictory.apply(anvil,{"character":0,"facing":facing},0 if rival_hp * 2 > MAX_HP else 1,
			VICTORY_TICKS if phase == "result" else age,units)
	elif phase in ["fight","takeout"] and normal_stun > 0 and not blocked:
		var recoil_age := age / 3 if phase == "takeout" else stun_duration-normal_stun
		CombatReactions.apply_frame(anvil, 0, recoil, recoil_age, units, facing)
	elif phase in ["fight","takeout"]:
		var stance := rival_stance()
		FighterArt.apply(anvil, 0, stance[0], stance[1], units, facing)
	else:
		PoseTransitions.idle(anvil, 0, "stand", age, units, facing)
	draw_set_transform(at + anvil.position, 0, anvil.scale)
	draw_texture_rect(anvil.texture, Rect2(anvil.offset, anvil.texture.get_size()), false)
	draw_set_transform(Vector2.ZERO)

func draw_play(hearth: Vector2, rival: Vector2, zero: Vector2, units: float, seat: Dictionary, lane: Vector2) -> void:
	art.show_perch(sample, seat)
	if sample.plane == "rear": art.draw_retriever(sample, zero, units, lane)
	for fx: Dictionary in sample.smoke:
		if fx.plane != "seat": art.smoke_cel(fx, seat, zero, units, lane)
	draw_rival(rival, units)
	if hearth_stun > 0 and not hearth_guarded:
		art.result_actor("loss", 1 if hearth_stun in range(5,13) else 0, hearth, units, calls.hearth_face, sample.stock)
	elif sample.cast and ground.move.is_empty() and ground.direction == 0 and not guard:
		art.hearth_actor(sample, hearth, units,calls.hearth_face)
	else:
		art.ground_actor(ground, sample.stock, hearth, units,calls.hearth_face)
	for prop: Dictionary in sample.props:
		art.weapon(prop, zero + Vector2(lane.x * float(prop.rear_parallax), 0), units, zero.y)
	var tell := hatchet_tell(sample,calls,zero,units)
	CombatOverhead.draw_behind(self,tell,units)
	art.show_alloy(sample, zero + Vector2.RIGHT * calls.ax * units, units)
	CombatOverhead.draw_front(self,tell,units)
	if not sample.throw.is_empty(): art.weapon(sample.throw, zero, units)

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
