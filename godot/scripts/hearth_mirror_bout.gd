extends "res://scripts/hearth_bout.gd"
## Local, simultaneous Hearth mirror. Both sides own the same normal and assist controllers.
const BACK := 0
const CAPTAIN := 1
const PARTNER := 2
const KEYS := [
	{KEY_LEFT:"left",KEY_RIGHT:"right",KEY_DOWN:"guard",KEY_UP:"jump",KEY_SPACE:"dash",KEY_J:"punch",KEY_K:"kick",KEY_L:"Slash",KEY_I:"Heavy",KEY_O:"drive",KEY_N:"burst",KEY_1:"daggers",KEY_2:"scythe",KEY_3:"hatchet",KEY_4:"broadsword"},
	{KEY_A:"left",KEY_D:"right",KEY_S:"guard",KEY_W:"jump",KEY_E:"dash",KEY_V:"punch",KEY_F:"kick",KEY_G:"Slash",KEY_H:"Heavy",KEY_Q:"drive",KEY_B:"burst",KEY_R:"daggers",KEY_T:"scythe",KEY_Y:"hatchet",KEY_U:"broadsword"}]
const PAD := {JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right",JOY_BUTTON_DPAD_DOWN:"guard",JOY_BUTTON_DPAD_UP:"jump",JOY_BUTTON_B:"punch",JOY_BUTTON_A:"kick",
	JOY_BUTTON_X:"daggers",JOY_BUTTON_Y:"scythe",JOY_BUTTON_LEFT_SHOULDER:"hatchet",JOY_BUTTON_RIGHT_SHOULDER:"broadsword",JOY_BUTTON_LEFT_STICK:"dash",JOY_BUTTON_RIGHT_STICK:"burst"}

class MirrorFighter:
	var moves := Ground.new()
	var assist: Study
	var view := {}
	var health := MAX_HP
	var stun := 0
	var guarded := false
	var held := {}
	var buffer := ""
	var joined := false

var teams: Array[MirrorFighter] = [MirrorFighter.new(),MirrorFighter.new()]
var layers: Array[Control] = []
var rack_two := Label.new()
var celebration := ""
var pads: Array[int] = []
var online: NativePeer

func _ready() -> void:
	super._ready()
	for child in get_children():
		if child is Label and child.text in ["Hearth","Anvil"]:
			child.text = "P1  Hearth" if child.text == "Hearth" else "P2  Hearth"
	rack_two.position = Vector2(726,69)
	rack_two.add_theme_font_override("font",GuildTheme.SEMIBOLD)
	rack_two.add_theme_font_size_override("font_size",17)
	rack_two.add_theme_constant_override("outline_size",4)
	add_child(rack_two)
	var alternate := art.palette(true)
	for depth in 3:
		for owner in 2:
			var layer := Control.new()
			layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(layer)
			move_child(layer,layers.size())
			layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			layer.material = alternate if owner == 1 else material
			layer.draw.connect(draw_team.bind(layer,owner,depth))
			layers.append(layer)
	var front := Control.new()
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(front)
	move_child(front,layers.size())
	front.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	front.draw.connect(draw_overlay.bind(front))
	layers.append(front)
	refresh_pads()
	Input.joy_connection_changed.connect(joy_changed)
	update_hud()

func joy_changed(_device: int,_connected: bool) -> void:
	refresh_pads()
	release_directions()

func refresh_pads() -> void:
	pads.assign(Input.get_connected_joypads())

func reset_round(entrance: bool, facing := 1) -> void:
	defense.reset(entrance)
	for i in 2:
		var p := teams[i]
		p.moves.interrupt()
		p.moves.body.reset()
		p.assist = Study.new(art.data,area,i)
		p.assist.hearth_face = facing if i == 0 else -facing
		p.assist.hearth_x = 366 if p.assist.hearth_face > 0 else 634
		p.assist.foe_x = 1000-p.assist.hearth_x
		p.assist.ax = p.assist.hearth_x
		p.health = MAX_HP
		p.stun = 0
		p.guarded = false
		p.moves.start_reaction(0,false)
		p.buffer = ""
		p.joined = false
		p.held.clear()
		p.view = p.assist.next_frame()
	calls = teams[0].assist
	ground = teams[0].moves
	sample = teams[0].view
	impact.clear()
	stop_ticks = 0
	celebration = ""
	sequence.owner = -1
	reset_flash()
	slam_takeout = false
	thrown_loser = -1
	phase = "arrival" if entrance else "fight"
	age = 0
	update_hud()
	redraw_match()

func release_directions() -> void:
	for f in defense.fighters:
		f.pressed.clear()
		f.request = ""
	program_pressed.clear()
	for p in teams:
		p.held.clear()
		p.moves.body.clear_input()

func _input(e: InputEvent) -> void:
	if leave_event(e):
		if phase == "result" and score.finished(): main_menu_requested.emit()
		get_viewport().set_input_as_handled()
		finished.emit()
		return
	if online != null:
		if e.is_action_pressed("ui_accept") and online.phase == "result":
			online.request_rematch()
		else: online.call("read_input",e)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ui_accept") and phase in ["arrival","result"]:
		if phase == "arrival": start_fighting()
		else: close_scrum()
		get_viewport().set_input_as_handled()
		return
	if phase != "fight" or e.is_echo(): return
	var owner := -1
	var command := ""
	var pressed := e.is_pressed()
	if e is InputEventKey:
		for i in 2:
			if KEYS[i].has(e.keycode):
				owner = i
				command = KEYS[i][e.keycode]
				break
	elif e is InputEventJoypadButton or e is InputEventJoypadMotion:
		owner = pads.find(e.device)
		if owner not in [0,1]: return
		if e is InputEventJoypadButton: command = PAD.get(e.button_index,"")
		elif e.axis == JOY_AXIS_LEFT_X:
			teams[owner].held.axis_left = e.axis_value < -.45
			teams[owner].held.axis_right = e.axis_value > .45
			direction_changed(teams[owner])
			return
		elif e.axis == JOY_AXIS_LEFT_Y:
			var fighter := teams[owner]
			fighter.held.axis_guard = e.axis_value > .45
			if e.axis_value < -.55 and not fighter.held.get("up",false):
				if stop_ticks > 0 and fighter.stun == 0 and sequence.owner < 0 and flash_left == 0: fighter.buffer = "jump"
				else: issue(fighter,"jump")
			fighter.held.up = e.axis_value < -.35
			sample_team(fighter)
			return
		elif e.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
			command = "Slash" if e.axis == JOY_AXIS_TRIGGER_LEFT else "Heavy"
			pressed = e.axis_value > .5
			if bool(teams[owner].held.get(command,false)) == pressed: return
			teams[owner].held[command] = pressed
	if owner < 0 or command.is_empty(): return
	apply_command(owner,command,pressed,e is InputEventJoypadButton)
	get_viewport().set_input_as_handled()

func apply_command(owner: int,command: String,pressed: bool,gamepad := false) -> void:
	var p := teams[owner]
	if flash_left > 0 and command in WEAPONS:
		enter_program(owner,command,pressed,false,gamepad)
		return
	var chord := defense.chord(owner,command,pressed,movement(p)*p.assist.hearth_face)
	if not chord.is_empty(): defense.request(owner,chord,self)
	if not chord.is_empty() or command in ["drive","burst"]:
		return
	if command in ["left","right","guard"]:
		p.held[command] = pressed
		direction_changed(p)
	elif pressed and p.stun == 0 and sequence.owner < 0 and flash_left == 0:
		if command == "dash" and not p.moves.can_air_dash(): return
		if command == "dash": command = dash_command(p)
		command = p.moves.resolve_button(command,low(p),absf(p.assist.foe_x-p.assist.hearth_x))
		if stop_ticks > 0 and command != "follow.S": p.buffer = command
		else: issue(p,command)

func sample_team(p: MirrorFighter, advance := false) -> void:
	p.moves.body.sample_direction(movement(p),low(p),p.assist.hearth_face,advance)

func dash_command(p: MirrorFighter) -> String:
	var side := movement(p) if movement(p) != 0 else p.assist.hearth_face
	return "dash_left" if side < 0 else "dash_right"

func direction_changed(p: MirrorFighter) -> void:
	sample_team(p)
	if p.moves.body.horizontal_tap(movement(p)) and p.moves.can_air_dash() and p.stun == 0 and sequence.owner < 0 and flash_left == 0:
		if stop_ticks > 0: p.buffer = dash_command(p)
		else: issue(p, dash_command(p))

func low(p: MirrorFighter) -> bool:
	return p.held.get("guard",false) or p.held.get("axis_guard",false)

func movement(p: MirrorFighter) -> int:
	return int(p.held.get("right",false) or p.held.get("axis_right",false))-int(p.held.get("left",false) or p.held.get("axis_left",false))

func high(p: MirrorFighter) -> bool:
	return not low(p) and movement(p)*p.assist.hearth_face < 0

func def_moves(i: int) -> Ground: return teams[i].moves
func def_assist(i: int) -> Study: return teams[i].assist
func def_body(i: int) -> Personal: return teams[i].moves.body
func def_x(i: int) -> float: return teams[i].assist.hearth_x
func def_hp(i: int) -> int: return teams[i].health
func def_stun(i: int) -> int: return teams[i].stun

func def_super_lock() -> bool:
	if sequence.owner >= 0 or flash_left > 0: return true
	for p in teams:
		if p.moves.move == Ground.SUPER or not p.assist.instruction.state.is_empty(): return true
	return false

func def_neutral(i: int) -> bool:
	var moves := teams[i].moves
	return (moves.guard_ready() or moves.air_throw_tick == Study.THROW_RELEASE) and moves.body.down_left == 0

func def_guard(i: int) -> bool:
	var p := teams[i]
	return can_guard(p) and (high(p) or (low(p) and p.moves.body.air_tick < 0) or p.guarded and p.stun > 0)

func def_react(i: int, duration: int, guarding: bool) -> void:
	teams[i].stun = duration
	teams[i].guarded = guarding
	if not guarding and duration>0: teams[i].moves.start_reaction(duration,low(teams[i]))

func def_interrupt(i: int) -> void:
	var p := teams[i]
	p.buffer = ""
	p.moves.interrupt()
	p.moves.body.interrupt_dash()

func def_place(i: int, home: float, target: float, face: int) -> void:
	var p := teams[i].assist
	var other := teams[1-i].assist
	p.hearth_x = home
	other.foe_x = home
	p.foe_x = target
	other.hearth_x = target
	p.hearth_face = face
	other.hearth_face = -face

func def_pair_assists() -> void:
	for p in teams:
		update_rack(p.assist,p.moves)
		p.view = p.assist.next_frame()
		partner_foley(p.assist,p.view)
	sample = teams[0].view

func def_throw_damage(i: int, damage: int) -> void:
	def_body(i).earn(damage,true,false)
	def_body(1-i).earn(damage,false,false)
	teams[1-i].health = maxi(0,teams[1-i].health-damage*HP_PER_POINT)
	if teams[1-i].health == 0: thrown_loser = 1-i
	check_mirror_result()

func def_cpu_decision() -> void:
	pass

func issue(p: MirrorFighter, command: String) -> void:
	if defense.locked(teams.find(p)) or p.stun > 0 or p.moves.body.down_left > 0 or sequence.owner >= 0 or flash_left > 0: return
	if command in ["dash_left", "dash_right"]:
		p.moves.air_dash(-1 if command == "dash_left" else 1, p.assist.hearth_face, p.assist.hearth_x)
		return
	if command == "jump":
		if p.moves.move.is_empty(): p.moves.body.jump(movement(p))
		return
	if command in WEAPONS:
		if p.moves.call_alloy(p.assist,command):
			play_foley(preload("res://assets/entrances/pitch/smoke-in.wav"),-10)
		return
	command = p.moves.resolve_button(command,low(p),absf(p.assist.foe_x-p.assist.hearth_x))
	begin_move(p.moves,p.assist,p.view,command,0 if p == teams[0] else 1)

func advance_body(p: MirrorFighter) -> float:
	var sim := p.assist
	if p.stun > 0: p.stun -= 1
	if p.moves.recovery_complete(): p.moves.interrupt()
	if p.assist.phase == "super" and p.moves.move != Ground.SUPER: p.assist.finish_super(sim.hearth_x)
	var delta := p.moves.advance_fighter(0 if defense.locked(teams.find(p)) else movement(p), low(p), p.stun, sim.hearth_face)
	air_foley(p.moves)
	return clampf(sim.hearth_x+delta,40,960)

func boxes_of(p: MirrorFighter) -> Array[Rect2]:
	if defense.fighters[teams.find(p)].invulnerable(): return []
	return p.moves.hurtboxes(p.assist.hearth_x, p.assist.hearth_face)

func wall_margin(_player: int) -> float: return 40.0

func separate_positions(xs: Array[float]) -> void:
	var gap := 80.0
	var left_id := 0 if teams[0].assist.hearth_face > 0 else 1
	var near := xs[left_id]
	var far := xs[1-left_id]
	if far-near >= gap: return
	near = clampf((near+far-gap)*.5,40,960-gap)
	xs[left_id] = near
	xs[1-left_id] = near+gap

func can_guard(p: MirrorFighter) -> bool:
	return not defense.locked(teams.find(p)) and p.moves.body.down_left == 0 and p.moves.guard_ready() and (p.stun == 0 or p.guarded)

func fight_tick() -> void:
	if sequence.owner >= 0:
		advance_capture()
		return
	for p in teams:
		if not p.buffer.is_empty():
			var command := p.buffer
			p.buffer = ""
			issue(p,command)
			if flash_left > 0: return
	var xs: Array[float] = [advance_body(teams[0]),advance_body(teams[1])]
	separate_positions(xs)
	for i in 2:
		var p := teams[i]
		var step := (xs[i]-p.assist.hearth_x)*p.assist.hearth_face
		if p.moves.move.is_empty(): p.moves.step_motion(step,low(p))
		else:
			p.moves.trace_step = step
			swing_foley(p.moves)
		p.assist.hearth_x = xs[i]
		p.assist.foe_x = xs[1-i]
		update_rack(p.assist, p.moves)
	for i in 2:
		var p := teams[i]
		var other := teams[1-i]
		p.view = p.assist.next_frame(boxes_of(other),can_guard(other) and high(other),can_guard(other) and low(other))
		partner_foley(p.assist,p.view)
		xs[1-i] = p.assist.foe_x
	separate_positions(xs)
	for i in 2:
		teams[i].assist.hearth_x = xs[i]
		teams[i].assist.foe_x = xs[1-i]
	var hits: Array[Dictionary] = []
	for i in 2: collect_hits(i,hits)
	# A confirmed capture owns both fighters from the contact tick. Resolve
	# a simultaneous trade as ordinary damage, so neither side can be stranded.
	var catches: Array = hits.filter(func(h: Dictionary) -> bool: return h.get("skewer",false))
	var trade := false
	if not catches.is_empty():
		for h: Dictionary in hits:
			if h.owner != catches[0].owner and not h.get("partner",false) and not h.block: trade = true
	for event: Dictionary in hits:
		var p := teams[int(event.owner)]
		var other := teams[1-int(event.owner)]
		if event.get("partner",false):
			if other.assist.confirm_opponent_hit(other.view):
				contact_feedback(event.point,"blunt",false,p.assist.hearth_face,2)
			continue
		var data: Dictionary = event.data
		var block := bool(event.block)
		defense.cancel(1-int(event.owner))
		if not block:
			var reserve := 1 if ((event.get("skewer",false) and not trade) or event.get("last",false)) and other.health > 0 else 0
			other.health = maxi(reserve,other.health-int(data.damage)*HP_PER_POINT)
		other.stun = maxi(other.stun,int(data.get("guard",data.get("blockstun",7)) if block else data.stun))
		other.guarded = block
		if block: guard_push(int(event.owner),event.get("assist_face",p.assist.hearth_face),data.block_push,event.has("assist_face"))
		else: other.moves.start_reaction(other.stun,low(other))
		if not event.get("super",false): p.moves.body.earn(data.damage,true,block)
		other.moves.body.earn(data.damage,false,block)
		if not block and data.has("down"):
			other.moves.body.knockdown(data.down,p.assist.hearth_face)
			p.assist.pushed = false
		if event.get("skewer",false) and not trade:
			sequence.start(int(event.owner),p.assist.hearth_face,event.point,art.izuna.receiver.outline)
			sequence.drop_pole(Vector2(other.assist.hearth_x,other.moves.body.y),other.moves.frame().polearm,other.assist.hearth_face)
			other.moves.body.air_tick = -1
		other.moves.interrupt()
		other.moves.body.interrupt_dash()
		other.buffer = ""
		stop_ticks = maxi(stop_ticks,int(event.stop))
		contact_feedback(event.point,event.surface,block,p.assist.hearth_face,2,event.get("arc",""))
	sample = teams[0].view
	if sequence.owner < 0: check_mirror_result()

func check_mirror_result() -> void:
	if teams[0].health == 0 or teams[1].health == 0:
		var winner := 2 if teams[0].health == teams[1].health else int(teams[1].health > teams[0].health)
		for p in teams: p.assist.instruction.round_ended(p.assist,p.view)
		score.record(winner)
		if winner < 2: celebration = "turn" if teams[winner].health*2 > MAX_HP else "catch"
		phase = "takeout"
		age = 0
		stop_ticks = 0
		release_directions()

func collect_hits(i: int,hits: Array[Dictionary]) -> void:
	var p := teams[i]
	var other := teams[1-i]
	var event: Dictionary = p.view.strike
	if not event.is_empty():
		var data := Study.Instruction.strike_data(event,Study.STRIKES[event.weapon])
		hits.append({"owner":i,"block":event.result=="block","point":event.point,"data":data,"surface":data.surface,
			"super":event.get("instruction",false),"last":event.get("last",false),"assist_face":int(p.view.face),
			"arc":"drop" if event.get("finisher",false) else {"hatchet":"drop","scythe":"rise"}.get(event.weapon,""),"stop":3 if event.weapon=="daggers" else 5})
	if p.moves.strike_number() <= p.moves.last_hit: return
	var strike := p.moves.world_strike(p.assist.hearth_x, p.assist.hearth_face)
	var super_move := p.moves.move == Ground.SUPER
	if super_move and other.moves.body.air_tick < 0: return
	for body in boxes_of(other):
		var overlap := strike.intersection(body)
		if overlap.has_area():
			var attack: Dictionary = Ground.MOVES[p.moves.move]
			var guarding_low := low(other) and other.moves.body.air_tick < 0
			var guarded: bool = can_guard(other) and ((guarding_low and not attack.get("overhead", false))
				or (high(other) and not guarding_low and (other.moves.body.air_tick >= 0 or not attack.get("low",false))))
			var move := p.moves.confirm_contact(guarded)
			hits.append({"owner":i,"data":move,"block":guarded,"point":overlap.get_center(),"stop":move.stop,
				"surface":p.moves.surface(),"super":super_move,"skewer":super_move and not guarded})
			return
	if not super_move and other.view.vulnerable:
		var overlap := strike.intersection(Study.hurtbox(other.view))
		if overlap.has_area():
			p.moves.confirm_contact(false)
			hits.append({"owner":i,"partner":true,"point":overlap.get_center()})

func advance_capture() -> void:
	var attacker := teams[sequence.owner]
	var target := teams[1-sequence.owner]
	sequence.tick += 1
	for p in teams:
		p.assist.rack.step()
		p.view.props = p.assist.loose(p.assist.rack)
	update_capture_pose(attacker.moves)
	var damage := int(Capture.STRIKES.get(sequence.tick,0))
	if damage:
		target.health = maxi(0 if sequence.tick == Capture.SLAM else 1,target.health-damage*HP_PER_POINT)
		target.moves.body.earn(damage,false,false)
		capture_impact()
	if sequence.tick == Capture.SLAM:
		target.assist.hearth_x = sequence.landing
		attacker.assist.foe_x = sequence.landing
		target.moves.body.y = 0
		if target.health == 0:
			slam_takeout = true
			attacker.moves.interrupt()
			sequence.owner = -1
			check_mirror_result()
			return
	if sequence.tick >= Capture.FINISH:
		attacker.assist.finish_super(sequence.landing)
		attacker.moves.interrupt()
		target.moves.body.knockdown(Capture.DOWN-(Capture.FINISH-Capture.SLAM),sequence.side)
		target.moves.body.down_length = Capture.DOWN
		target.stun = target.moves.body.down_left
		target.guarded = false
		sequence.owner = -1

func _physics_process(_delta: float) -> void:
	if round_fade.phase != "clear":
		round_fade._process(1.0/60)
		return
	if not impact.is_empty():
		impact.screen_age += 1
		if impact.screen_age >= 19: impact.clear()
	if phase == "fight":
		for p in teams: sample_team(p,true)
	if flash_left > 0:
		advance_flash(teams[flash_owner].assist.hearth_face)
		update_hud()
		redraw_match()
		return
	if stop_ticks > 0:
		stop_ticks -= 1
		redraw_match()
		return
	age += 1
	match phase:
		"arrival":
			if age >= 75: start_fighting()
		"fight": fight_frame()
		"takeout","fall","victory":
			if slam_takeout: settle_final_drop(teams[score.last_winner].assist)
			if phase != "takeout" or age%3 == 0:
				for i in 2:
					var p := teams[i]
					if phase != "victory":
						var travel := p.moves.advance_round_end(p.assist.hearth_face)
						p.assist.hearth_x = clampf(p.assist.hearth_x + travel, 40, 960)
						teams[1-i].assist.foe_x = p.assist.hearth_x
						update_rack(p.assist, p.moves)
					if phase == "victory" and age == (23 if celebration=="catch" else 52):
						p.assist.release_load(p.view)
						p.joined = true
					if p.joined:
						p.assist.rack.step()
						p.view.props = p.assist.loose(p.assist.rack)
					else: p.view = p.assist.next_frame()
			if phase == "takeout" and age >= TAKEOUT_TICKS:
				phase = "fall"
				age = 0
			elif phase == "fall" and age >= FALL_TICKS+DOWN_HOLD:
				phase = "victory"
				age = 0
			elif phase == "victory" and age >= VICTORY_TICKS:
				phase = "result"
				age = 0
		"result":
			if age >= WINNER_HOLD and not score.finished(): close_scrum()
	update_hud()
	redraw_match()

func close_scrum() -> void:
	if online == null: super.close_scrum()

func rack_label(p: MirrorFighter) -> String:
	var slots := PackedStringArray()
	for id: String in WEAPONS: slots.append("%s ×%d" % [id.capitalize(),p.view.stock[id]])
	var order := p.assist.instruction.status(p.assist.rack)
	return "    ".join(slots) + ("\n"+order if phase=="fight" and not order.is_empty() else "")

func update_hud() -> void:
	if bars.is_empty() or teams[0].view.is_empty(): return
	update_lamps()
	for i in 2: bars[i].value = teams[i].health
	momentum.visible = phase == "fight"
	momentum.text = "P1   "+meter_label(teams[0].moves.body.meter)+"        P2   "+meter_label(teams[1].moves.body.meter)
	inventory.text = rack_label(teams[0])
	rack_two.text = rack_label(teams[1])
	caption.text = ""
	hint.text = ""
	if phase == "arrival":
		caption.text = ArenaStage.area_name(area)
		hint.text = "Enter / A   Start scrum"
	elif phase == "fight":
		if age < 50: caption.text = MatchCeremony.round_call(score.next_number())
		hint.text = "P1  Arrows · J K L I · 1–4 · N Burst     P2  WASD · V F G H · R T Y U · B Burst     Throw   ←/→ + P+K"
		if flash_left > 0: caption.text = ""
	elif phase == "result":
		hint.text = "Scrums  %d – %d" % [score.wins[0],score.wins[1]]
		if score.finished(): hint.text += "      Match record  %d – %d       Enter   Rematch      Esc   Main menu" % [score.match_wins[0],score.match_wins[1]]

func redraw_match() -> void:
	queue_redraw()
	for layer in layers: layer.queue_redraw()

func framing() -> Dictionary:
	return ArenaStage.camera({"players":[camera_actor(teams[0].assist.hearth_x, teams[0].moves),
		camera_actor(teams[1].assist.hearth_x, teams[1].moves)]},size,reduced_motion,FRAME_HEIGHT)

func _draw() -> void:
	if teams[0].view.is_empty(): return
	var cam := framing()
	ArenaStage.draw(self,false,area,cam.center,cam.zoom,cam.get("lift", 0.0))

func draw_team(canvas: Control,i: int,depth: int) -> void:
	var p := teams[i]
	var s := p.view
	var cam := framing()
	var units := size.x*float(cam.zoom)/1000
	var zero := Vector2(size.x*(.5-cam.center*cam.zoom),ArenaStage.floor_line(size)+float(cam.get("lift",0.0)))
	var home := zero+Vector2.RIGHT*p.assist.hearth_x*units
	var lane := Study.rear_offset(size,cam)
	var face := p.assist.hearth_face
	art.canvas = canvas
	art.study = p.assist
	match depth:
		BACK:
			art.shadow(home,units)
			var seat := Study.perch_projection(art.standby,area,size,cam,s.seat)
			if not p.joined:
				art.show_perch(s,seat)
				art.instruction_bag(s,zero,units,true)
				if s.plane=="rear": art.draw_retriever(s,zero,units,lane)
				for fx: Dictionary in s.smoke:
					if fx.plane!="seat": art.smoke_cel(fx,seat,zero,units,lane)
		CAPTAIN:
			if phase == "fight": art.air_wake(p.moves, zero, units)
			home.y += p.moves.body.y*units
			pressure_ring(canvas,i,home,units,face,false)
			if defense.owner == 1-i:
				art.throw_receiver(p.moves,s.stock,zero,units,defense.motion,defense.tick)
			elif sequence.owner == 1-i:
				if sequence.tick >= Capture.SLAM:
					art.result_actor("loss",3,zero+Vector2.RIGHT*sequence.landing*units,units,face,s.stock)
				else:
					var loose := sequence.loose_pole()
					art.capture_cel(art.izuna.pole,"izuna-pole",0,zero+loose.origin*units,units,1,loose.get_rotation())
					art.capture_cel(art.izuna.receiver,"izuna-receiver",0,zero+sequence.victim_point()*units,units,face,sequence.rotation())
			elif (slam_takeout or thrown_loser == i) and phase in ["takeout","fall"] and score.last_winner != i:
				art.result_actor("loss",3,home,units,face,s.stock)
			elif phase in ["fall","victory","result"] and score.last_winner!=i:
				var fall_key := mini(3,key(LOSS,age*2)) if phase=="fall" else 3
				if p.joined: fall_key = key(LOSS,VICTORY_TICKS if phase=="result" else age+19)
				art.result_actor("loss",fall_key,home,units,face,s.stock)
			elif phase in ["victory","result"]:
				var tick := VICTORY_TICKS if phase=="result" else age
				art.result_actor(celebration,key(CATCH if celebration=="catch" else TURN,tick),home,units,face,s.stock)
				if p.joined and celebration=="turn":
					var knee := zero + Vector2.RIGHT*(teams[1-i].assist.hearth_x-face*62)*units
					art.acting_cel("turn",4+key(CHECK,tick),knee,units,face)
			elif phase == "fight" and p.moves.body.down_left > 0:
				art.result_actor("loss",p.moves.body.fall_pose(),home,units,face,s.stock)
			elif p.moves.clip in ["burst","throw-forward","throw-back"]:
				art.ground_actor(p.moves,s.stock,home,units,face)
			elif p.stun > 0 and not p.guarded:
				art.hit_reaction(p.moves,p.stun,s.stock,home,units,face)
			elif s.get("instruction_throw",-1)>=0 and p.moves.move.is_empty() and ((programming and flash_owner==i) or (p.moves.direction==0 and p.moves.body.air_tick<0 and not low(p))):
				art.instruction_throw(s.instruction_throw,s.stock,home,units,face)
			elif s.cast and p.moves.move.is_empty() and p.moves.direction==0 and p.moves.body.air_tick < 0:
				art.hearth_actor(s,home,units,face)
			else: art.ground_actor(p.moves,s.stock,home,units,face)
			pressure_ring(canvas,i,home,units,face,true)
		PARTNER:
			for prop: Dictionary in s.props:
				art.weapon(prop,zero+Vector2(lane.x*float(prop.rear_parallax),0),units,zero.y)
			if not p.joined:
				var at := zero+Vector2.RIGHT*float(s.x)*units
				var tell := hatchet_tell(s,p.assist,zero,units)
				CombatOverhead.draw_behind(canvas,tell,units)
				art.show_alloy(s,at,units)
				if defense.owner == i: art.throw_partner(defense.motion,defense.tick,zero,units)
				if sequence.owner == i or (show_final_drop() and score.last_winner == i):
					art.super_partner(sequence,zero,units)
				CombatOverhead.draw_front(canvas,tell,units)
				art.instruction_bag(s,zero,units)
				if not s.throw.is_empty(): art.weapon(s.throw,zero,units)
	art.canvas = self

func draw_overlay(canvas: Control) -> void:
	if not impact.is_empty():
		var cam := framing()
		var units := size.x*float(cam.zoom)/1000
		var zero := Vector2(size.x*(.5-cam.center*cam.zoom),ArenaStage.floor_line(size)+float(cam.get("lift",0.0)))
		var spec := CombatImpacts.drawing(impact)
		if not spec.is_empty(): CombatImpacts.draw_sprite(canvas,spec,zero+Vector2(impact.point)*units,units,spec.facing)
	if phase == "takeout" or phase == "result":
		var word := "Takeout!" if phase == "takeout" else ("Draw" if score.last_winner==2 else "P%d Hearth wins!" % (score.last_winner+1))
		CombatTypography.word(canvas,word,size*Vector2(.5,.30),78,size.x*.8,CombatTypography.PAPER,1,-.055,5)
