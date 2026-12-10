extends SceneTree

const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Study := Bout.Study
const Rack := Study.Rack
const I := Study.Instruction
const Ground := Bout.Ground
const COST := Bout.Personal.SUPER_COST
var failures := 0
var data: Dictionary

func _initialize() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr(why)

func key(b: Bout, code: Key, pressed := true, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	e.echo = echo
	b._input(e)

func pad(b: Bout, device: int, code: int, pressed := true) -> void:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = code
	e.pressed = pressed
	b._input(e)

func cast(b: Bout, side: int, player: int) -> void:
	var down := KEY_DOWN if player == 0 else KEY_S
	var back := (KEY_LEFT if side > 0 else KEY_RIGHT) if player == 0 else (KEY_A if side > 0 else KEY_D)
	for i in 2:
		key(b,down)
		key(b,back)
		key(b,down,false)
		if i == 0: key(b,back,false)
	key(b,KEY_I if player == 0 else KEY_H)
	key(b,back,false)

func step(b: Bout, ticks := 1) -> void:
	for j in ticks: b._physics_process(1.0/60)

func deploy(sim: Study, p: Rack.Piece, x: int) -> void:
	var item := sim.rack.issue(p.kind)
	check(item==p and sim.rack.catch_weapon(p),"Test deploys a genuine rack piece")
	sim.rack.discard(p,sim.field_id,Vector2(x,-10),Vector2(x,0),1,1)
	sim.rack.step()

func simulate(program: Array, results: Array, outside := 0) -> void:
	var sim := Study.new(data)
	var view := sim.next_frame()
	for i in outside: deploy(sim,sim.rack.pieces[i],210+i*55)
	var identities := sim.rack.pieces.duplicate()
	var deployed := sim.rack.pieces.slice(0,outside)
	var before := {}
	for kind: String in Bout.WEAPONS: before[kind] = sim.rack.stock(kind)
	sim.instruction.begin(sim,view)
	for id: String in program: check(sim.instruction.enter(id),"Accept "+id)
	if program.size()==4: check(not sim.instruction.enter("hatchet"),"Fifth call rejected")
	sim.instruction.launch(sim,view)
	for kind: String in Bout.WEAPONS:
		var capacity := Rack.LOADOUT.count(StringName(kind))
		var retained := mini(before[kind],maxi(capacity-program.count(kind),0))
		check(view.stock[kind]==retained and sim.rack.stock(kind)==retained,"Only required copies leave at release: "+str([kind,program,outside]))
	var last_recovery := -1
	var spacing_checks := 0
	var caught := {}
	var slots: Array = []
	var contacts: Array = []
	var delivery: Array = []
	var prev: Dictionary = view.stock.duplicate()
	var finish := 0
	var end_kind := ""
	var contact_tip := Vector2.ZERO
	var contact_grip := Vector2.ZERO
	var crossed := false
	var from_side := 0
	var to_side := 0
	var hurt: Array[Rect2] = [Rect2(0,-215,1000,220)]
	for t in 1700:
		var i := sim.instruction.index
		var result: String = results[i] if i<results.size() else "whiff"
		var boxes: Array[Rect2] = []
		if result!="whiff": boxes.assign(hurt)
		view=sim.next_frame(boxes,result=="block",false)
		if sim.instruction.state=="relay":
			if sim.clock-1==sim.instruction.since:
				last_recovery=sim.clock-1
			else:
				check(view.attack.is_empty() and view.strike.is_empty(),"No active weapon during the programmed gap")
		if sim.instruction.state=="strike" and sim.clock-1==sim.strike_start:
			if last_recovery>=0:
				spacing_checks+=1
				check(sim.strike_start-last_recovery-1==18,"Exactly 18 clear frames after recovery")
				last_recovery=-1
			slots.append(String(sim.active.kind))
			caught[sim.active]=true
			check(view.intercept.is_empty() and view.throw.is_empty() and view.frame.index==0,"Flying steel hands straight off to the first held catch drawing")
		for piece in sim.rack.pieces:
			if not deployed.has(piece) and not caught.has(piece):
				check(piece.state in [Rack.State.STOCKED,Rack.State.PACKED],"Unswung weapons never create a floor pickup")
		if not view.throw.is_empty():
			check(view.throw.id==program[i],"Only the next selected weapon can leave the satchel")
		if not view.strike.is_empty():
			if view.strike.get("finisher",false):
				finish+=1
				end_kind=view.strike.weapon
			else: contacts.append([view.strike.slot,view.strike.result])
		if not view.vault.is_empty():
			if from_side==0: from_side=signf(float(view.vault.at.x)-sim.foe_x)
			to_side=signf(float(view.vault.at.x)-sim.foe_x)
			if from_side*to_side < 0: crossed=true
			check(view.vault.steel.id==program.back(),"Vault carries the last physical weapon")
			if view.vault.age==I.DRIVE:
				contact_tip=view.vault.steel.point
				contact_grip=view.vault.grip
			if view.vault.age==I.DRIVE+1:
				check(contact_tip.is_equal_approx(view.vault.steel.point) and contact_grip.is_equal_approx(view.vault.grip),"Clean post-smear cel holds the contact endpoints")
		for kind: String in Bout.WEAPONS:
			if int(view.stock[kind])>int(prev.get(kind,0)):
				delivery.append(kind)
				if kind=="daggers": check(view.stock[kind]==2,"Both Daggers return together")
		prev=view.stock.duplicate()
		if t>40 and sim.phase=="perch": break
	var expected: Array = []
	for i in results.size():
		if results[i]!="whiff": expected.append([i,results[i]])
	var expect_finish: bool = not results.is_empty() and results.back()=="hit"
	check(slots==program and spacing_checks==maxi(0,program.size()-1),"Program order and number of gaps "+str([program,slots]))
	for kind: String in Bout.WEAPONS:
		var used:=0
		for piece: Rack.Piece in caught:
			if String(piece.kind)==kind: used+=1
		check(used==mini(program.count(kind),Rack.LOADOUT.count(StringName(kind))),"Reuse physical pieces: "+str([kind,used,program]))

	check(contacts==expected,"Only true contacts resolve "+str([program,contacts,expected]))
	check(finish==int(expect_finish) and crossed==expect_finish and (not expect_finish or end_kind==program.back()),"Final hit alone starts one vault "+str([program,results,finish,crossed]))
	var order: Array = []
	for id: String in program:
		if not order.has(id): order.append(id)
	for j in range(outside-1,-1,-1):
		var kind:=String(Rack.LOADOUT[j])
		if not order.has(kind): order.append(kind)
	check(delivery==order,"Only spent and previously deployed weapons return, in order "+str([program,delivery,order]))

	check(sim.phase=="perch" and sim.rack.pieces==identities and sim.rack.delivery_order.is_empty(),"Every physical piece home, normal priority restored")

func gates_and_interrupt(b: Bout) -> void:
	for phase in ["perch","choose","approach","pickup","pull","return","offer","reseat","action","withdraw","knockdown","super","instruction"]:
		b.reset_round(false)
		b.calls.phase=phase
		b.ground.body.meter=COST
		var ok: bool=phase in ["perch","choose","approach","pickup","pull","return","offer","reseat"]
		check(b.begin_move(b.ground,b.calls,b.sample,Ground.INSTRUCTION,0)==ok,"Alloy eligibility "+phase)
		check(b.ground.body.meter==(0 if ok else COST),"Meter charged only on acceptance "+phase)
	for state in ["bag","strike","vault"]:
		b.reset_round(false)
		var sim:=b.calls
		var v:=b.sample
		sim.instruction.begin(sim,v)
		sim.instruction.enter("broadsword")
		sim.instruction.launch(sim,v)
		var hurt: Array[Rect2] = [Rect2(0,-250,1000,260)]
		for t in 220:
			if sim.instruction.state==state: break
			v=sim.next_frame(hurt)
		check(sim.instruction.state==state,"Reached interrupt "+state)
		if state=="strike":
			check(sim.confirm_opponent_hit(v) and sim.phase=="knockdown","Windup punish cancels Instruction")
		b.ground.body.meter=COST
		check(b.begin_move(b.ground,sim,v,Ground.SUPER,0),"Skewered! always recalls Alloy during "+state)
		check(sim.instruction.state.is_empty() and sim.rack.stock("broadsword")==int(state=="bag"),"Only a caught Broadsword needs collecting after recall")
		check(sim.rack.stock("daggers")==2 and sim.rack.stock("scythe")==1 and sim.rack.stock("hatchet")==1,"Uncalled weapons stay in the pack on recall")
	b.reset_round(false)
	cast(b,1,0)
	check(b.flash_left==0 and b.calls.phase=="perch","Insufficient meter leaves the rack untouched")
	b.ground.body.meter=COST
	cast(b,1,0)
	check(b.flash_left==I.FREEZE,"CPU button route")
	key(b,KEY_4)
	key(b,KEY_4,true,true)
	key(b,KEY_4)
	key(b,KEY_4,false)
	key(b,KEY_4)
	pad(b,0,JOY_BUTTON_Y)
	pad(b,0,JOY_BUTTON_Y,false)
	check(b.calls.instruction.program==["broadsword","broadsword","scythe"],"Keyboard and pad edges filter holds and echo")
	var clock:=b.calls.clock
	step(b,I.FREEZE-1)
	check(b.flash_left==1 and b.calls.clock==clock and b.calls.rack.stock("daggers")==2,"Both simulation and inventory wait for last freeze tick")
	step(b)
	check(b.flash_left==0 and b.calls.rack.stock("daggers")==2 and b.calls.rack.stock("hatchet")==1 and b.calls.rack.stock("scythe")==0 and b.calls.rack.stock("broadsword")==0 and b.ground.move.is_empty(),"Exact release frame is actionable")
	key(b,KEY_J)
	check(b.ground.move=="5P","Hearth can immediately attack")
	b.reset_round(false)
	check(not b.programming and b.calls.instruction.state.is_empty() and b.calls.rack.stock("daggers")==2,"Reset clears input and recovers stock")

func interrupt_between_slots(b: Bout) -> void:
	for interruption in ["punish","skewered","takeout"]:
		b.reset_round(false)
		var sim := b.calls
		deploy(sim,sim.rack.pieces[0],426)
		deploy(sim,sim.rack.pieces[2],555)
		var view := sim.next_frame()
		sim.instruction.begin(sim,view)
		for kind: String in ["daggers","broadsword","daggers","hatchet"]: sim.instruction.enter(kind)
		sim.instruction.launch(sim,view)
		var hurt: Array[Rect2] = [Rect2(0,-250,1000,260)]
		var caught := false
		for t in 200:
			view=sim.next_frame(hurt,true)
			if sim.instruction.state=="strike" and sim.instruction.index==0 and sim.clock-1==sim.strike_start:
				caught=sim.active==sim.rack.pieces[0]
			if sim.instruction.state=="relay" and view.intercept=="broadsword": break
		check(caught and sim.instruction.index==1 and not view.throw.is_empty(),"Field dagger reused; fresh sword in flight before second catch")
		match interruption:
			"punish": check(sim.confirm_opponent_hit(view),"Punish Alloy before he spends the sword")
			"skewered":
				b.ground.body.meter=COST
				check(b.begin_move(b.ground,sim,view,Ground.SUPER,0),"Recall Alloy in the gap")
			"takeout": sim.instruction.round_ended(sim,view)
		check(sim.instruction.state.is_empty() and view.throw.is_empty() and view.instruction_bag.is_empty(),"Clear cancelled program and flight "+interruption)
		check(sim.rack.stock("daggers")==1 and sim.rack.stock("scythe")==0,"Prior field obligations remain "+interruption)
		check(view.stock.broadsword==1 and view.stock.hatchet==1 and view.stock.daggers==1,"Uncaught packed weapons immediately available "+interruption)
		check(sim.rack.delivery_order==["daggers"],"Only executed calls set return priority "+interruption)
		var count:=0
		for p in sim.rack.pieces:
			if p.state in [Rack.State.FALLING,Rack.State.PLANTED]: count+=1
		check(count==2,"Only the used dagger and pre-existing scythe need pickup "+interruption)

func interrupt_a_delivery(b: Bout) -> void:
	b.reset_round(false)
	var sim := b.calls
	var view := b.sample
	check(sim.use_this("hatchet",sim.foe_x,"hit"),"Open with a real Use This!")
	for t in 450:
		view=sim.next_frame()
		if sim.phase=="return" and view.carried=="hatchet": break
	check(sim.phase=="return" and sim.rack.stock("hatchet")==0,"Alloy genuinely carrying an absent Hatchet")
	b.ground.body.meter=COST
	check(b.begin_move(b.ground,sim,view,Ground.INSTRUCTION,0),"Returning Alloy can accept Instruction")
	check(sim.rack.pieces[3].state==Rack.State.FALLING,"Carried hatchet dropped at its hand, stock still absent")
	for i in 4: sim.instruction.enter("hatchet")
	step(b,I.FREEZE)
	var cuts:=0
	var last_clock:=-1
	for t in 650:
		view=sim.next_frame()
		if sim.instruction.state=="strike" and sim.clock-1==sim.strike_start:
			check(sim.active==sim.rack.pieces[3],"Repeated Hatchet is the previously carried piece")
			cuts+=1
			last_clock=sim.clock
		if cuts==4 and sim.clock>last_clock+65: break
	check(cuts==4 and sim.instruction.state.is_empty(),"Four whiffs finish and begin retrieval")
	b.ground.body.meter=COST
	check(b.begin_move(b.ground,sim,view,Ground.INSTRUCTION,0),"Another program may start during Hatchet retrieval")
	b.reset_round(false)

func cancel_rules(b: Bout) -> void:
	for guarded in [false,true]:
		for source: String in ["5P","5Hs",Ground.ENDER]:
			b.reset_round(false)
			b.ground.body.meter=COST
			b.ground.start(source)
			for t in int(Ground.MOVES[source].startup): b.ground.advance_attack()
			b.ground.confirm_contact(guarded)
			var allowed: bool=not guarded or source=="5P"
			check(b.begin_move(b.ground,b.calls,b.sample,Ground.INSTRUCTION,0)==allowed,"Independent meter-cancel route "+str([source,guarded]))
	b.reset_round(false)
	b.ground.body.meter=COST
	b.ground.body.jump(0)
	check(not b.begin_move(b.ground,b.calls,b.sample,Ground.INSTRUCTION,0),"Grounded super only")
	b.reset_round(false)
	b.ground.body.meter=COST
	b.stop_ticks=3
	cast(b,1,0)
	check(b.flash_left==0 and b.buffered==Ground.INSTRUCTION,"Queue super during hitstop")
	step(b,4)
	check(b.flash_left==I.FREEZE and b.ground.body.meter==0,"Buffered super starts once")
	b.reset_round(false)

func mirror(m: Mirror) -> void:
	for player in 2:
		m.reset_round(false)
		m.age=60
		var p:=m.teams[player]
		var other:=m.teams[1-player]
		p.moves.body.meter=COST
		var face:=p.assist.hearth_face
		cast(m,face,player)
		check(m.flash_owner==player and m.flash_left==I.FREEZE,"Facing-relative mirror super motion")
		key(m,KEY_3 if player==1 else KEY_Y)
		m.pads.assign([3,9])
		pad(m,m.pads[1-player],JOY_BUTTON_LEFT_SHOULDER)
		for i in 4:
			pad(m,m.pads[player],JOY_BUTTON_RIGHT_SHOULDER)
			pad(m,m.pads[player],JOY_BUTTON_RIGHT_SHOULDER,false)
		check(p.assist.instruction.program==["broadsword","broadsword","broadsword","broadsword"] and other.assist.instruction.program.is_empty(),"Only the caster programs their Alloy")
		step(m,I.FREEZE)
		var initial:=p.assist.hearth_x
		var towards:=KEY_RIGHT if player==0 else KEY_A
		key(m,towards)
		step(m,9)
		key(m,towards,false)
		check((p.assist.hearth_x-initial)*face>10,"Walk as bag flies")
		var jump:=false
		var down:=false
		for t in 420:
			step(m)
			if p.assist.instruction.state=="vault" and not jump:
				key(m,KEY_UP if player==0 else KEY_W)
				jump=p.moves.body.air_tick>=0
			if other.moves.body.down_left>0: down=true
		check(jump and down and other.health==430 and p.moves.body.meter==0,"Four real 10-damage swings, 17-damage dive, free Hearth during vault "+str([player,jump,down,other.health]))
		check(other.assist.rack.stock("daggers")==2,"Opponent inventory independent")

func defend_between_swings(m: Mirror) -> void:
	m.reset_round(false)
	var attacker:=m.teams[0]
	var defender:=m.teams[1]
	attacker.moves.body.meter=COST
	cast(m,1,0)
	for i in 2:
		key(m,KEY_4)
		key(m,KEY_4,false)
	step(m,I.FREEZE)
	key(m,KEY_S)
	var blocked:=false
	for t in 160:
		step(m)
		blocked = blocked or attacker.view.strike.get("result","")=="block"
		if attacker.assist.instruction.state=="relay" and defender.stun==0: break
	check(blocked and attacker.assist.instruction.state=="relay" and defender.stun==0,"The blocked defender has an actionable gap")
	key(m,KEY_S,false)
	key(m,KEY_W)
	check(defender.moves.body.air_tick==0,"Jump starts between Alloy's strikes")
	var saw_second := false
	for t in 160:
		step(m)
		if attacker.assist.instruction.state=="strike" and attacker.assist.instruction.index==1: saw_second=true
		if attacker.assist.instruction.state.is_empty(): break
	check(saw_second and defender.health==1000,"Real jump avoids the next Broadsword")
	check(attacker.assist.rack.stock("daggers")==2 and attacker.assist.rack.stock("hatchet")==1 and attacker.assist.rack.stock("scythe")==1,"Four available unused pieces on the attacker's rack")

func overlapping_programs(m: Mirror) -> void:
	m.reset_round(false)
	for p in m.teams: p.moves.body.meter=COST
	cast(m,1,0)
	key(m,KEY_1)
	key(m,KEY_1,false)
	step(m,I.FREEZE+9)
	var first:=m.teams[0]
	var second:=m.teams[1]
	var frozen:=first.assist.clock
	cast(m,-1,1)
	key(m,KEY_U)
	key(m,KEY_U,false)
	step(m,I.FREEZE)
	check(first.assist.clock==frozen and first.assist.instruction.state=="bag" and second.assist.instruction.state=="bag","Second player's freeze suspends the first live program")
	check(first.assist.instruction.program==["daggers"] and second.assist.instruction.program==["broadsword"],"Simultaneous programs retain separate inputs")
	step(m,60)
	check(first.assist.clock>frozen and first.assist.rack.stock("daggers")==1 and first.assist.rack.stock("broadsword")==1 and second.assist.rack.stock("daggers")==2 and second.assist.rack.stock("broadsword")==0,"Both bags and partner clocks resume independently")

func run() -> void:
	var b:=Bout.new()
	b.effects_gain=0
	root.add_child(b)
	b.set_physics_process(false)
	data=b.art.data
	simulate([],[])
	simulate([],[],3)
	simulate(["broadsword","broadsword","broadsword","broadsword"],["block","block","block","block"])
	simulate(["daggers"],["hit"])
	simulate(["daggers","daggers","daggers","daggers"],["hit","block","whiff","hit"],1)
	simulate(["broadsword"],["hit"],5)
	simulate(["daggers","hatchet"],["hit","block"],3)
	simulate(["scythe","daggers","broadsword"],["block","hit","whiff"])
	simulate(["hatchet","daggers","broadsword","scythe"],["whiff","block","whiff","hit"],2)
	for weapon: String in Bout.WEAPONS:
		simulate([weapon,weapon,weapon,weapon],["hit","block","whiff","hit"],5)
	gates_and_interrupt(b)
	interrupt_a_delivery(b)
	interrupt_between_slots(b)
	cancel_rules(b)
	b.free()
	var m:=Mirror.new()
	m.effects_gain=0
	root.add_child(m)
	m.set_physics_process(false)
	mirror(m)
	defend_between_swings(m)
	overlapping_programs(m)
	m.free()
	await process_frame
	print("Hearth Instruction: %d failures" % failures)
	quit(int(failures>0))
