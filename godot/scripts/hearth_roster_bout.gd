extends "res://scripts/hearth_bout.gd"

# The native core supplies the opponent's actual startup, posed body, melee
# and projectile volumes. Hearth and Alloy still run on their own bout clock.
var roster := CombatModel.new()
var rival := {}
var shots: Array = []
var contacts := {}
var interrupted := false
var punish_face := 0
var guarding := false
var stride_distance := 0.0
var stride_direction := 0
var actions := 0
var next_decision := 0

func _ready() -> void:
	var current: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/workshop/current.json"))
	var problem := roster.load_file("res://data/workshop/" + str(current.file))
	if not problem.is_empty(): push_error(problem)
	super._ready()

func reset_round(_entrance: bool, facing := 1) -> void:
	roster.reset([rival_character,0])
	shots.clear()
	contacts.clear()
	interrupted = false
	punish_face = 0
	guarding = false
	stride_distance = 0.0
	stride_direction = 0
	actions = 0
	next_decision = 15
	super.reset_round(false,facing)
	place_native(-facing)
	rival = roster.state().players[0]

func place_native(face: int) -> void:
	# The second native slot only establishes facing. Live contacts resolve
	# below against the independently animated Hearth and Alloy hurtboxes.
	roster.core.preview_place(1,100000 if face > 0 else 0,0,0)
	roster.core.preview_place(0,roundi(calls.foe_x*100),0,0)

func advance_rival(side: int) -> void:
	if int(roster.core.read_value(0,4)) < 0: punish_face = 0
	var face := punish_face if punish_face != 0 else -side
	var checking: bool = pending_counter == Counter.CHECK_ALLOY and sample.vulnerable
	var target := float(sample.x) if checking else calls.hearth_x
	if checking: face = 1 if target >= calls.foe_x else -1
	var gap := absf(target-calls.foe_x)
	var free := normal_stun == 0 and rival_body.down_left == 0 and not defense.locked(1)
	if not free: interrupted = true
	calls.foe_x = clampf(calls.foe_x+rival_body.advance(),25,975)
	place_native(face)
	var raw := 0
	var idle := int(roster.core.read_value(0,4)) < 0
	guarding = free and idle and not checking and (actions + age/90)%3!=2 and (calls.phase=="action" or not ground.move.is_empty())
	if free and idle:
		if checking or (age >= next_decision and not guarding):
			var slot := -1
			if checking or rival_character == 5:
				if gap<=95: slot = 0
			elif gap <= 95: slot = 14
			elif absf(gap-190)<24: slot = 15
			elif absf(gap-308)<24: slot = 16
			elif absf(gap-386)<24: slot = 25
			if slot >= 0:
				if roster.core.preview_begin(0,slot):
					punish_face = face if checking else 0
					if checking: pending_counter = Counter.NONE
					interrupted = false
					actions += 1
					next_decision = age + (34 if rival_character==5 else 55)
			else: raw = 2 if face>0 else 1
	roster.step(raw,0)
	var state := roster.state()
	rival = state.players[0]
	shots = state.projectiles
	var previous_x: float = calls.foe_x
	if free: calls.foe_x = clampf(float(rival.x)*.01,25,975)
	var step := calls.foe_x - previous_x
	var direction := int(signf(step)) * face if raw != 0 else 0
	if direction != stride_direction: stride_distance = 0.0
	stride_direction = direction
	if direction != 0: stride_distance += absf(step)
	attack_age = int(rival.age) if int(rival.move)>=0 and not interrupted else -1
	check_face = face

func rival_facing() -> int:
	return int(rival.facing) if attack_age>=0 and not rival.is_empty() else -calls.hearth_face

func rival_stance() -> Array:
	if normal_stun > 0: return ["block" if blocked else "ready",0]
	if guarding: return ["block",0]
	if rival.is_empty() or interrupted or int(rival.move) < 0:
		if stride_direction != 0:
			var sheet := "walk"
			if stride_direction < 0 and FighterArt.catalog().fighters[rival_character].has("back_walk"):
				sheet = "back_walk"
			var count: int = FighterArt.sheet(rival_character,sheet).frames.size()
			var step := floori(stride_distance / 12.0)
			if stride_direction < 0 and sheet == "walk": step = -step
			return [sheet,posmod(step,count)]
		return ["idle",0]
	var pose := FighterArt.attack_pose(roster,rival)
	return [pose.phase,pose.pose] if not pose.is_empty() else [FighterArt.PHASES[int(rival.posePhase)],int(rival.poseIndex)]

func native_boxes(kind: int) -> Array[Rect2]:
	var raw := roster.core.boxes(0,kind)
	var boxes: Array[Rect2] = []
	for i in range(0,raw.size(),4):
		boxes.append(Rect2(raw[i]*.01,-raw[i+3]*.01,(raw[i+2]-raw[i])*.01,(raw[i+3]-raw[i+1])*.01))
	return boxes

func rival_boxes(_stance: Array,_face: int) -> Array[Rect2]:
	return native_boxes(0)

func resolve_rival_attack(side: int,_enemy_face: int) -> void:
	if normal_stun > 0 or defense.locked(1): interrupted = true
	if not interrupted and int(rival.move)>=0:
		for box in native_boxes(2):
			resolve_contact(box,int(rival.move),"m%d" % int(rival.attackSerial),side,int(rival.facing))
	var live := {}
	if int(rival.move)>=0: live["m%d" % int(rival.attackSerial)] = true
	for q: Dictionary in shots:
		var id := "p%d/%d" % [roster.frame()-int(q.age),int(q.move)]
		live[id] = true
		var box := Rect2((float(q.x)-q.width*.5)*.01,-(float(q.y)+q.height*.5)*.01,q.width*.01,q.height*.01)
		resolve_contact(box,int(q.move),id,side,int(q.facing),true)
	for id in contacts.keys():
		if not live.has(id): contacts.erase(id)

func resolve_contact(box: Rect2,slot: int,id: String,side: int,attack_face: int,detached := false) -> void:
	if phase!="fight" or contacts.has(id): return
	if sample.vulnerable:
		var body := Study.hurtbox(sample)
		var overlap := box.intersection(body)
		if overlap.has_area() and calls.confirm_opponent_hit(sample):
			contacts[id] = true
			contact_feedback(overlap.get_center(),"cut",false,check_face,2)
			return
	if defense.fighters[0].invulnerable() or not ground.takes_hit(calls.hearth_x,box,side): return
	var move := roster.move(rival_character,slot)
	var low := crouching() and ground.body.air_tick < 0
	var blocked_hit := ground.guard_ready() and not defense.locked(0) and (walking()*side<0 or low)
	if int(move.hitLevel)==1 and not low: blocked_hit=false
	if int(move.hitLevel)==2 and low: blocked_hit=false
	contacts[id] = true
	var damage := int(move.chipDamage if blocked_hit else move.damage)
	defense.cancel(0)
	ground.body.earn(roundi(float(move.damage)/HP_PER_POINT),false,blocked_hit)
	hp = maxi(0,hp-damage)
	def_react(0,int(move.blockstun if blocked_hit else move.hitstun),blocked_hit)
	if blocked_hit: guard_push(1,attack_face,float(move.blockPushback)*.01,detached)
	stop_ticks = int(move.hitstop)
	buffered = ""
	ground.interrupt()
	ground.body.interrupt_dash()
	contact_feedback(box.get_center(),"cut",blocked_hit,check_face,2)
	if hp == 0: end_round(false)

func draw_play(hearth: Vector2, enemy: Vector2, zero: Vector2, units: float, seat: Dictionary,lane: Vector2) -> void:
	super.draw_play(hearth,enemy,zero,units,seat,lane)
	for q: Dictionary in shots:
		var drawing := FighterArt.projectile_art(rival_character,int(q.move),int(q.life),int(q.age))
		if drawing.is_empty(): continue
		var r: Array = drawing.region
		var extent := Vector2(q.width,q.height)*(.01*units)
		draw_set_transform(zero+Vector2(q.x,-q.y)*(.01*units),0,Vector2(q.facing,1))
		draw_texture_rect_region(load(FighterArt.DIRECTORY+drawing.file),Rect2(-extent*.5,extent),Rect2(r[0],r[1],r[2],r[3]))
		draw_set_transform(Vector2.ZERO)
