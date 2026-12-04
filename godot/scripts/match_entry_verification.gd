extends RefCounted

var failures := 0
var tree: SceneTree
var game: Control

func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("Match entry check: " + description)

func key(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func wait_for_phase(phase: String) -> void:
	var deadline := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < deadline:
		if game.match_entry.phase == phase: return
		await tree.create_timer(0.01).timeout
	check(false, "Timed out waiting for " + phase)

func verify_entrance_roster() -> void:
	var texts := {}
	var clip_ids := {}
	var probe: FighterEntrance = game.match_entry.entrance
	var effects_enabled := probe.audio_settings.enabled
	probe.audio_settings.enabled = false
	for first in FighterEntrance.NAMES.size():
		for second in FighterEntrance.NAMES.size():
			var chosen := [first, second]
			var key := FighterEntrance.pair_id(chosen)
			var exchanges: Array = FighterEntrance.lines.get(key, [])
			check(exchanges.size() == 2, "Missing matchup takes for " + key)
			for variant in exchanges.size():
				probe.start(chosen,variant,false)
				check(probe.entries[1]>probe.speech_ticks[0]+probe.durations[0] and probe.speech_ticks[1]>probe.entries[1]+probe.arrival_length(1) and probe.speech_ticks[2]>probe.speech_ticks[1]+probe.durations[1],"Overlapping exchange for "+key)
				check(probe.finish_tick>probe.speech_ticks[2]+probe.durations[2] and probe.end_tick<45*60,"Invalid finish or peer deadline for "+key)
				verify_storyboards(probe,key)
				check(exchanges[variant].size() == 3, "Missing reply for " + key)
				for side in exchanges[variant].size():
					var text: String = exchanges[variant][side]
					var clip := FighterEntrance.clip_id(chosen,variant,side)
					check(not texts.has(text) and not clip_ids.has(clip), "Repeated line or recording ID for " + clip)
					texts[text] = true
					clip_ids[clip] = true
					var times: Dictionary = FighterEntrance.caption_timing[clip]
					check(int(times.frames)>0 and str(times.accents).length()>0,"Missing caption timing for "+clip)
					var recording := verify_recording_slot(probe,clip)
					var duration := maxi(52,ceili(recording.get_length()*60.0-.0001)) if recording else int(times.frames)
					check(probe.durations[side]==duration,"Incorrect turn duration for "+clip)
				probe.stop()
		var name_id: String = FighterEntrance.NAMES[first]
		var drawings: Dictionary = FighterEntrance.art.fighters[name_id]
		for motion in ["walk","arrive","idle","speak","finish","guard"]:
			check(int(drawings.clips[motion][1]) >= 36, "Missing 60 Hz "+name_id+" "+motion)
		check(drawings.frames.size() >= 270 and FighterEntrance.art.fps==60, "Incomplete whole-body animation for "+name_id)
		for path in FighterEntrance.asset_paths([first,first]):
			check(ResourceLoader.exists(path), "Missing exported entrance asset " + path)
	# A supplied recording can end on a video tick or a single audio sample
	# beyond it. Round only the latter one up and still meet the last knee tap.
	for samples in [11000,11001]:
		var cue := FighterEntrance.clip_id([4,0],0,0)
		var supplied := AudioStreamWAV.new()
		supplied.format = AudioStreamWAV.FORMAT_8_BITS
		supplied.mix_rate = 12000
		var pcm := PackedByteArray()
		pcm.resize(samples)
		supplied.data = pcm
		probe.streams[cue] = supplied
		probe.start([4,0],0,true)
		check(probe.durations[0]==(55 if samples==11000 else 56),"Supplied recording missed its exact 60 Hz boundary")
		check(is_equal_approx(probe.keep_clock(0,probe.finish_tick),round(probe.keep_clock(0,probe.finish_tick))),
			"Recorded line length interrupted the last knee touch")
		probe.stop()
	probe.start([5,2],0,false)
	probe.finish()
	check(not probe.embedded[0],"Skipping the first frame created a planted steel")
	probe.start([2,5],0,false)
	probe.advance((probe.steel_event(1,"stick")+3)/60.0)
	probe.finish()
	check(probe.embedded[1],"A steel that reached the floor disappeared on skip")
	for call_id in ["stands","guilds","round-1","round-2","round-3","release"]:
		verify_recording_slot(probe,"announcer-"+call_id)
	probe.stop()
	verify_guard_handoff(probe)
	probe.audio_settings.enabled = effects_enabled
	check(clip_ids.size() == 216, "The roster should have 72 complete exchanges including mirrors")

func verify_storyboards(probe: FighterEntrance, key: String) -> void:
	for side in 2:
		var character: int = probe.chosen[side]
		var entry: int = probe.entries[side]
		var arrive: int = entry+probe.arrival_length(side)
		var line: int = probe.speech_ticks[side]
		if character == 0:
			var info: Dictionary = FighterEntrance.art.fighters.anvil
			check(probe.addressed_frame(side,0)==int(info.clips.walk[0]),
				"Anvil must already be crouched beside the shield for "+key)
			if side==1:
				check(probe.addressed_frame(side,entry-1)==probe.addressed_frame(side,0),
					"Waiting Anvil started his boot adjustment during the opening line for "+key)
			check(is_zero_approx(probe.travel_offset(side,0)) and is_zero_approx(probe.travel_offset(side,arrive)),
				"Anvil left his mark while standing up for "+key)
			check(probe.addressed_frame(side,probe.finish_tick)==int(info.clips.finish[0]),
				"Anvil took his shield before the shared cue for "+key)
		elif character == 4:
			verify_keep_ups(probe,side,key)
		if character in [2,5]:
			var info: Dictionary = FighterEntrance.art.fighters[FighterEntrance.NAMES[character]]
			var exposures := {}
			var held := 0
			for age in probe.walk_ticks(side):
				var t := entry+age
				var cel: Array = info.frames[probe.addressed_frame(side,t)]
				exposures[cel] = true
				if age == 0: continue
				var dx := probe.travel_offset(side,t)-probe.travel_offset(side,t-1)
				check(dx >= -.01 and dx <= 19.0,"Walk root reversed or jumped between ticks for "+key)
				if cel == info.frames[probe.addressed_frame(side,t-1)]:
					held += 1
					if age == 1: check(is_zero_approx(dx),"Heel strike did not plant in "+key)
					if character == 5:
						var hand_delta := probe.held_steel(side,t).origin-probe.held_steel(side,t-1).origin
						check(hand_delta.distance_to(Vector2(dx,0)) < .01,"Held steel moved away from its glove")
			check(held>0 and exposures.size()>=6,"Missing drawn walk poses or solid contact holds in "+key)
		if character in [1,3]:
			var actor: String = FighterEntrance.NAMES[character]
			var info: Dictionary = FighterEntrance.art.fighters[actor]
			var drop := probe.discard_tick(side)
			var launch := probe.discard_pose(side,0)
			var next := probe.discard_pose(side,1)
			check(next.origin.x<launch.origin.x and next.origin.y<launch.origin.y,
				"The discarded prop must leave backward and upward for "+key)
			check(probe.travel_offset(side,entry)<0 and is_zero_approx(probe.travel_offset(side,arrive)),
				"The captain drifted off the conversation mark for "+key)
			check(probe.addressed_frame(side,probe.finish_tick)==int(info.clips.finish[0]),
				"The captain's finish missed the shared cue for "+key)
			if character==1:
				check(drop==line+probe.durations[side],"Hammer released the bag outside his first line ending in "+key)
				var toss: Array = info.clips.throw
				check(probe.addressed_frame(side,drop)==int(toss[0])+int(info.blocking.throw_release),
					"The pouch left on a different drawing in "+key)
				if side==0:
					var returned := probe.addressed_frame(side,probe.speech_ticks[2]+19)
					var empty: Array = info.clips.empty_speak
					check(returned>=int(empty[0]) and returned<int(empty[0])+int(empty[1]),
						"Hammer recovered his discarded bag on the return line in "+key)
			else:
				check(drop>entry and drop<arrive and arrive<line,"Tapper spoke before throwing his stein in "+key)
		if character == 2:
			if side == 0:
				check(entry < line and line < probe.approach_length(side) and arrive == line+probe.durations[0],"Smoke should plant as her opening words end for "+key)
				check(probe.travel_offset(side,line)<probe.travel_offset(side,arrive),"Smoke spoke without crossing the pitch for "+key)
			else:
				check(line>arrive,"Smoke should be grounded before her reply for "+key)
			var motion: Dictionary = FighterEntrance.art.fighters.smoke.blocking
			check(int(motion.dismiss)<int(motion.lift) and int(motion.clear)<int(motion.aloft),"Smoke's cloud outlasted her rise")
		elif character == 5:
			check(probe.travel_offset(side,entry)<0 and is_zero_approx(probe.travel_offset(side,arrive)),"Fillet did not enter before the honing stroke for "+key)
			var release := probe.steel_event(side,"release")
			var stick := probe.steel_event(side,"stick")
			check(release>entry and release<stick and stick<arrive and arrive<line,"Fillet delivered her line before planting the steel for "+key)
			check(stick-release == 10,"The steel should reach the pitch in ten ticks for "+key)
			var rest := probe.steel_pose(side,stick+4)
			check(rest.is_equal_approx(probe.steel_pose(side,stick+16)),"The steel kept vibrating after impact")
			var at_hand := probe.held_steel(side,release)
			var in_flight := probe.steel_pose(side,release)
			check(at_hand.origin.distance_to(in_flight.origin)<.01,"The steel jumped off Fillet's hand for "+key)
			var tip := probe.steel_floor(side)
			var impact := probe.steel_pose(side,stick)*Vector2(EntranceHoningSteel.TIP,0)
			var settled := probe.steel_pose(side,probe.finish_tick+50)*Vector2(EntranceHoningSteel.TIP,0)
			check(tip.distance_to(impact)<.01 and tip.distance_to(settled)<.01,"The steel drifted during the flourish for "+key)
			var x := probe.steel_floor_world(side)
			check(x>minf(probe.frame_zero.players[0].x,probe.frame_zero.players[1].x) and x<maxf(probe.frame_zero.players[0].x,probe.frame_zero.players[1].x),"The steel landed on the wrong side of a fighter for "+key)
			var finish_pose := int(FighterEntrance.art.fighters.fillet.clips.finish[0])
			check(probe.addressed_frame(side,probe.finish_tick-1)<finish_pose and probe.addressed_frame(side,probe.finish_tick)==finish_pose,"Fillet drew before the shared cue for "+key)
	if probe.chosen == [5,5]:
		check(probe.steel_floor_world(0)>probe.steel_floor_world(1),"The mirror steels landed in the same place")

func verify_keep_ups(probe: FighterEntrance,side: int,key: String) -> void:
	var info: Dictionary = FighterEntrance.art.fighters.shark
	var block: Dictionary = info.blocking
	var entry: int = probe.entries[side]
	var first := entry+probe.arrival_length(side)
	var knee := Vector2(block.knee[0],block.knee[1])
	check(side==0 or probe.addressed_frame(side,entry-1)==-1,"Shark appeared before his entrance in "+key)
	var previous_x := -INF
	for age in probe.approach_length(side)+int(block.scoop)+1:
		var ground := probe.ball_pose(side,entry+age).origin
		check(ground.x>=previous_x and is_equal_approx(ground.y,-float(block.radius)),
			"The ball left Shark's ground dribble in "+key)
		previous_x = ground.x
	for contact: Array in block.toe_lift:
		var scoop_tick := entry+probe.approach_length(side)+int(contact[0])
		check(probe.ball_pose(side,scoop_tick).origin.distance_to(Vector2(contact[1],contact[2]))<.01,
			"Ball slipped off the lifting toe in "+key)
	check(probe.ball_pose(side,first).origin.distance_to(knee)<.01,"Toe flick missed the first knee contact in "+key)
	var peak := knee.y
	var contacts := 0
	var previous := knee
	for t in range(first,probe.finish_tick):
		var phase := probe.keep_clock(side,t)
		var ball := probe.ball_pose(side,t).origin
		var pose: Array = info.clips[probe.shark_expression(side,t)]
		var drawable := probe.addressed_frame(side,t)
		check(drawable==int(pose[0])+posmod(floori(phase*int(pose[1])+.00001),int(pose[1])),
			"Shark's dialogue changed the juggling phase for "+key)
		check(ball.distance_to(previous)<9.0 and ball.y<=knee.y+.01,
			"The ball jumped or dropped through the knee for "+key)
		previous = ball
		peak = minf(peak,ball.y)
		if t==first or floori(phase)>floori(probe.keep_clock(side,t-1)): contacts+=1
	check(contacts>=2 and knee.y-peak>58,"Shark did not keep the ball up throughout the exchange for "+key)
	check(probe.addressed_frame(side,probe.finish_tick)==int(info.clips.finish[0])
		and probe.ball_pose(side,probe.finish_tick).origin.distance_to(knee)<.01,
		"Shark's last setup touch missed the shared finish in "+key)
	var kick := probe.finish_tick+int(block.kick)
	var launch := probe.ball_pose(side,kick).origin
	check(launch.distance_to(Vector2(block.kick_point[0],block.kick_point[1]))<.01,"Ball separated from kicking boot in "+key)
	var ground_roll := probe.ball_pose(side,kick+32).origin
	var gap := absf(probe.frame_zero.players[1-side].x-probe.frame_zero.players[side].x)*float(FighterEntrance.art.unit)/100
	check(ground_roll.x>gap+float(FighterEntrance.art.front_boot[FighterEntrance.NAMES[probe.chosen[1-side]]])
		and is_equal_approx(ground_roll.y,-float(block.radius)),"Shark's pass did not clear the opponent's boots in "+key)

func verify_guard_handoff(probe: FighterEntrance) -> void:
	var beats: Array = MatchCeremony.script().beatSeconds
	for pair in [[2,5],[5,2],[3,1],[1,3],[4,0],[0,4]]:
		probe.start(pair,0,false)
		# Exercise both a local start and a peer arriving partway through guard.
		probe.guard_origin = 0 if pair[0] == 2 else 37
		probe.guard_tick = probe.guard_origin
		var age := probe.end_tick-probe.finish_tick
		var previous := []
		for id: int in pair:
			var info: Dictionary = FighterEntrance.art.fighters[FighterEntrance.NAMES[id]]
			previous.append(probe.guard_origin+age-int(info.blocking.guard_start))
		for beat in beats.size():
			for tick in range(ceili(float(beats[beat])*60.0)+1):
				probe.countdown_pose(beat,tick/60.0)
				for side in 2:
					var info: Dictionary = FighterEntrance.art.fighters[FighterEntrance.NAMES[pair[side]]]
					var now := probe.stance_clock(info,age)
					check(now>=int(previous[side]) and now-int(previous[side])<=2,
						"Guard moved backward or skipped an exposure during the countdown")
					previous[side] = now
		for side in 2:
			var info: Dictionary = FighterEntrance.art.fighters[FighterEntrance.NAMES[pair[side]]]
			check(int(previous[side])%int(info.clips.guard[1])==0,"Guard missed the playable stance")
			if pair[side] == 2:
				check(is_zero_approx(probe.smoke_height(info,age,previous[side])),
					"Smoke jumped vertically at frame zero")
		probe.stop()

func verify_recording_slot(probe: FighterEntrance, id: String) -> AudioStream:
	var stream := probe.recorded(id)
	var path := FighterEntrance.DIRECTORY+"voices/"+id+".ogg"
	if ResourceLoader.exists(path):
		check(stream!=null and stream.resource_path==path and stream.get_length()>0,"Invalid supplied recording "+id)
	else:
		check(stream==null,"An empty recording slot produced audio for "+id)
	return stream

func verify_playback(player: AudioStreamPlayer, expected: AudioStream, cue: String) -> void:
	if expected == null:
		check(not player.playing and player.stream==null,"Empty recording slot played during "+cue)
	else:
		check(player.stream==expected,"Incorrect recording for "+cue)

func run(runtime: SceneTree, subject: Control) -> int:
	tree = runtime
	game = subject
	verify_entrance_roster()
	game.motion.instant = false
	game.choose_activity("local")
	game.confirm_sides()
	game.menus.selection.choose_fighter(0, 2)
	game.menus.selection.choose_fighter(1, 5)
	await game.wait_for_menu_motion()
	key(KEY_J, true)
	game.confirm_selection()
	check(game.screen == "entry" and game.match_entry.phase == "loading", "Selection skipped the loading screen")
	var before: int = game.model.state_hash()
	game._physics_process(1.0 / 60.0)
	check(game.model.state_hash() == before and game.read_input(0) == 0, "Loading accepted combat input or advanced the clock")
	await wait_for_phase("intro")
	var entry: MatchEntry = game.match_entry
	entry.set_process(false)
	check(entry.load_progress == 1.0 and entry.characters == [2, 5], "Prepared the wrong matchup")
	var first_variant := entry.exchange_variant
	var shot := entry.entrance
	var field: Dictionary = shot.field.duplicate()
	var marks := [shot.mark(0),shot.mark(1)]
	check(shot.chosen == [2,5] and shot.exchange == FighterEntrance.lines["smoke-fillet"][first_variant],"Addressed the wrong rival")
	check(shot.addressed_frame(1,shot.entries[1]-1)<0 and shot.addressed_frame(1,shot.entries[1])>=0,"B appeared before the reply entrance")
	var smoke: Dictionary = FighterEntrance.art.fighters.smoke
	check(smoke.frames[shot.addressed_frame(0,0)] != smoke.frames[shot.addressed_frame(0,12)],"Smoke did not step out of the bank")
	check(not entry.music_allowed and game.fighter_music.current_character == -1 and not shot.announcer.playing,"An entrance started music or the announcer early")
	for turn in 3:
		var t := shot.speech_ticks[turn]
		entry._process(t/60.0-entry.elapsed+.0001)
		check(shot.speaker_turn==turn and not shot.exchange[turn].is_empty(),"Missing dialogue caption on turn "+str(turn))
		verify_playback(shot.voice,shot.recorded(shot.ids[turn]),shot.ids[turn])
		check(shot.field==field and marks==[shot.mark(0),shot.mark(1)],"Composition changed for a speaker")
		if turn==1:
			check(t>=shot.entries[1]+shot.arrival_length(1),"B spoke before finishing entrance")
		if turn==2:
			check(t>shot.speech_ticks[1]+shot.durations[1],"A interrupted the reply")
	var idle_t: int = shot.entries[1]+24
	var idle_poses := {}
	for t in range(idle_t,shot.speech_ticks[1]):
		idle_poses[smoke.frames[shot.addressed_frame(0,t)]] = true
	check(idle_poses.size() >= 2 and idle_poses.size() <= 3,"Smoke's listening hold lost its costume exposures")
	entry._process(shot.finish_tick/60.0-entry.elapsed+.0001)
	for side in 2:
		var info: Dictionary = FighterEntrance.art.fighters[FighterEntrance.NAMES[shot.chosen[side]]]
		check(shot.addressed_frame(side,shot.finish_tick)==int(info.clips.finish[0]),"The joint finish started on different ticks")
	check(not entry.music_allowed and shot.speaker_turn==-1,"Music or dialogue overlapped the joint finish")
	entry._process(shot.end_tick/60.0-entry.elapsed+.0001)
	check(shot.visible and not shot.feet[0].playing and not shot.feet[1].playing and not shot.voice.playing,"The two settled bodies or Foley did not park")
	check(entry.music_allowed and game.fighter_music.current_character>=0,"Theme missed the first countdown cue")
	check(entry.past_exchanges.get("smoke-fillet",-1) == 1-first_variant, "A rematch would immediately repeat its exchange")
	check(entry.phase == "opening" and entry.beat == 0, "First opening phrase is missing")
	for beat in 3:
		check(entry.phase == "opening" and entry.beat == beat, "Opening order is not phrase, phrase, numbered call")
		var cue: String = ["stands","guilds","round-1"][beat]
		verify_playback(shot.announcer,shot.recorded("announcer-"+cue),cue)
		game._physics_process(1.0 / 60.0)
		check(game.model.state_hash() == before, "Opening changed health, timer or combat buffers")
		entry._process(float(MatchCeremony.script().beatSeconds[beat]) + 0.01)
	check(game.screen == "play" and entry.phase == "release" and game.model.frame() == 0, "Release call did not unlock frame zero")
	verify_playback(shot.announcer,shot.recorded("announcer-release"),"release")
	check(game.input_release_required and game.read_input(0) == 0, "Held intro button leaked into combat")
	check(game.play_root.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_INHERITED, "Match controls stayed disabled after entry")
	game.arena.refresh(game.model,game.model.state(),false,false)
	for side in 2:
		var native_root: Vector2 = game.arena.sprites[side].global_position
		check((shot.global_position+shot.mark(side)).distance_to(native_root)<2.0,"Pitch mark moved at gameplay handoff")
	check(game.arena.entrance_steels.size()==1,"The embedded steel did not cross the handoff to the live pitch")
	check(shot.guard_tick%shot.clip_length(0,"guard")==0,"Countdown left the shared guard seam")
	key(KEY_J, false)
	game._physics_process(1.0 / 60.0)
	check(game.model.frame() == 1 and game.model.state().players[0].move == -1, "Combat did not begin cleanly after release")
	entry._process(entry.release_seconds() + 0.01)
	# Replaying a draw at 0–0, the second Scrum and Final Down all skip the preamble.
	for number in [1, 2, 3]:
		game.round_number = number
		game.begin_match_entry(true)
		check(entry.phase == "opening" and entry.beat == 2 and not shot.visible and entry.asset_paths.is_empty(), "Repeated Scrum replayed the entrance or full call")
		check(shot.headline == MatchCeremony.round_call(number).to_upper(), "Repeated Scrum announced the wrong score")
		entry._process(0.84)
		check(entry.phase == "opening", "Repeated round released before the call was legible")
		entry._process(0.02)
		check(game.screen == "play" and entry.phase == "release", "Repeated round delayed live input")
		entry._process(0.56)
		check(entry.phase == "hidden", "Repeated release lettering stayed over gameplay")
	game.round_number = 1
	entry.set_process(true)
	# A held Select cannot skip the intro it just opened. A new press can.
	game.go_home()
	game.choose_activity("local")
	game.confirm_sides()
	await game.wait_for_menu_motion()
	key(KEY_ENTER, true)
	game.confirm_selection()
	await wait_for_phase("intro")
	key(KEY_ENTER, true)
	check(entry.phase == "intro", "Held menu confirm skipped the character introduction")
	key(KEY_ENTER, false)
	key(KEY_ENTER, true)
	key(KEY_ENTER, false)
	check(entry.phase == "opening" and entry.beat == 0, "Fresh skip did not preserve the full opening sequence")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	await game.wait_for_menu_motion()
	check(game.screen == "fighters" and entry.phase == "hidden", "Cancel left an orphaned intro or failed to restore selection")
	check(not shot.announcer.playing and not shot.voice.playing and shot.assets.is_empty(),"Cancel retained voice or presentation textures")
	game.confirm_selection()
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	await tree.create_timer(0.7).timeout
	check(game.screen == "fighters" and game.model.frame() == 0, "Canceled loading later reopened combat")
	check(MatchCeremony.round_call(1) == "1st Scrum" and MatchCeremony.round_call(2) == "2nd Scrum" and MatchCeremony.round_call(3) == "Final Down", "Numbered calls do not match the chosen names")
	verify_local_match()
	await verify_online_gates()
	await verify_connected_scorecard()
	game.characters = [0, 1]
	game.round_number = 1
	game.match_score.reset()
	game.reset_round()
	game.go_home()
	await game.wait_for_menu_motion()
	game.motion.instant = true
	game.finish_menu_motion()
	await tree.process_frame
	print("Godot match entry: ", failures, " failures; real loading, locked field, three captioned turns, optional recordings, simultaneous finish, music/countdown cue, full and abbreviated calls, skip/cancel, input isolation, first-to-two, draw replay, Final Down, match records, instant rematches, peer readiness/generations")
	return failures

func knockout_data(model: CombatModel, fighters: Array) -> Dictionary:
	var data: Dictionary = model.data().duplicate(true)
	for fighter in fighters:
		var move: Dictionary = data.characters[fighter].moves[0]
		move.damage = 1000
		move.startup = 5
		move.reach = 50000
		move.hitstop = 0
		# Match lifecycle fixture uses its authored full-stage probe, not roster hit tracks.
		move.hitboxTimeline = {"multiHit": false, "keys": []}
	return data

func settle_knockout() -> void:
	var score: Array = game.match_score.wins.duplicate()
	var remaining: int = game.model.state().knockoutTime
	check(remaining == 48, "Lethal contact did not start the finish")
	game._process(0.0)
	check(game.screen == "play" and game.match_score.wins == score, "Score obscured the finishing hit")
	for tick in remaining: game.model.step(0, 0)
	if int(game.model.state().winner) != 2:
		game._process(0.0)
		check(game.screen == "play" and game.match_score.wins == score, "Score covered the fall")
		for tick in 400:
			if game.model.core.read_value(-1, 41): break
			game.model.step(0, 0)
		check(bool(game.model.core.read_value(-1, 41)), "Victory did not finish")
	game._process(0.0)

func verify_local_match() -> void:
	game.motion.instant = true
	var original: Dictionary = game.model.data()
	game.model.load_data(knockout_data(game.model, [0, 1]))
	game.go_home()
	game.choose_activity("local")
	game.confirm_sides()
	for p in 2: game.menus.selection.choose_fighter(p, p)
	game.confirm_selection()
	for _tick in 5: game.model.step(16, 0)
	settle_knockout()
	check(game.match_score.wins == [1, 0] and game.round_number == 2 and game.model.frame() == 0, "First win did not reset fighters for 2nd Scrum")
	for _tick in 5: game.model.step(0, 16)
	settle_knockout()
	check(game.match_score.wins == [1, 1] and game.round_number == 3 and game.screen == "play", "1–1 did not advance to Final Down")
	for _tick in 5: game.model.step(16, 16)
	check(game.model.state().winner == 2, "Draw fixture did not trade")
	settle_knockout()
	check(game.match_score.wins == [1, 1] and game.round_number == 3 and game.model.frame() == 0, "Draw did not replay Final Down without awarding a win")
	for _tick in 5: game.model.step(16, 0)
	settle_knockout()
	check(game.screen == "results" and game.match_score.wins == [2, 1] and game.match_score.match_wins == [1, 0], "Deciding Scrum did not award one complete match")
	game.finish_scrum(game.model.state())
	check(game.match_score.match_wins == [1, 0], "Repeated outcome awarded a second match")
	# Exercise the normal full-motion path. Rematch should require zero presentation ticks.
	game.motion.instant = false
	game.menu_action("rematch")
	check(game.round_number == 1 and game.match_score.wins == [0, 0] and game.screen == "play" and not game.changing_layers() and game.match_entry.phase == "hidden", "Instant rematch replayed the introduction or retained the Scrum score")
	check(game.model.frame() == 0 and game.match_score.match_wins == [1, 0], "Rematch lost the set record or advanced combat")
	game.motion.instant = true
	for scrum in 2:
		for tick in 5: game.model.step(0, 16)
		settle_knockout()
	check(game.match_score.wins == [0, 2] and game.match_score.match_wins == [1, 1], "Second winner was not credited to P2")
	check(game.menus.results.records[0].text == "1" and game.menus.results.records[1].text == "1" and game.menus.results.scrums[0].text == "0" and game.menus.results.scrums[1].text == "2", "Scorecard mixed Scrum wins with match wins")
	game.menu_action("results_fighters")
	game.menu_back()
	check(game.screen == "results" and game.match_score.match_wins == [1, 1], "Backing out of a fighter change lost the set")
	game.menu_action("results_home")
	check(game.screen == "home" and game.match_score.match_wins == [0, 0], "Main Menu did not end the set")
	game.model.load_data(original)
	game.go_home()
	game.motion.instant = false

func verify_online_gates() -> void:
	var host := NativePeer.new()
	var client := NativePeer.new()
	var host_model := CombatModel.new()
	var client_model := CombatModel.new()
	var fixture := knockout_data(host_model, [0, 4])
	host_model.load_data(fixture)
	client_model.load_data(fixture)
	for peer in [host, client]:
		peer.manual_presentation = true
		tree.root.add_child(peer)
	var socket := PacketPeerUDP.new()
	check(socket.bind(0) == OK, "Could not reserve readiness-test port")
	var port := socket.get_local_port()
	socket.close()
	check(host.begin(host_model, true, "127.0.0.1", port, 0, false) == OK, "Readiness host failed")
	check(client.begin(client_model, false, "127.0.0.1", port, 4, true) == OK, "Readiness client failed")
	for _i in 300:
		if host.phase == "intro" and client.phase == "intro": break
		await tree.create_timer(0.01).timeout
	check(host.phase == "intro" and client.phase == "intro", "Handshake did not prepare both presentations")
	check(host.intro_variant == client.intro_variant, "Online peers selected different exchanges")
	host.finish_intros()
	for _i in 5:
		host.tick(16)
		client.tick(64)
		await tree.create_timer(0.01).timeout
	check(host.session == null and client.session == null and host_model.frame() == 0 and client_model.frame() == 0, "Faster intro allowed early combat")
	client.finish_intros()
	for _i in 300:
		if host.phase == "countdown" and client.phase == "countdown": break
		await tree.create_timer(0.01).timeout
	check(host.phase == "countdown" and client.phase == "countdown", "Both-ready did not start the opening")
	host.finish_countdown()
	await tree.create_timer(0.05).timeout
	host.tick(16)
	client.tick(64)
	check(host.session == null and client.session == null and host_model.frame() == 0, "One countdown released the match before the other finished")
	client.finish_countdown()
	for _i in 300:
		if host.session != null and client.session != null: break
		await tree.create_timer(0.01).timeout
	check(host.phase == "live" and client.phase == "live" and host_model.state_hash() == client_model.state_hash(), "Release did not create matching frame-zero sessions")
	for _i in 8:
		host.tick(0)
		client.tick(0)
		await tree.create_timer(0.01).timeout
	check(host_model.frame() > 0 and host_model.state_hash() == client_model.state_hash(), "Readiness handshake broke subsequent combat parity")
	await network_scrum(host, client, 0)
	check(host.score.wins == [1, 0] and client.score.wins == [1, 0], "Online first win did not agree")
	await next_network_scrum(host, client)
	await network_scrum(host, client, 1)
	check(host.score.wins == [1, 1] and client.score.next_number() == 3, "Online 1–1 did not produce Final Down")
	await next_network_scrum(host, client)
	# Let the client receive and offer the completed match before the host confirms it.
	await network_scrum(host, client, 0, true)
	client.request_rematch()
	for tick in 60:
		if not host.offered_score.is_empty(): break
		await tree.create_timer(0.01).timeout
	check(host.phase == "live" and host.offered_score == [2, 1], "Early rematch offer did not wait for the host's confirmed win")
	check(host.confirm_result() and host.phase == "result" and client.phase == "result", "Online deciding win did not finish both matches")
	check(not host.confirm_result() and host.score.match_wins == [1, 0] and client.score.match_wins == [1, 0], "Confirmed result was counted twice")
	await verify_network_rematch(host, client, client)
	await network_scrum(host, client, 1)
	await next_network_scrum(host, client)
	await network_scrum(host, client, 1)
	check(host.score.wins == [0, 2] and host.score.match_wins == [1, 1] and client.score.match_wins == [1, 1], "Online rematch failed to credit the other player")
	await verify_network_rematch(host, client, host)
	host.close()
	client.close()
	host.queue_free()
	client.queue_free()

func verify_network_rematch(host: NativePeer, client: NativePeer, first: NativePeer) -> void:
	var other := host if first == client else client
	var previous := host.generation
	var record := host.score.match_wins.duplicate()
	first.request_rematch()
	first.request_rematch()
	for tick in 60:
		if not other.offered_score.is_empty(): break
		await tree.create_timer(0.01).timeout
	check(host.phase == "result" and client.phase == "result" and other.offered_score == host.score.wins and not other.rematch_requested, "One player unilaterally started an online rematch")
	check(not host.tick(16) and not client.tick(0), "Completed match kept simulating while players were deciding")
	other.request_rematch()
	for tick in 120:
		if host.phase == "live" and client.phase == "live": break
		await tree.create_timer(0.01).timeout
	check(host.phase == "live" and client.phase == "live" and host.generation == previous + 1 and client.generation == host.generation, "Mutual rematch did not start both sides on a new generation")
	var fresh := CombatModel.new()
	fresh.load_data(host.model.data())
	fresh.reset([0, 4])
	check(host.model.frame() == 0 and host.model.state_hash() == fresh.state_hash() and client.model.state_hash() == fresh.state_hash(), "Online rematch retained combat state or changed the fighters")
	check(host.score.wins == [0, 0] and client.score.wins == [0, 0] and host.score.match_wins == record and client.score.match_wins == record, "Online rematch lost the match record or carried the Scrum score")
	host.handle_message({"type": "rematch_offer", "generation": previous, "score": [2, 0]})
	check(host.active and host.offered_score.is_empty(), "A prior game's rematch offer carried into the next game")

func network_scrum(host: NativePeer, client: NativePeer, winner: int, defer_host_result := false) -> void:
	for _i in 300:
		if client.phase in ["intermission", "result"] and (host.phase in ["intermission", "result"] or (defer_host_result and host.confirmed_winner() >= 0)): return
		host.tick(16 if winner == 0 else 0)
		client.tick(16 if winner == 1 else 0)
		if not defer_host_result and host.confirmed_winner() >= 0: host.confirm_result()
		if client.confirmed_winner() >= 0: client.confirm_result()
		await tree.create_timer(0.01).timeout
	check(false, "Online Scrum failed to confirm: " + host.error + " / " + client.error)

func next_network_scrum(host: NativePeer, client: NativePeer) -> void:
	var previous := host.generation
	host.finish_intermission()
	await tree.create_timer(0.03).timeout
	check(host.generation == previous and client.generation == previous, "A single intermission completion reset the round early")
	client.finish_intermission()
	for _i in 300:
		if host.phase == "intro" and client.phase == "intro": break
		await tree.create_timer(0.01).timeout
	check(host.generation == previous + 1 and client.generation == host.generation and host.model.frame() == 0 and client.model.frame() == 0, "Next Scrum did not prepare a shared fresh generation")
	var before := host.model.state_hash()
	host.handle_message({"type":"input", "generation":previous, "frame":0, "input":16})
	check(host.active and host.error.is_empty() and host.model.state_hash() == before, "Delayed old-round input contaminated the new Scrum")
	host.finish_intros()
	client.finish_intros()
	for _i in 300:
		if host.phase == "countdown" and client.phase == "countdown": break
		await tree.create_timer(0.01).timeout
	host.finish_countdown()
	client.finish_countdown()
	for _i in 300:
		if host.phase == "live" and client.phase == "live": return
		await tree.create_timer(0.01).timeout
	check(false, "Next Scrum did not release")

func verify_connected_scorecard() -> void:
	game.motion.instant = true
	var original: Dictionary = game.model.data()
	var fixture := knockout_data(game.model, [0, 4])
	game.model.load_data(fixture)
	game.go_home()
	game.choose_activity("online")
	game.menus.selection.choose_fighter(0, 0)
	game.confirm_selection()
	var socket := PacketPeerUDP.new()
	check(socket.bind(0) == OK, "No free scorecard test port")
	var port := socket.get_local_port()
	socket.close()
	game.port.value = port
	game.start_network(true)
	var guest := NativePeer.new()
	var guest_model := CombatModel.new()
	guest_model.load_data(fixture)
	tree.root.add_child(guest)
	check(guest.begin(guest_model, false, "127.0.0.1", port, 4) == OK, "Could not join scorecard match")
	for side in 2:
		for tick in 700:
			if game.screen == "results" and guest.phase == "result": break
			game.connection.tick(16 if side == 0 else 0)
			guest.tick(16 if side == 1 else 0)
			guest.confirm_result()
			await tree.create_timer(0.01).timeout
		check(game.screen == "results" and game.menus.results.winner_side.text == "P%d WINS" % (side+1), "Online scorecard did not show the confirmed winner")
		game.menu_action("rematch")
		check(game.menus.buttons.rematch.disabled and game.menus.results.status.text.contains("Waiting") and game.menus.buttons.results_home.has_focus(), "Pending online rematch did not expose its status and exit")
		if side == 0:
			guest.request_rematch()
			for tick in 120:
				if game.screen == "play" and guest.phase == "live": break
				await tree.create_timer(0.01).timeout
			check(game.screen == "play" and game.match_entry.phase == "hidden" and game.round_number == 1 and game.match_score.wins == [0, 0], "Accepted online rematch did not return directly to play")
	guest.close()
	for tick in 180:
		if not game.connection.active: break
		await tree.create_timer(0.01).timeout
	check(game.screen == "results" and not game.connection.active and game.menus.results.status.text.contains("left") and game.menus.buttons.rematch.disabled, "Peer departure discarded the completed scorecard or left a live rematch button")
	check(game.match_score.match_wins == [1, 1] and game.menus.results.records[0].text == "1" and game.menus.results.records[1].text == "1", "Disconnect lost the displayed match record")
	game.menu_action("results_home")
	check(game.screen == "home" and game.match_score.match_wins == [0, 0], "Main Menu did not close the online set")
	guest.queue_free()
	game.model.load_data(original)
