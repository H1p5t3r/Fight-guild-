extends SceneTree

const Bout := preload("res://scripts/hearth_bout.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		failures += 1

func press(bout: Bout, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	bout._input(event)

func play_round(bout: Bout, desired: String) -> void:
	for tick in 3000:
		if desired != "loss" and (desired == "turn" or bout.hp <= 500):
			bout.guard = true
			if bout.calls.phase == "perch": press(bout, KEY_1)
			elif bout.calls.confirmed: press(bout, KEY_4)
		bout._physics_process(0)
		if bout.phase != "fight": break
	check(bout.phase == "takeout" and bout.result_take == desired, "Expected %s after Takeout, got %s at %d HP" % [desired, bout.result_take, bout.hp])
	for tick in Bout.TAKEOUT_TICKS: bout._physics_process(0)
	check(bout.phase == "fall", "Finishing slow motion precedes the fall")
	for tick in Bout.FALL_TICKS + Bout.DOWN_HOLD: bout._physics_process(0)
	check(bout.phase == desired, "Both feet or the defeated body must settle before the acting")
	for tick in Bout.VICTORY_TICKS: bout._physics_process(0)
	check(bout.phase == "result", "The winner is called after the last acting hold")

func alloy_knockdown(bout: Bout) -> void:
	bout.reset_round(false)
	# Call into the approaching swing so Anvil hits Alloy on his reveal frame.
	bout.calls.foe_x = Bout.Study.HEARTH_X + 94
	var reveal := Bout.Study.FLIGHT - Bout.Study.REVEAL
	bout.attack_age = 32 - reveal - 1
	press(bout, KEY_2)
	for t in reveal+1: bout._physics_process(0)
	check(bout.sample.down_age == 0 and bout.sample.plane == "pitch", "Anvil must knock down an exposed Alloy on contact")
	check(bout.hp == Bout.MAX_HP and bout.bars.size() == 2, "Only Hearth and Anvil have HP")
	check(bout.sample.stock.scythe == 0 and bout.sample.throw.is_empty() and bout.sample.props.size() == 1, "Interrupted throw drops on impact")
	bout.guard = true
	for t in range(1, 240):
		bout._physics_process(0)
		press(bout, KEY_3)
		check(bout.sample.down_age == t and bout.sample.stock.hatchet == 1, "Calls cannot spend stock early")
	bout._physics_process(0)
	check(bout.sample.down_age == -1 and bout.calls.phase == "approach", "Alloy resumes retrieval on tick 240")
	press(bout, KEY_2)
	check(bout.calls.phase == "approach", "Getting up does not restock the dropped scythe")
	press(bout, KEY_3)
	check(bout.calls.phase == "action" and bout.calls.rack.stock("hatchet") == 0, "Use This accepts a stocked weapon on wake-up")
	# The defender can check another return trip during this exchange.
	for t in 1100:
		bout._physics_process(0)
		if bout.calls.phase == "perch": break
	check(bout.calls.phase == "perch" and bout.sample.stock.scythe == 1 and bout.sample.stock.hatchet == 1, "Complete both deliveries after a wake-up call")
	bout.reset_round(false)

func combo_route(bout: Bout, side: int, gap: int) -> void:
	bout.reset_round(false,side)
	bout.calls.foe_x = bout.calls.hearth_x + side*gap
	bout.attack_age = 0
	press(bout,KEY_L)
	var contacts: Array[String] = []
	var pickup := false
	var cross_x := 0.0
	var cross_face := 0
	for t in 220:
		var prior := bout.rival_hp
		var stun := bout.normal_stun
		# A defender set to stand-block as soon as the preceding hit expires.
		if contacts.size() and stun <= 1 and bout.stop_ticks == 0: bout.attack_age = 65
		bout._physics_process(0)
		if bout.rival_hp < prior:
			if contacts.size(): check(stun > 1, "No free guard frame between contacts")
			var id: String = bout.sample.strike.weapon if not bout.sample.strike.is_empty() else bout.ground.move
			contacts.append(id)
			match contacts.size():
				1: press(bout,KEY_1)
				2:
					cross_x = bout.calls.ax
					cross_face = bout.sample.face
					check((cross_x-bout.calls.foe_x)*side > 0 and cross_face == -side, "Opener crosses behind")
					press(bout,KEY_4)
				3:
					check(bout.calls.ax == cross_x and bout.sample.face == cross_face, "Second catch holds its location and side")
					check((bout.calls.to_x-bout.calls.foe_x)*side < 0, "Broadsword sends the opponent home")
				4: break
		if contacts.size() == 3 and not pickup and bout.calls.clock - bout.calls.contact_at >= 10:
			check(absf(bout.calls.foe_x - bout.calls.hearth_x) > bout.ground.CLOSE_RANGE, "The sendback leaves far Slash available")
			press(bout,KEY_L)
			pickup = true
	check(contacts == ["f.S","daggers","broadsword","f.S"], "Unbroken route at gap %d facing %d: %s" % [gap,side,contacts])
	check(bout.rival_hp == 350, "Each of four hits deals damage once")

func weapon_defense(bout: Bout, id: String, side: int, low: bool) -> void:
	bout.reset_round(false,side)
	bout.calls.foe_x = bout.calls.hearth_x + 195*side
	bout.call_weapon(id)
	for t in 70:
		bout.attack_age = 80 if low else 60
		bout._physics_process(0)
		if not bout.sample.strike.is_empty(): break
	var hit := id == "hatchet" and low
	check(not bout.sample.strike.is_empty(), "%s must reach its locked target" % id)
	check(bout.blocked != hit and bout.rival_hp == (760 if hit else 1000), "%s resolves guard height" % id)
	check(bout.sample.vulnerable != hit, "%s distinguishes a blocked catch from a clean hit" % id)
	if hit: return
	for t in 55:
		bout._physics_process(0)
		if bout.sample.down_age >= 0: break
	check((bout.sample.down_age >= 0) == (id in ["hatchet","daggers"]), "Seven-frame retaliation against blocked %s" % id)

func collision_checks(bout: Bout) -> void:
	var ally := bout.calls
	for face in [-1,1]:
		ally.face = face
		ally.ax = 400
		var high: Array[Rect2] = [Rect2(400 + face*60 - 4,-175,8,12)]
		var middle: Array[Rect2] = [Rect2(400 + face*38 - 3,-60,6,5)]
		for id: String in Bout.WEAPONS:
			check(ally.strike_overlap(id,high).has_area() == (id == "scythe"), "Only Scythe cuts the high air pocket")
			check(ally.strike_overlap(id,middle).has_area() == (id == "broadsword"), "The broadsword edge has its own reach")
	bout.reset_round(false)
	press(bout,KEY_3)
	var pinned: float = bout.calls.pending.x
	bout.calls.foe_x += 260
	for t in 70: bout._physics_process(0)
	check(not bout.calls.confirmed and bout.rival_hp == 1000 and bout.calls.ax != bout.calls.foe_x, "Walking out of the sampled catch must whiff")
	check(pinned < bout.calls.foe_x and not bout.calls.use_this("daggers",bout.calls.foe_x), "Whiff never opens a second call")

func active_windows(bout: Bout) -> void:
	var expected := {"daggers":-30,"scythe":-5,"hatchet":-12,"broadsword":4}
	for id: String in Bout.WEAPONS:
		for late in [false,true]:
			var ally := Bout.Study.new(bout.art.data)
			ally.next_frame()
			ally.use_this(id,600.0,"live")
			var reached := -1
			var safe := -1
			var contacts := 0
			for t in 100:
				var hurt: Array[Rect2] = []
				var age := ally.clock - ally.strike_start
				# Approach on the very last active tick, then stay inside the arc.
				if ally.active != null and (not late or age >= ally.beat(id,"follow")-1):
					var blade: Rect2 = Bout.Study.STRIKES[id].arc[0]
					var probe := Vector2(ally.ax,0) + Bout.Study.signed_vector(blade.get_center(),ally.face)
					hurt.append(Rect2(probe-Vector2.ONE,Vector2(2,2)))
				var pose := ally.next_frame(hurt,true)
				if not pose.strike.is_empty():
					contacts += 1
					reached = ally.clock-1
					check(age == ally.beat(id,"follow" if late else "contact") - (1 if late else 0), "Contact samples the requested active tick of "+id)
				if reached >= 0 and not pose.vulnerable:
					safe = ally.clock-1
					break
			check(contacts == 1 and safe > reached, "A blocked weapon connects once and leaves a punish window: "+id)
			if not late:
				var plus := reached + int(Bout.Study.STRIKES[id].guard) - safe
				check(plus == int(expected[id]), "%s first-active block advantage is %d, expected %d" % [id,plus,expected[id]])

func winner_staging(bout: Bout) -> void:
	for face in [-1,1]:
		for gap in [120,180,260,330]:
			bout.reset_round(false,face)
			bout.calls.foe_x = bout.calls.hearth_x + face*gap
			var knee := bout.wrist_check()
			check(absf(knee.x-bout.calls.hearth_x) >= 72, "Alloy leaves Hearth's turn readable at gap %d" % gap)
			check(knee.face == (face if gap >= 236 else -face), "Kneel uses the open side")
		bout.calls.hearth_x = 880 if face > 0 else 120
		bout.calls.foe_x = 975 if face > 0 else 25
		var wall := bout.wrist_check()
		check(wall.x >= 25 and wall.x <= 975, "The checking knee remains on the pitch at the wall")

func round_inventory(bout: Bout) -> void:
	bout.reset_round(false)
	bout.calls.foe_x = bout.calls.hearth_x + 170
	bout.attack_age = 0
	bout.rival_hp = 430
	press(bout,KEY_1)
	var sent := false
	for t in 240:
		bout._physics_process(0)
		if bout.calls.confirmed and not sent:
			press(bout,KEY_4)
			sent = true
		if bout.phase == "takeout": break
	check(sent and bout.phase == "takeout" and bout.sample.stock.daggers == 1 and bout.sample.stock.broadsword == 0,
		"The lethal second swing keeps both weapons checked out")
	for t in Bout.TAKEOUT_TICKS + Bout.FALL_TICKS + Bout.DOWN_HOLD + Bout.VICTORY_TICKS:
		bout._physics_process(0)
		var total := 0
		for piece in bout.calls.rack.pieces:
			if piece.state != Bout.Study.Rack.State.STOCKED: total += 1
		var held := 0
		for count in bout.sample.stock.values(): held += count
		check(held + total == 5, "Every piece is accounted for through the round transition")
	check(bout.phase == "result" and not bout.sample.props.is_empty(), "The outstanding weapon remains at its landing mark in the winner's hold")
	var slots: Dictionary = bout.art.acting_rack.turn3
	for id: String in ["scythe","hatchet","broadsword","dagger_a","dagger_b"]:
		check(slots.has(id), "The rear-facing rack has an independently registered "+id)
	check(not bout.art.stocked(bout.sample.stock,"dagger_a"), "The model in the winner's hold still has an empty dagger slot")

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.menu_action("matches")
	game.menus.versus_poster.choices[2].pressed.emit()
	var bout: Bout
	for child in game.get_children():
		if child is Window and child.title == "Project G · Hearth & Alloy":
			var setup = child.get_child(0)
			setup.play.pressed.emit()
			bout = child.get_child(0) as Bout
	if bout == null:
		printerr("DLC match menu could not open the bout")
		quit(1)
		return
	bout.set_physics_process(false)
	check(bout.phase == "arrival", "First scrum needs a supported arrival")
	var lines: Array[String] = []
	for tick in Bout.ENTRANCE_END:
		bout._physics_process(0)
		if not bout.caption.text.is_empty() and bout.phase == "arrival" and not lines.has(bout.caption.text):
			lines.append(bout.caption.text)
	check(lines.size() == 3 and lines[0].begins_with("Hearth") and lines[1].begins_with("Anvil") and lines[2].begins_with("Hearth"), "Three lines in speaker order")
	check(bout.handoff_key(Bout.FIRST_LINE+6) == 4 and bout.handoff_key(Bout.ANVIL_LINE+6) == 6, "Mouth moves for her line and closes for Anvil")
	check(bout.phase == "fight" and bout.sample.plane == "seat", "Entrance must settle with Alloy perched")
	alloy_knockdown(bout)
	collision_checks(bout)
	active_windows(bout)
	winner_staging(bout)
	round_inventory(bout)
	bout.score = MatchScore.new()
	for side in [-1,1]:
		for gap in [170,205,236]:
			combo_route(bout,side,gap)
		for id: String in Bout.WEAPONS:
			weapon_defense(bout,id,side,false)
		weapon_defense(bout,"hatchet",side,true)
	bout.reset_round(false)
	for take in ["loss", "catch", "turn"]:
		play_round(bout, take)
		if bout.score.finished():
			press(bout,KEY_ENTER)
		else:
			for tick in Bout.WINNER_HOLD: bout._physics_process(0)
		check(bout.round_fade.phase == "closing","Fade starts after winner call")
		var black := false
		for t in 50:
			bout._physics_process(0)
			black = black or bout.round_fade.color.a == 1.0
		check(black and bout.round_fade.phase == "clear","Fade crosses full black and reveals the next scrum")
	check(bout.score.match_wins == [1,0], "Rematch preserves the completed set record")
	check(bout.score.wins == [0, 0] and bout.phase == "arrival", "Rematch must reset score and replay entrance")
	press(bout, KEY_ENTER)
	check(bout.phase == "fight", "Skip must release into play")
	for hp in [499, 500, 501]:
		bout.reset_round(false)
		bout.hp = hp
		bout.end_round(true)
		check(bout.result_take == ("catch" if hp <= 500 else "turn"), "Wrong take at %d HP" % hp)
	press(bout, KEY_ESCAPE)
	await process_frame
	check(not game.has_open_dialog() and game.screen == "matches", "Leaving an unfinished bout returns to Matches")
	game.open_hearth_bout()
	for child in game.get_children():
		if child is Window and child.title == "Project G · Hearth & Alloy": bout = child.get_child(0) as Bout
	bout.score.record(0)
	bout.score.record(0)
	bout.phase = "result"
	press(bout,KEY_ESCAPE)
	await process_frame
	check(not game.has_open_dialog() and game.screen == "home", "Main Menu on the final score returns to the command menu")
	print("Hearth bout: %d failures" % failures)
	game.quit_game(1 if failures else 0)
