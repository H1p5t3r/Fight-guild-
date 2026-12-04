extends "res://scripts/hearth_bout.gd"
## Local, simultaneous Hearth mirror. Both sides own the same normal and assist controllers.
const ALT := preload("res://assets/fighters/hearth/mirror.gdshader")
const BACK := 0
const CAPTAIN := 1
const PARTNER := 2
const KEYS := [
	{KEY_LEFT:"left",KEY_RIGHT:"right",KEY_DOWN:"guard",KEY_K:"kick",KEY_L:"Slash",KEY_I:"5Hs",KEY_1:"daggers",KEY_2:"scythe",KEY_3:"hatchet",KEY_4:"broadsword"},
	{KEY_A:"left",KEY_D:"right",KEY_S:"guard",KEY_F:"kick",KEY_G:"Slash",KEY_H:"5Hs",KEY_R:"daggers",KEY_T:"scythe",KEY_Y:"hatchet",KEY_U:"broadsword"}]
const PAD := {JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right",JOY_BUTTON_DPAD_DOWN:"guard",JOY_BUTTON_A:"kick",
	JOY_BUTTON_X:"daggers",JOY_BUTTON_Y:"scythe",JOY_BUTTON_LEFT_SHOULDER:"hatchet",JOY_BUTTON_RIGHT_SHOULDER:"broadsword"}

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
	var alternate := ShaderMaterial.new()
	alternate.shader = ALT
	for depth in 3:
		for owner in 2:
			var layer := Control.new()
			layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(layer)
			move_child(layer,layers.size())
			layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			if owner == 1: layer.material = alternate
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
	for i in 2:
		var p := teams[i]
		p.moves.interrupt()
		p.assist = Study.new(art.data,area,i)
		p.assist.hearth_face = facing if i == 0 else -facing
		p.assist.hearth_x = 366 if p.assist.hearth_face > 0 else 634
		p.assist.foe_x = 1000-p.assist.hearth_x
		p.assist.ax = p.assist.hearth_x
		p.health = MAX_HP
		p.stun = 0
		p.guarded = false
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
	phase = "arrival" if entrance else "fight"
	age = 0
	update_hud()
	redraw_match()

func release_directions() -> void:
	for p in teams: p.held.clear()

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if phase == "result" and score.finished(): main_menu_requested.emit()
		get_viewport().set_input_as_handled()
		finished.emit()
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
			return
		elif e.axis == JOY_AXIS_LEFT_Y:
			teams[owner].held.axis_guard = e.axis_value > .45
			return
		elif e.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
			command = "Slash" if e.axis == JOY_AXIS_TRIGGER_LEFT else "5Hs"
			pressed = e.axis_value > .5
			if bool(teams[owner].held.get(command,false)) == pressed: return
			teams[owner].held[command] = pressed
	if owner < 0 or command.is_empty(): return
	var p := teams[owner]
	if command in ["left","right","guard"]: p.held[command] = pressed
	elif pressed and p.stun == 0:
		if stop_ticks > 0: p.buffer = command
		else: issue(p,command)
	get_viewport().set_input_as_handled()

func low(p: MirrorFighter) -> bool:
	return p.held.get("guard",false) or p.held.get("axis_guard",false)

func movement(p: MirrorFighter) -> int:
	return int(p.held.get("right",false) or p.held.get("axis_right",false))-int(p.held.get("left",false) or p.held.get("axis_left",false))

func high(p: MirrorFighter) -> bool:
	return not low(p) and movement(p)*p.assist.hearth_face < 0

func issue(p: MirrorFighter, command: String) -> void:
	if p.stun > 0: return
	if command in WEAPONS:
		if p.moves.can_call() and p.assist.use_this(command,p.assist.foe_x,"live"):
			p.moves.interrupt()
			play_foley(preload("res://assets/entrances/pitch/smoke-in.wav"),-10)
		return
	if command == "Slash":
		if p.moves.move == "c.S" and p.moves.confirmed and not p.moves.recovery_complete():
			p.moves.far_queued = true
			return
		command = "c.S" if absf(p.assist.foe_x-p.assist.hearth_x)<=Ground.CLOSE_RANGE else "f.S"
	if command == "kick": command = "2K" if low(p) else "5K"
	p.moves.start(command)

func advance_body(p: MirrorFighter) -> float:
	var sim := p.assist
	if p.stun > 0: p.stun -= 1
	if p.moves.recovery_complete(): p.moves.interrupt()
	if not p.buffer.is_empty():
		issue(p,p.buffer)
		p.buffer = ""
	var delta := 0.0
	if p.moves.move.is_empty():
		var walk := movement(p)
		if p.stun == 0 and not low(p):
			delta = walk*(1.55 if walk*sim.hearth_face > 0 else 1.10)
	else:
		delta = p.moves.advance_attack()*sim.hearth_face
	return clampf(sim.hearth_x+delta,40,960)

func boxes_of(p: MirrorFighter) -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for box: Array in p.moves.frame().get("hurt",Ground.GUARD_HURT):
		boxes.append(Ground.rect(box,p.assist.hearth_x,p.assist.hearth_face))
	return boxes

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
	return p.moves.move.is_empty() and (p.stun == 0 or p.guarded)

func fight_tick() -> void:
	var xs: Array[float] = [advance_body(teams[0]),advance_body(teams[1])]
	separate_positions(xs)
	for i in 2:
		var p := teams[i]
		var step := (xs[i]-p.assist.hearth_x)*p.assist.hearth_face
		if p.moves.move.is_empty(): p.moves.step_motion(step,low(p))
		else: p.moves.trace_step = step
		p.assist.hearth_x = xs[i]
		p.assist.foe_x = xs[1-i]
		p.assist.rack_offset = Study.xy(p.moves.frame().rack)-Vector2(-38,-112)
		if p.assist.clock-p.assist.last_throw in range(8) and p.moves.move.is_empty(): p.assist.rack_offset = Vector2.ZERO
	for i in 2:
		var p := teams[i]
		var other := teams[1-i]
		p.view = p.assist.next_frame(boxes_of(other),can_guard(other) and high(other),can_guard(other) and low(other))
		xs[1-i] = p.assist.foe_x
	separate_positions(xs)
	for i in 2:
		teams[i].assist.hearth_x = xs[i]
		teams[i].assist.foe_x = xs[1-i]
	var hits: Array[Dictionary] = []
	for i in 2: collect_hits(i,hits)
	for event: Dictionary in hits:
		var p := teams[int(event.owner)]
		var other := teams[1-int(event.owner)]
		if event.get("partner",false):
			if other.assist.confirm_opponent_hit(other.view):
				contact_feedback(event.point,"blunt",false,p.assist.hearth_face,2)
			continue
		var data: Dictionary = event.data
		var block := bool(event.block)
		if not block: other.health = maxi(0,other.health-int(data.damage))
		other.stun = maxi(other.stun,int(data.get("guard",data.get("blockstun",7)) if block else data.stun))
		other.guarded = block
		other.moves.interrupt()
		other.buffer = ""
		stop_ticks = maxi(stop_ticks,int(event.stop))
		contact_feedback(event.point,event.surface,block,p.assist.hearth_face,2,event.get("arc",""))
	sample = teams[0].view
	if teams[0].health == 0 or teams[1].health == 0:
		var winner := 2 if teams[0].health == teams[1].health else int(teams[1].health > teams[0].health)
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
		var data: Dictionary = Study.STRIKES[event.weapon]
		hits.append({"owner":i,"block":event.result=="block","point":event.point,"data":data,"surface":data.surface,
			"arc":{"hatchet":"drop","scythe":"rise"}.get(event.weapon,""),"stop":3 if event.weapon=="daggers" else 5})
	if p.moves.strike_number() <= p.moves.last_hit: return
	var strike := Ground.rect(p.moves.frame().strike,p.assist.hearth_x,p.assist.hearth_face)
	for body in boxes_of(other):
		var overlap := strike.intersection(body)
		if overlap.has_area():
			var guarded := can_guard(other) and (low(other) or (high(other) and p.moves.move!="2K"))
			var move := p.moves.confirm_contact(guarded)
			hits.append({"owner":i,"data":move,"block":guarded,"point":overlap.get_center(),"stop":move.stop,
				"surface":"blunt" if p.moves.move in ["5K","2K"] else "cut"})
			return
	if other.view.vulnerable:
		var foot := Vector2(float(other.view.x),0)
		var scale := 1.0
		if other.view.plane == "rear":
			var projection := Study.return_projection(other.view,Vector2.ZERO,1.0,Vector2(0,Study.REAR_Y))
			foot = projection.at
			scale = projection.units
		var overlap := strike.intersection(Rect2(foot+Vector2(-22,-116)*scale,Vector2(44,105)*scale))
		if overlap.has_area():
			p.moves.confirm_contact(false)
			hits.append({"owner":i,"partner":true,"point":overlap.get_center()})

func _physics_process(_delta: float) -> void:
	if round_fade.phase != "clear":
		round_fade._process(1.0/60)
		return
	if not impact.is_empty():
		impact.screen_age += 1
		if impact.screen_age >= 19: impact.clear()
	if stop_ticks > 0:
		stop_ticks -= 1
		redraw_match()
		return
	age += 1
	match phase:
		"arrival":
			if age >= 75: start_fighting()
		"fight": fight_tick()
		"takeout","fall","victory":
			if phase != "takeout" or age%3 == 0:
				for i in 2:
					var p := teams[i]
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

func rack_label(p: MirrorFighter) -> String:
	var slots := PackedStringArray()
	for id: String in WEAPONS: slots.append("%s ×%d" % [id.capitalize(),p.view.stock[id]])
	return "    ".join(slots)

func update_hud() -> void:
	if bars.is_empty() or teams[0].view.is_empty(): return
	for i in 2: bars[i].value = teams[i].health
	inventory.text = rack_label(teams[0])
	rack_two.text = rack_label(teams[1])
	caption.text = ""
	hint.text = ""
	if phase == "arrival":
		caption.text = ArenaStage.area_name(area)
		hint.text = "Enter / A   Start scrum"
	elif phase == "fight":
		if age < 50: caption.text = MatchCeremony.round_call(score.next_number())
		hint.text = "P1   ← → ↓   K L I   1–4        P2   A D S   F G H   R T Y U        Back / down to guard"
	elif phase == "result":
		hint.text = "Scrums  %d – %d" % [score.wins[0],score.wins[1]]
		if score.finished(): hint.text += "      Match record  %d – %d       Enter   Rematch      Esc   Main menu" % [score.match_wins[0],score.match_wins[1]]

func redraw_match() -> void:
	queue_redraw()
	for layer in layers: layer.queue_redraw()

func framing() -> Dictionary:
	return ArenaStage.camera({"players":[{"x":teams[0].assist.hearth_x*100},{"x":teams[1].assist.hearth_x*100}]},size,reduced_motion,FRAME_HEIGHT)

func _draw() -> void:
	if teams[0].view.is_empty(): return
	var cam := framing()
	ArenaStage.draw(self,false,area,cam.center,cam.zoom)

func draw_team(canvas: Control,i: int,depth: int) -> void:
	var p := teams[i]
	var s := p.view
	var cam := framing()
	var units := size.x*float(cam.zoom)/1000
	var zero := Vector2(size.x*(.5-cam.center*cam.zoom),ArenaStage.floor_line(size))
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
				if s.plane=="rear": art.draw_retriever(s,zero,units,lane)
				for fx: Dictionary in s.smoke:
					if fx.plane!="seat": art.smoke_cel(fx,seat,zero,units,lane)
		CAPTAIN:
			if phase in ["fall","victory","result"] and score.last_winner!=i:
				var fall_key := mini(3,key(LOSS,age*2)) if phase=="fall" else 3
				if p.joined: fall_key = key(LOSS,VICTORY_TICKS if phase=="result" else age+19)
				art.result_actor("loss",fall_key,home,units,face,s.stock)
			elif phase in ["victory","result"]:
				var tick := VICTORY_TICKS if phase=="result" else age
				art.result_actor(celebration,key(CATCH if celebration=="catch" else TURN,tick),home,units,face,s.stock)
				if p.joined and celebration=="turn":
					var knee := zero + Vector2.RIGHT*(teams[1-i].assist.hearth_x-face*62)*units
					art.acting_cel("turn",4+key(CHECK,tick),knee,units,face)
			elif p.stun > 0 and not p.guarded:
				art.result_actor("loss",0,home,units,face,s.stock)
			elif s.cast and p.moves.move.is_empty() and p.moves.direction==0:
				art.hearth_actor(s,home,units,face)
			else: art.ground_actor(p.moves,s.stock,home,units,face)
		PARTNER:
			for prop: Dictionary in s.props:
				art.weapon(prop,zero+Vector2(lane.x*float(prop.rear_parallax),0),units,zero.y)
			if not p.joined:
				var at := zero+Vector2.RIGHT*float(s.x)*units
				var tell := hatchet_tell(s,p.assist,zero,units)
				CombatOverhead.draw_behind(canvas,tell,units)
				art.show_alloy(s,at,units)
				CombatOverhead.draw_front(canvas,tell,units)
				if not s.throw.is_empty(): art.weapon(s.throw,zero,units)
	art.canvas = self

func draw_overlay(canvas: Control) -> void:
	if not impact.is_empty():
		var cam := framing()
		var units := size.x*float(cam.zoom)/1000
		var zero := Vector2(size.x*(.5-cam.center*cam.zoom),ArenaStage.floor_line(size))
		var spec := CombatImpacts.drawing(impact)
		if not spec.is_empty(): CombatImpacts.draw_sprite(canvas,spec,zero+Vector2(impact.point)*units,units,spec.facing)
	if phase == "takeout" or phase == "result":
		var word := "Takeout!" if phase == "takeout" else ("Draw" if score.last_winner==2 else "P%d Hearth wins!" % (score.last_winner+1))
		CombatTypography.word(canvas,word,size*Vector2(.5,.30),78,size.x*.8,CombatTypography.PAPER,1,-.055,5)
