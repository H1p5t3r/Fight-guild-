extends SceneTree

const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Ground := preload("res://scripts/hearth_ground.gd")
const Personal := Ground.Personal
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, detail: String) -> void:
	if not ok:
		printerr(detail)
		failures += 1

func press(scene: Control, code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	scene._input(e)

func step(bout: Bout, n := 1) -> void:
	for i in n: bout._physics_process(1.0/60)

func command(bout: Bout, side: int, owner: int, twice := false) -> void:
	var forward := (KEY_RIGHT if side>0 else KEY_LEFT) if owner==0 else (KEY_D if side>0 else KEY_A)
	var down := KEY_DOWN if owner==0 else KEY_S
	for i in (2 if twice else 1):
		press(bout,down)
		press(bout,forward)
		press(bout,down,false)
		if twice and i==0: press(bout,forward,false)
	press(bout,KEY_L if owner==0 else KEY_G)
	press(bout,forward,false)

func cpu_ender(b: Bout, face: int, gap: int) -> void:
	b.reset_round(false,face)
	b.calls.foe_x = b.calls.hearth_x+gap*face
	b.attack_age = 0
	press(b,KEY_L)
	step(b,20)
	check(b.ground.confirmed,"Far Slash hit before the ender at "+str(gap))
	command(b,face,0)
	for t in 55:
		if b.normal_stun <= 1 and b.stop_ticks == 0: b.attack_age=65
		step(b)
		if b.rival_body.down_left > 0: break
	check(b.rival_body.down_left==66 and b.rival_hp==710,"True f.S → 236S at "+str([face,gap,b.rival_hp,b.ground.move,b.ground.tick]))
	if b.rival_body.down_left == 0: return
	var x := b.calls.foe_x
	step(b,6+17)
	check(b.rival_body.fall_pose()==3 and (b.calls.foe_x-x)*face>28,"Anvil lands and skids away")
	b.call_weapon("daggers")
	var remaining := b.rival_body.down_left
	step(b,remaining-1)
	check(b.rival_hp==710 and b.rival_body.down_left==1,"No OTG damage or early wake")
	step(b)
	check(b.rival_body.down_left==0,"Hard knockdown expires on its specified frame")

func partner_ender(b: Bout, face: int) -> void:
	b.reset_round(false,face)
	b.calls.foe_x=b.calls.hearth_x+205*face
	b.attack_age=0
	press(b,KEY_L)
	var count:=0
	var pickup:=false
	for t in 250:
		var hp:=b.rival_hp
		var held:=b.normal_stun
		if count and held<=1 and not b.stop_ticks: b.attack_age=65
		step(b)
		if b.rival_hp<hp:
			if count: check(held>1,"No gap in the partner-confirm ender")
			count+=1
			match count:
				1: press(b,KEY_1)
				2: press(b,KEY_4)
				4: command(b,face,0)
				5: break
		if count==3 and not pickup and b.calls.clock-b.calls.contact_at>=10:
			press(b,KEY_L)
			pickup=true
	check(count==5 and b.rival_hp==170 and b.rival_body.down_left==66,"Daggers and Broadsword return to Far Slash and Long Measure")

func mirror_reset(m: Mirror, gap: float, face: int) -> void:
	m.reset_round(false,face)
	var a := m.teams[0].assist
	var b := m.teams[1].assist
	a.hearth_x=500-face*gap*.5
	b.hearth_x=500+face*gap*.5
	a.foe_x=b.hearth_x
	b.foe_x=a.hearth_x

func mirror_punish(m: Mirror, face: int) -> void:
	mirror_reset(m,160,face)
	var p:=m.teams[0]
	var d:=m.teams[1]
	press(m,KEY_D if face>0 else KEY_A)
	command(m,face,0)
	step(m,22)
	check(p.moves.confirmed and p.moves.last_hit_blocked and d.health==1000,"Advancing slash blocks high")
	press(m,KEY_D if face>0 else KEY_A,false)
	var frozen:=m.stop_ticks
	step(m,frozen)
	var free:=0
	var counter_frame:=0
	while not p.moves.recovery_complete() and free<80:
		if not d.stun and not counter_frame: counter_frame=free
		step(m)
		free+=1
	check(free-counter_frame==24,"Measured 236S first-active disadvantage: "+str([free,counter_frame]))
	mirror_reset(m,160,face)
	d.held.guard=true
	command(m,face,0)
	step(m,22)
	step(m,m.stop_ticks+13)
	d.held.guard=false
	press(m,KEY_1)
	press(m,KEY_V)
	step(m,8)
	check(p.health==970 and d.health==1000 and p.assist.rack.stock("daggers")==2,"Defender punishes through attempted Alloy call")
	mirror_reset(m,445,face)
	var before:=p.assist.hearth_x
	command(m,face,0)
	step(m,24)
	check(not p.moves.confirmed and absf(p.assist.hearth_x-before)==74,"Whiff travels its full 74 units")
	for i in 34:
		press(m,KEY_2)
		press(m,KEY_J)
		step(m)
	check(p.moves.move==Ground.ENDER and p.assist.rack.stock("scythe")==1,"Whiff has a real recovery lock")

	mirror_reset(m,297,face)
	command(m,face,0)
	step(m,24)
	check(not p.moves.confirmed,"Far defender clears the blade")
	press(m,KEY_G)
	step(m,20)
	check(p.health==890 and d.moves.confirmed,"Far Slash punishes the whiff before recovery")

func attacks(m: Mirror) -> void:
	for row in [["5P",KEY_J,82,false],["2P",KEY_J,82,true],["2S",KEY_L,171,true],["2Hs",KEY_I,146,true]]:
		mirror_reset(m,row[2],1)
		if row[3]: press(m,KEY_DOWN)
		press(m,row[1])
		var p:=m.teams[0]
		var data:Dictionary=Ground.MOVES[row[0]]
		step(m,data.startup-1)
		check(p.moves.move==row[0] and m.teams[1].health==1000,str(row[0])+" starts on its declared button")
		step(m)
		check(m.teams[1].health==1000-int(data.damage)*10,str(row[0])+" hits on first active frame")
		var frame:=p.moves.frame()
		step(m,m.stop_ticks+1)
		check(frame==p.moves.frame(),str(row[0])+" clean contact holds the striking endpoint")
	for face in [-1,1]:
		mirror_reset(m,85,face)
		press(m,KEY_DOWN)
		press(m,KEY_L)
		step(m,25)
		check(m.teams[1].health==1000,"Sweep shaft gap")
		mirror_reset(m,172,face)
		press(m,KEY_D if face>0 else KEY_A)
		press(m,KEY_DOWN)
		press(m,KEY_L)
		step(m,19)
		check(m.teams[1].moves.body.down_left==52,"Standing guard loses to the sweep")

func super_case(m: Mirror, owner: int, side: int, outcome: String) -> void:
	mirror_reset(m,95,side if owner==0 else -side)
	var p:=m.teams[owner]
	var foe:=m.teams[1-owner]
	if outcome=="miss_meter":
		command(m,side,owner,true)
		check(p.moves.move.is_empty() and p.assist.phase=="perch","Insufficient meter never steals Alloy")
		return
	p.moves.body.meter=Personal.SUPER_COST
	# A genuine punish leaves this physical weapon in the field with Alloy down.
	if outcome=="recall":
		m.issue(p,"hatchet")
		for i in 40:
			step(m)
			if p.view.vulnerable: break
		check(p.assist.confirm_opponent_hit(p.view) and p.assist.phase=="knockdown","Set up a real Alloy punish")
	if outcome=="outbound": m.issue(p,"broadsword")
	if outcome in ["held","carrying"]:
		m.issue(p,"hatchet")
		for i in 420:
			step(m)
			if outcome=="held" and p.assist.active != null: break
			if outcome=="carrying" and p.assist.phase=="return": break
		check(p.assist.active != null if outcome=="held" else p.assist.phase=="return","Set up a held or carried weapon")
	var previous_health := foe.health
	if outcome!="ground":
		press(m,KEY_W if owner==0 else KEY_UP)
		step(m,5)
	if outcome=="guard":
		if owner==0: press(m,KEY_D if side>0 else KEY_A)
		else: press(m,KEY_RIGHT if side>0 else KEY_LEFT)
	if outcome=="lethal": foe.health=30
	var meter_before := p.moves.body.meter
	command(m,side,owner,true)
	check(p.moves.move==Ground.SUPER and p.assist.phase=="super" and p.moves.body.meter==meter_before-Personal.SUPER_COST,"Super starts and pays once: "+outcome)
	var air:=foe.moves.body.y
	step(m,SuperFreeze.DEFAULT_TICKS)
	check(foe.moves.body.y==air and p.moves.tick==0,"Super freeze holds both clocks")
	step(m,Ground.MOVES[Ground.SUPER].startup)
	if outcome in ["ground","guard"]:
		check(m.sequence.owner<0 and foe.health==1000,"Ground miss or air block cannot start the capture: "+outcome)
		step(m,68)
		check(p.assist.phase!="super","Alloy returns after an unsuccessful stab")
		return
	check(m.sequence.owner==owner,"Stab catches the airborne opponent: "+outcome)
	if m.sequence.owner<0: return
	var fixed:=m.sequence.pin
	var beats:Array[int]=[]
	var previous:=m.sequence.tick
	for t in 210:
		step(m)
		if m.sequence.tick != previous:
			previous=m.sequence.tick
			if m.sequence.tick < m.Capture.HANDOFF: check(m.sequence.victim_point()==fixed,"The skewer pins one world point")
			if m.Capture.STRIKES.has(previous): beats.append(previous)
			if previous < m.Capture.SLAM:
				for edge: Array in m.sequence.outline:
					var offset:=Vector2(-m.sequence.side*edge[0],edge[1]).rotated(m.sequence.rotation())
					check(m.sequence.victim_point().y+offset.y < 1,"Rotating victim stays above the pitch")
		if outcome=="lethal" and previous<86: check(m.phase=="fight" and foe.health>0,"Lethal capture waits for drop")
		if m.sequence.owner<0: break
	check(beats==[18,32,46,86],"Three Alloy attacks and one drop resolve once: "+str(beats))
	if outcome=="lethal":
		check(m.phase=="takeout" and foe.health==0 and m.show_final_drop(),"Final slam starts the result sequence")
		step(m,35)
		check(m.show_final_drop() and p.moves.move.is_empty(),"Hold the landing through Takeout slow motion")
		step(m)
		check(not m.show_final_drop() and p.assist.phase!="super","Alloy clears the pitch after the hold")
	else:
		check(foe.health==previous_health-420 and foe.moves.body.down_left>0 and p.assist.phase!="super","42 damage ends in hard knockdown")
	if outcome in ["recall","outbound","held","carrying"]:
		var weapon: String="broadsword" if outcome=="outbound" else "hatchet"
		check(p.assist.rack.stock(weapon)==0,"Recall cannot duplicate a weapon")
		for i in 650:
			step(m)
			if p.assist.rack.stock(weapon)==1: break
		check(p.assist.rack.stock(weapon)==1,"Alloy retrieves the actual interrupted weapon")

func pad_button(m: Mirror, device: int, code: JoyButton, pressed: bool) -> void:
	var e:=InputEventJoypadButton.new()
	e.device=device
	e.button_index=code
	e.pressed=pressed
	m._input(e)

func pad_routes(m: Mirror) -> void:
	m.pads.assign([15,19])
	for i in 2:
		var device:=m.pads[i]
		mirror_reset(m,100,1)
		var p:=m.teams[i]
		p.moves.body.meter=Personal.SUPER_COST
		pad_button(m,device,JOY_BUTTON_DPAD_DOWN,true)
		pad_button(m,device,JOY_BUTTON_B,true)
		check(p.moves.move=="2P","Pad B crouch check belongs to the assigned player")
		p.moves.interrupt()
		pad_button(m,device,JOY_BUTTON_B,false)
		pad_button(m,device,JOY_BUTTON_DPAD_DOWN,false)
		p.moves.body.clear_input()
		var forward:=JOY_BUTTON_DPAD_RIGHT if i==0 else JOY_BUTTON_DPAD_LEFT
		for j in 2:
			pad_button(m,device,JOY_BUTTON_DPAD_DOWN,true)
			pad_button(m,device,forward,true)
			pad_button(m,device,JOY_BUTTON_DPAD_DOWN,false)
			if not j: pad_button(m,device,forward,false)
		var trigger:=InputEventJoypadMotion.new()
		trigger.device=device
		trigger.axis=JOY_AXIS_TRIGGER_LEFT
		trigger.axis_value=.9
		m._input(trigger)
		check(p.moves.move==Ground.SUPER and not m.teams[1-i].moves.move,"Oriented double quarter-circle on the assigned pad")

func run() -> void:
	var b:=Bout.new()
	b.effects_gain=0
	root.add_child(b)
	b.set_physics_process(false)
	for face in [-1,1]:
		for gap in [170,205,232]: cpu_ender(b,face,gap)
		partner_ender(b,face)
		b.reset_round(false,face)
		b.calls.foe_x=b.calls.hearth_x+95*face
		b.ground.body.meter=Personal.SUPER_COST
		b.rival_body.jump(0)
		step(b,5)
		command(b,face,0,true)
		step(b,SuperFreeze.DEFAULT_TICKS+12)
		check(b.sequence.owner==0,"CPU mode confirms the airborne Anvil")
		step(b,145)
		check(b.rival_hp==580 and b.rival_body.down_left>0,"CPU super ends in a real knockdown")
	b.free()
	var m:=Mirror.new()
	m.effects_gain=0
	root.add_child(m)
	m.set_physics_process(false)
	attacks(m)
	pad_routes(m)
	for face in [-1,1]: mirror_punish(m,face)
	for outcome in ["miss_meter","ground","guard","recall","outbound","held","carrying","lethal"]:
		for owner in 2: super_case(m,owner,-1 if owner else 1,outcome)
	m.free()
	await process_frame
	print("Hearth personal kit: %d failures"%failures)
	quit(int(failures>0))
