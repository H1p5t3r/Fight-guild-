extends SceneTree

const Bout := preload("res://scripts/hearth_bout.gd")
const Mirror := preload("res://scripts/hearth_mirror_bout.gd")
const Ground := Bout.Ground
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(value: bool, note: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr(note)

func key(b: Bout, code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	b._input(e)

func step(b: Bout, n := 1) -> void:
	for t in n: b._physics_process(1.0/60)

func set_pair(b: Bout, i: int, x: float, face: int, gap: float) -> void:
	b.reset_round(true,face if i == 0 else -face)
	b.start_fighting()
	b.def_place(i,x,x+gap*face,face)

func arrow(i: int, sign_x: int) -> Key:
	if i == 0: return KEY_RIGHT if sign_x > 0 else KEY_LEFT
	return KEY_D if sign_x > 0 else KEY_A

func chord(b: Bout, i: int, side: int, reverse_order := false) -> void:
	var p := KEY_J if i == 0 else KEY_V
	var k := KEY_K if i == 0 else KEY_F
	key(b,arrow(i,side))
	key(b,k if reverse_order else p)
	key(b,p if reverse_order else k)
	key(b,p,false)
	key(b,k,false)
	key(b,arrow(i,side),false)

func test_throw(b: Bout, i: int, start: float, face: int, back: bool) -> void:
	set_pair(b,i,start,face,86)
	var end_side := -face if back else face
	chord(b,i,end_side,back)
	step(b)
	check(b.defense.owner < 0 and b.defense.fighters[i].throw_age == 1,"Throw startup")
	step(b)
	check(b.defense.owner == i and b.lamps.locked,"Capture locks Burst for both")
	key(b,KEY_N if i == 0 else KEY_B)
	step(b,159)
	check(b.def_hp(1-i) == 1000 and b.defense.owner == i and b.defense.tick == 159,"Both bodies remain captured through frame 159")
	step(b)
	check(b.defense.owner < 0 and b.def_hp(1-i) == 910 and b.def_body(1-i).down_left == 42,"One 9-damage release into knockdown")
	check(is_equal_approx((b.def_x(1-i)-b.def_x(i))*end_side,340),"Exact throw gap at "+str(start))
	check(b.def_x(i) >= 60 and b.def_x(i) <= 940 and b.def_x(1-i) >= 60 and b.def_x(1-i) <= 940,"Both fighters on pitch")
	check(b.defense.fighters[i].charge == CombatModel.BURST_MAX,"Red-X input spent no meter")

func test_tech(m: Mirror) -> void:
	for late: bool in [false,true]:
		set_pair(m,0,450,1,86)
		chord(m,0,1)
		step(m,2+(6 if late else 5))
		chord(m,1,1)
		step(m)
		check((m.defense.owner == 0) == late,"Six-frame throw tech window")
		if not late:
			check(m.def_hp(1) == 1000 and not m.lamps.locked,"Tech clears lock without damage")
			check(m.def_assist(0).available_for_throw() and not m.defense.motion.joined,"A tech never recruits Alloy")
	set_pair(m,0,420,1,200)
	chord(m,0,1)
	step(m,5)
	check(m.defense.owner < 0 and m.defense.fighters[0].recovery > 0 and m.def_hp(1)==1000,"Whiffed throw is punishable")
	check(m.def_assist(0).available_for_throw() and not m.defense.motion.joined,"Alloy stays seated on a whiff")
	set_pair(m,0,420,1,86)
	key(m,KEY_W)
	chord(m,0,1)
	step(m,5)
	check(m.defense.owner < 0,"Prejump escapes the ground throw")
	set_pair(m,0,420,1,86)
	m.teams[1].stun = 5
	m.teams[1].guarded = true
	chord(m,0,1)
	step(m,5)
	check(m.defense.owner < 0,"Throw cannot grab through blockstun")

func tandem(b: Bout, i: int, back: bool, face: int) -> void:
	set_pair(b,i,500,face,84)
	var partner := b.def_assist(i)
	var other := b.def_assist(1-i)
	var motion := b.defense.motion
	chord(b,i,-face if back else face)
	step(b,2)
	var hearth_keys := {}
	var alloy_keys := {}
	var last_hearth := -1
	var last_change := 0
	for t in range(1,Bout.Defense.HOLD):
		step(b)
		var view: Dictionary = (b as Mirror).teams[i].view if b is Mirror else b.sample
		var pose := b.def_moves(i).key
		hearth_keys[pose] = true
		if pose != last_hearth:
			last_hearth = pose
			last_change = t
		check(t-last_change < 20,"Even Hearth's follow-through is broken into drawings")
		check(b.def_moves(i).trace_from.is_empty() == (t != motion.LIFT),"Billhook smear appears just on the lift")
		check(b.defense.owner == i and b.def_hp(1-i) == 1000,"One throw owns both bodies until release")
		check(partner.rack.stock("hatchet")==1 and partner.rack.stock("daggers")==2,"Partner throw leaves the rack stocked")
		if other: check(other.phase=="perch","The other captain's Alloy keeps his perch")
		if t < motion.JOIN: check(not motion.joined and view.plane == "seat","Both captains can still tech before Alloy departs")
		if t >= motion.JOIN and t < motion.DEPART:
			check(motion.joined and view.plane == "seat","Alloy anticipates the launch on his ledge")
		if t >= motion.DEPART and t < motion.ARRIVE:
			check(view.plane == "hidden" and motion.alloy_cel(t) < 0,"Travel between the perch and pitch is hidden by smoke")
		var mark := motion.alloy_cel(t)
		if mark >= 0:
			alloy_keys[mark] = true
			check(view.plane == "hidden" and not view.vulnerable and is_equal_approx(partner.ax,motion.alloy_root(t).x),"Only the registered throw cel is visible for the assisting Alloy")
			var sheet := motion.partner_sheet()
			var top: float = motion.alloy_root(t).y - sheet.frames[mark].pivot[1]/sheet.units
			check(top >= -Bout.FRAME_HEIGHT,"The whole partner clears the HUD at normal combat scale")
			if t >= motion.FLOOR_TICK:
				check(absf(motion.alloy_root(t).y+float(sheet.frames[mark].sole)) < .1,"The changing landing drawings share a grounded boot")
		if t in [motion.FIRST,motion.LAST]:
			var frame: Dictionary = motion.partner_sheet().frames[mark]
			var tip := motion.alloy_root(t)+motion.local_point(frame.tip)
			check(tip.distance_to(b.impact.point) < .05 and tip.distance_to(motion.chest(t)) < 18,"The impact is on both the drawn limb and the receiver")
			check(motion.alloy_root(t+1).is_equal_approx(motion.alloy_root(t)) and motion.victim(t+1).is_equal_approx(motion.victim(t)),"Clean drawing holds contact after the limb smear")
		if t == motion.FLOOR_TICK:
			check(is_zero_approx(b.defense.height) and is_equal_approx(absf(b.def_x(1-i)-motion.landing),38),"Receiver touches down before skidding to rest")
		if b is Mirror and t >= 116 and t < motion.FLOOR_TICK-3:
			check_falling_billhook(motion,b.def_moves(1-i),t)
	check(hearth_keys.size()==18 and alloy_keys.size()==(24 if back else 18),"All authored throw drawings play through real inputs")
	check(partner.available_for_throw(),"Alloy returns to his own perch")
	step(b)
	check(is_equal_approx((b.def_x(1-i)-b.def_x(i))*motion.direction,340) and b.def_hp(1-i)==910,"Team throw has one payout and the usual gap")

func check_falling_billhook(motion: Bout.Defense.Throw, moves: Ground, t: int) -> void:
	var cel := Bout.Defense.Throw.exposure(Bout.Defense.Throw.RECEIVER_FLIGHT,t)
	var frame: Dictionary = moves.cels["throw-receiver"].frames[cel]
	for end: Array in frame.polearm:
		var offset := Vector2(end[0]-frame.chest[0],end[1]-frame.chest[1])
		offset.x *= -motion.direction
		var y := motion.chest(t).y+offset.rotated(motion.hearth_receiver_turn(t)).y
		check(y <= 0 and y >= -Bout.FRAME_HEIGHT,"The falling receiver keeps both ends of her billhook inside the pitch")

func solo(m: Mirror, punished: bool) -> void:
	set_pair(m,0,480,1,86)
	var partner := m.def_assist(0)
	check(partner.use_this("hatchet",partner.foe_x,"block"),"Issue a real Hatchet before the throw")
	if punished:
		var intercepted := false
		for n in 110:
			var view := partner.next_frame()
			if view.vulnerable and partner.confirm_opponent_hit(view):
				intercepted = true
				break
		check(intercepted,"Spent Hatchet can be intercepted")
	chord(m,0,-1)
	step(m,2)
	var clock := partner.clock
	for n in Bout.Defense.HOLD:
		var stock_before := partner.rack.stock("hatchet")
		var phase_before := partner.phase
		step(m)
		if partner.rack.stock("hatchet") != stock_before:
			check(phase_before == "offer" and partner.rack.stock("hatchet") == 1,"Only a completed handoff refills the Hatchet during a throw")
		if n+1 >= 116 and n+1 < Bout.Defense.Throw.FLOOR_TICK-3:
			check_falling_billhook(m.defense.motion,m.def_moves(1),n+1)
		check(not m.defense.motion.joined and m.defense.motion.alloy_cel(n)<0,"Solo flight has no assisting double")
		if punished: check(partner.phase=="knockdown","Throw cannot shorten Alloy's punish")
	check(partner.clock==clock+Bout.Defense.HOLD,"The outstanding call keeps its independent clock")
	if punished: check(partner.rack.stock("hatchet")==0,"An offline Alloy cannot refill the rack")
	check(m.def_hp(1)==910 and is_equal_approx(m.def_x(0)-m.def_x(1),340),"Solo throw preserves damage and side switch")

func retrieval_throw(m: Mirror) -> void:
	set_pair(m,1,510,-1,86)
	var partner := m.def_assist(1)
	partner.use_this("hatchet",240,"hit")
	for n in 160:
		partner.next_frame()
		if partner.phase == "approach": break
	check(partner.phase == "approach" and partner.rack.stock("hatchet")==0,"Alloy is already running for the dropped Hatchet")
	chord(m,1,-1)
	step(m,2+Bout.Defense.HOLD)
	check(not m.defense.motion.joined and m.def_hp(0)==910,"A pickup never gets interrupted by a throw")
	for n in 240:
		if partner.rack.stock("hatchet")==1: break
		partner.next_frame()
	check(partner.rack.stock("hatchet")==1,"The outstanding weapon makes its original return trip")

func test_burst(m: Mirror, i: int, air: bool, block: bool, blue: bool) -> void:
	var face := 1 if i == 0 else -1
	set_pair(m,i,440 if i == 0 else 560,face,120)
	if air:
		key(m,KEY_UP if i==0 else KEY_W)
		step(m,17)
	if blue: m.def_react(i,14,block)
	if block: key(m,arrow(1-i,face))
	# Exercise both the shortcut and the Drive + normal chord.
	if i == 0: key(m,KEY_N)
	else:
		key(m,KEY_Q)
		key(m,KEY_G)
	step(m,7)
	var f := m.defense.fighters[i]
	check(f.charge == 0 and f.gold != blue and f.burst_age == 7 and m.def_moves(i).clip == "burst","Curl and startup invulnerability")
	step(m)
	check(m.def_hp(1-i)==1000 and m.stop_ticks==(5 if block else 8),"Burst pulse hits once without damage")
	check((m.def_body(i).meter == 10000) == (not block and not blue),"Only a clean Gold hit fills Momentum")
	step(m,m.stop_ticks)
	if block and air:
		var budget := 90
		while m.def_body(i).air_tick >= 0 and budget > 0:
			step(m)
			budget -= 1
		check(budget > 0 and f.air_blocked and f.burst_left == 30,"Air penalty starts on landing")
		step(m,29)
		check(f.burst_left == 1,"Thirty complete grounded punish frames")
		step(m)
	elif block:
		check(f.burst_left == 51 and m.def_stun(1-i)==6,"Ground block advantage is -45")
		step(m,51)
	else:
		step(m,22)
		check(absf(m.def_x(1-i)-m.def_x(i)) >= 320,"Clean Burst makes space")
	check(not f.busy(),"Hearth returns to neutral")

func test_air_call(m: Mirror, i: int, face: int, id: int, blocked: bool, corner := false) -> void:
	var gaps := [99,92,201,166]
	var x := (41.0 if face == 1 else 959.0) if corner else 500.0
	set_pair(m,i,x,face,gaps[id])
	key(m,KEY_UP if i==0 else KEY_W)
	if id in [0,2]: key(m,KEY_W if i==0 else KEY_UP)
	var buttons := [KEY_J,KEY_K,KEY_L,KEY_I] if i==0 else [KEY_V,KEY_F,KEY_G,KEY_H]
	key(m,buttons[id])
	var g := m.def_moves(i)
	var sim := m.teams[i].assist
	step(m,4+int(Ground.MOVES[["j.P","j.K","j.S","j.Hs"][id]].startup)-1)
	if blocked: key(m,arrow(1-i,face))
	step(m)
	check(g.confirmed and g.last_hit_blocked == blocked,"Aerial contact before call")
	if not g.confirmed: return
	var air_age := g.body.air_tick
	var y := g.body.y
	var x0 := sim.hearth_x
	var aimed := sim.foe_x
	var calls := [KEY_1,KEY_2,KEY_3,KEY_4] if i==0 else [KEY_R,KEY_T,KEY_Y,KEY_U]
	key(m,calls[id])
	step(m,m.stop_ticks)
	check(g.confirmed and is_equal_approx(sim.hearth_x,x0),"Hitstop does not spend the stall")
	for n in 4:
		step(m)
		check(g.body.air_tick == air_age and is_equal_approx(y,g.body.y),"Vertical stall throughout throw")
		check(g.clip == "air-call" and not sim.pending.is_empty(),"Throw draws while Alloy travels")
		check(is_equal_approx(sim.hearth_x,clampf(x0-face*(n+1)*6,40,960)),"Exact wall-clamped recoil each tick")
		check(not g.body.dash_used,"Throw recoil preserves air dash")
		var f := g.frame()
		var hand := Vector2(sim.hearth_x,y)+Bout.Study.signed_vector(Bout.Study.xy(f.throw_grip),face)
		check(Vector2(m.teams[i].view.throw.grip).distance_to(hand)<.1,"Spinning weapon stays registered to the real hand through release")
	var aim_side := face if id==0 else -face
	check(is_equal_approx(sim.pending.x,aimed+aim_side*Bout.Study.TARGET_GAP),"Opponent location locked before recoil")
	key(m,buttons[0])
	step(m)
	check(g.body.air_tick == air_age+1 and g.move=="j.P" and g.tick==1 and not sim.pending.is_empty(),"Actionable on release with Alloy independent")

func raw_calls(b: Bout) -> void:
	set_pair(b,0,500,1,300)
	key(b,KEY_UP)
	key(b,KEY_3)
	check(b.calls.pending.is_empty(),"A call cannot cancel prejump")
	step(b,18)
	key(b,KEY_LEFT)
	key(b,KEY_SPACE)
	key(b,KEY_LEFT,false)
	key(b,KEY_3)
	check(b.calls.pending.is_empty(),"Dash startup must finish")
	step(b,Ground.Air.BACK_PAUSE+1)
	var age_before := b.ground.body.dash_age
	var x := b.calls.hearth_x
	var y := b.ground.body.y
	var aim := b.calls.foe_x
	key(b,KEY_3)
	step(b,4)
	check(is_equal_approx(b.calls.hearth_x,x-24) and is_equal_approx(b.ground.body.y,y),"Raw aerial call recoils like a backdash")
	check(b.ground.body.dash_used and b.ground.body.dash_age == age_before,"Paid dash stays spent and pauses during throw")
	check(is_equal_approx(b.calls.pending.x,aim-Bout.Study.TARGET_GAP),"CPU bout snapshots the aim before recoil")
	var before := b.ground.body.air_tick
	key(b,KEY_1)
	step(b)
	check(b.ground.body.air_tick == before+1 and b.ground.air_throw_tick < 0 and b.calls.rack.stock("daggers")==2,"Busy Alloy rejects second input without pausing flight again")
	set_pair(b,0,500,-1,300)
	b.calls.rack.issue("hatchet")
	key(b,KEY_UP)
	step(b,12)
	x = b.calls.hearth_x
	before = b.ground.body.air_tick
	key(b,KEY_3)
	step(b)
	check(b.calls.pending.is_empty() and b.ground.body.air_tick == before+1 and is_equal_approx(x,b.calls.hearth_x),"An empty rack gives neither a stall nor pushback")

func locks_and_meter(m: Mirror) -> void:
	set_pair(m,0,450,1,86)
	m.teams[0].moves.body.meter = 10000
	m.issue(m.teams[0],Ground.INSTRUCTION)
	m.update_hud()
	key(m,KEY_B)
	check(m.lamps.locked and m.defense.fighters[1].request.is_empty(),"Instruction cut-in locks both meters")
	set_pair(m,0,450,1,300)
	m.defense.fighters[0].charge = 0
	chord(m,0,1)
	step(m,5)
	key(m,KEY_B)
	check(m.lamps.locked and m.defense.fighters[1].request.is_empty(),"Throw whiff recovery locks opposing Burst")
	m.reset_round(false)
	check(m.defense.fighters[0].charge == 5,"Burst charge carries through a round")
	m.reset_round(true)
	check(m.defense.fighters[0].charge == CombatModel.BURST_MAX,"A new match starts full")
	set_pair(m,0,450,1,86)
	m.defense.fighters[0].charge = 0
	key(m,KEY_F)
	step(m,10)
	check(m.def_hp(0)==930 and m.defense.fighters[0].charge == 150,"Clean damage also refills the letters")
	set_pair(m,0,450,1,120)
	key(m,KEY_N)
	key(m,KEY_B)
	step(m,8)
	check(m.stop_ticks == 0 and m.def_stun(0)==0 and m.def_stun(1)==0,"Simultaneous Bursts respect both players’ startup invulnerability")

func lethal(b: Bout, i: int) -> void:
	set_pair(b,i,500,1,88)
	if b is Mirror: (b as Mirror).teams[1-i].health = Bout.Defense.THROW_DAMAGE*Bout.HP_PER_POINT
	else: b.rival_hp = Bout.Defense.THROW_DAMAGE*Bout.HP_PER_POINT
	chord(b,i,-1)
	step(b,2+Bout.Defense.HOLD)
	var end_x := b.def_x(1-i)
	check(b.phase=="takeout" and b.thrown_loser==1-i and b.score.last_winner==i,"Lethal back throw records the winner at the end of the skid")
	step(b,Bout.TAKEOUT_TICKS+Bout.FALL_TICKS)
	check(is_equal_approx(b.def_x(1-i),end_x) and is_zero_approx(b.def_body(1-i).y),"Defeated fighter remains on the landing mark through slow motion")

func run() -> void:
	var m := Mirror.new()
	m.effects_gain = 0
	root.add_child(m)
	m.size = Vector2(1280,720)
	m.set_physics_process(false)
	for i in 2:
		for face in [-1,1]:
			for back: bool in [false,true]:
				for x in [500.0, (65.0 if face>0 else 935.0),(850.0 if face>0 else 150.0)]: test_throw(m,i,x,face,back)
				tandem(m,i,back,face)
			for id in 4:
				for block: bool in [false,true]: test_air_call(m,i,face,id,block)
			test_air_call(m,i,face,3,false,true)
		for airborne: bool in [false,true]:
			for blocked: bool in [false,true]:
				for blue: bool in [false,true]: test_burst(m,i,airborne,blocked,blue)
	test_tech(m)
	solo(m,false)
	solo(m,true)
	retrieval_throw(m)
	locks_and_meter(m)
	lethal(m,0)
	lethal(m,1)
	m.free()
	var b := Bout.new()
	b.effects_gain = 0
	root.add_child(b)
	b.size = Vector2(1280,720)
	b.set_physics_process(false)
	for face in [-1,1]:
		for back: bool in [false,true]:
			test_throw(b,0,500,face,back)
			tandem(b,0,back,face)
	raw_calls(b)
	lethal(b,0)
	b.free()
	print("Hearth throws, Burst and aerial calls: %d failures / %d checks" % [failures,checks])
	quit(1 if failures else 0)
