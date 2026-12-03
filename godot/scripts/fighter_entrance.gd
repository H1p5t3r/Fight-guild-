class_name FighterEntrance
extends Control

const DIRECTORY := "res://assets/entrances/"
const NAMES := ["anvil", "hammer", "smoke", "tapper", "shark", "fillet"]
const SPEAKERS := [0, 1, 0]
static var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/pitch_entrances.json"))
static var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/entrance_dialogue.json"))
static var caption_timing: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/entrance_caption_timing.json"))
var assets := {}
var audio_settings: CombatAudio
var feet: Array[AudioStreamPlayer] = []
var footsteps: Array[AudioStreamPlayer] = []
var voice := AudioStreamPlayer.new()
var announcer := AudioStreamPlayer.new()
var streams := {}
var chosen := [0, 1]
var colors := [0, 0]
var actor_layers: Array[Node2D] = []
var foreground := Node2D.new()
var exchange: Array = []
var ids: Array[String] = []
var speech_ticks: Array[int] = []
var durations: Array[int] = []
var gesture_timing: Array[PackedFloat32Array] = []
var entries := [0, 0]
var finish_tick := 0
var end_tick := 0
var guard_tick := 0
var guard_origin := 0
var countdown_target := 0
var countdown_progress := 0.0
var guard_blend := 1.0
var embedded := [false,false]
var tick := -1
var speaker_turn := -1
var reduced := false
var stage := 0
var frame_zero := {"players":[{"x":42000,"y":0},{"x":58000,"y":0}]}
var field := {}
var headline := ""
var note := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for side in 2:
		var actor := Node2D.new()
		add_child(actor)
		actor_layers.append(actor)
		actor.draw.connect(draw_actor_layer.bind(actor, side))
	add_child(foreground)
	foreground.draw.connect(draw_foreground)
	feet.assign([AudioStreamPlayer.new(), AudioStreamPlayer.new()])
	footsteps.assign([AudioStreamPlayer.new(), AudioStreamPlayer.new()])
	for player: AudioStreamPlayer in feet + footsteps + [voice, announcer]:
		if AudioServer.get_bus_index("Combat") >= 0: player.bus = "Combat"
		add_child(player)
	resized.connect(frame_field)
	frame_field()
	hide()

func frame_field() -> void:
	if size.x > 0 and size.y > 0:
		field = ArenaStage.camera(frame_zero, size)
		queue_redraw()

func set_field(state: Dictionary) -> void:
	stage = int(state.get("stage", 0))
	frame_zero = {"players":[{"x":state.players[0].x,"y":state.players[0].y},{"x":state.players[1].x,"y":state.players[1].y}]}
	frame_field()

static func pair_id(pair: Array) -> String:
	return "%s-%s" % [NAMES[pair[0]], NAMES[pair[1]]]

static func clip_id(pair: Array, take: int, turn: int) -> String:
	return "%s-%s-%s" % [pair_id(pair), "ab"[take], ["p1","p2","p1-return"][turn]]

static func asset_paths(pair: Array) -> Array[String]:
	var paths: Array[String] = []
	for character: int in pair:
		var actor: String = NAMES[character]
		if paths.has(DIRECTORY+"pitch/"+actor+"-in.wav"): continue
		for page in int(art.fighters[actor].pages):
			paths.append(DIRECTORY+"pitch/%s-%02d.webp" % [actor,page])
		for suffix in ["-in.wav","-out.wav"]: paths.append(DIRECTORY+"pitch/"+actor+suffix)
	if 2 in pair:
		paths.append(FighterArt.DIRECTORY+str(FighterArt.sheet(2,"idle_smoke").file))
		paths.append(DIRECTORY+"pitch/smoke-bank.webp")
		paths.append(DIRECTORY+"pitch/smoke-step.wav")
	if 5 in pair: paths.append(DIRECTORY+"pitch/fillet-steel.wav")
	if 1 in pair:
		paths.append(DIRECTORY+"pitch/hammer-bag.webp")
		paths.append(DIRECTORY+"pitch/hammer-toss.wav")
	if 3 in pair: paths.append(DIRECTORY+"pitch/tapper-stein.webp")
	if 4 in pair:
		paths.append(DIRECTORY+"ball.webp")
		paths.append(DIRECTORY+"pitch/shark-knee.wav")
	return paths

func asset(file: String) -> Resource:
	var path := DIRECTORY + file
	if not assets.has(path): assets[path] = load(path)
	return assets[path]

func recorded(id: String) -> AudioStream:
	if not streams.has(id):
		var path := DIRECTORY + "voices/" + id + ".ogg"
		streams[id] = load(path) if ResourceLoader.exists(path) else null
	return streams[id]

func play_sound(player: AudioStreamPlayer, stream: AudioStream, offset: float, db: float) -> void:
	player.stop()
	player.stream = null
	if stream == null or offset >= stream.get_length(): return
	if audio_settings != null and (not audio_settings.enabled or audio_settings.volume <= 0.0): return
	player.stream = stream
	player.volume_db = linear_to_db(audio_settings.volume if audio_settings != null else .65) + db
	player.play(maxf(offset,0.0))

func stop_actors() -> void:
	for player: AudioStreamPlayer in feet + footsteps + [voice]:
		player.stop()
		player.stream = null

func stop() -> void:
	stop_actors()
	announcer.stop()
	announcer.stream = null
	streams.clear()
	assets.clear()
	headline = ""
	note = ""
	hide()

func notify_call(id: String) -> void:
	play_sound(announcer, recorded("announcer-"+id), 0.0, 1.0)

func clip_length(side: int, clip: String) -> int:
	return int(art.fighters[NAMES[chosen[side]]].clips[clip][1])

func walk_ticks(side: int) -> int:
	var cycle := clip_length(side,"walk")
	if chosen[side] == 2 or (chosen[side] == 5 and side == 0):
		return floori(cycle / 2.0)
	return cycle

func approach_length(side: int) -> int:
	if chosen[side] == 2:
		if side == 0:
			return int(art.fighters.smoke.blocking.first_words) + durations[0] - clip_length(side,"arrive")
		return walk_ticks(side) + clip_length(side,"gather")
	if chosen[side] == 5: return walk_ticks(side) + clip_length(side,"step_in")
	return walk_ticks(side)

func arrival_length(side: int) -> int:
	return approach_length(side) + clip_length(side,"arrive")

func gather_frame(side: int, age: int) -> int:
	var length := clip_length(side,"gather")
	var room := maxi(1,approach_length(side)-walk_ticks(side))
	var elapsed := maxi(0,age-walk_ticks(side))
	# A longer line holds on two planted feet. Only very short supplied audio
	# has to fit the closing half-step into fewer ticks.
	return mini(length-1,floori(elapsed*float(length)/mini(room,length)))

func start(pair: Array, take: int, reduce_motion: bool) -> void:
	chosen = pair.duplicate()
	for side in actor_layers.size(): actor_layers[side].material = FighterColors.material_for(chosen[side], colors[side])
	reduced = reduce_motion
	exchange = lines[pair_id(pair)][take]
	headline = ""
	note = ""
	ids.clear()
	durations.clear()
	gesture_timing.clear()
	for turn in 3:
		var id := clip_id(pair,take,turn)
		var stream := recorded(id)
		ids.append(id)
		var timing: Dictionary = caption_timing[id]
		# get_length returns a float. A recording ending on an exact tick
		# can round a fraction of a sample past it when converted to seconds.
		var frames := ceili(stream.get_length()*60.0-.0001) if stream else int(timing.frames)
		durations.append(maxi(frames,52))
		# The caption has its own duration and acting accents. A delivered
		# recording sets its own duration when it occupies this cue.
		var accents: String = timing.accents if stream == null else ""
		var cumulative := PackedFloat32Array([0.0])
		for t in durations[-1]:
			var accented := accents.is_empty() or (int(t/3) < accents.length() and accents[int(t/3)] == "1")
			cumulative.append(cumulative[-1] + (1.0 if accented else .42))
		gesture_timing.append(cumulative)
	entries[0] = 0
	var opening_line := int(art.fighters.smoke.blocking.first_words) if pair[0] == 2 else arrival_length(0) + 5
	speech_ticks.assign([opening_line, 0, 0])
	entries[1] = speech_ticks[0] + durations[0] + 10
	speech_ticks[1] = int(entries[1]) + arrival_length(1) + 5
	speech_ticks[2] = speech_ticks[1] + durations[1] + 13
	finish_tick = speech_ticks[2] + durations[2] + 10
	end_tick = finish_tick + maxi(clip_length(0,"finish"),clip_length(1,"finish")) + 4
	tick = -1
	guard_tick = 0
	guard_origin = 0
	countdown_target = 0
	countdown_progress = 0.0
	guard_blend = 1.0
	embedded.assign([false,false])
	speaker_turn = -1
	accessibility_name = "%s and %s enter the pitch." % [CombatModel.CHARACTERS[pair[0]],CombatModel.CHARACTERS[pair[1]]]
	frame_field()
	show()
	advance(0.0)

func finish() -> void:
	stop_actors()
	tick = end_tick
	speaker_turn = -1
	queue_redraw()

func countdown_pose(beat: int, seconds: float) -> void:
	# Fit whole guard cycles between the PA cue and release. The last rendered
	# stance lands on the exact neutral key that starts the simulation.
	var beats: Array = MatchCeremony.script().beatSeconds
	var clock := minf(seconds,float(beats[beat]))
	var total := 0.0
	for i in beats.size():
		total += float(beats[i])
		if i < beat: clock += float(beats[i])
	var period := clip_length(0,"guard")
	countdown_target = roundi((guard_origin+total*60)/period)*period
	countdown_progress = clampf(clock/total,0,1)
	guard_tick = floori(lerpf(guard_origin,countdown_target,countdown_progress))
	guard_blend = 1.0-smoothstep(total-.75,total,clock)
	queue_redraw()

func advance(seconds: float) -> void:
	var next := mini(floori(seconds*60.0+.0001),end_tick)
	if next == tick: return
	for side in 2:
		var name_id: String = NAMES[chosen[side]]
		if tick < entries[side] and entries[side] <= next and next < entries[side]+arrival_length(side):
			play_sound(feet[side],asset("pitch/"+name_id+"-in.wav"),(next-entries[side])/60.0,-1.5)
		if chosen[side] == 4:
			var first: int = entries[side]+arrival_length(side)
			if next>=first and next<finish_tick and next-tick<=4:
				var bounce := floori(keep_clock(side,next))
				if tick<first or bounce>floori(keep_clock(side,tick)):
					footsteps[side].pitch_scale = [1.0,1.045,.974][bounce%3]
					play_sound(footsteps[side],asset("pitch/shark-knee.wav"),0,-1.8)
		if chosen[side] == 1:
			var toss := discard_tick(side)
			if tick < toss and toss <= next and next-toss < 12:
				play_sound(footsteps[side],asset("pitch/hammer-toss.wav"),(next-toss)/60.0,-2)
		if chosen[side] == 5:
			if next >= steel_event(side,"stick"): embedded[side] = true
			var start_at: int = entries[side]+approach_length(side)
			if tick < start_at and start_at <= next and next < start_at+clip_length(side,"arrive"):
				play_sound(feet[side],asset("pitch/fillet-steel.wav"),(next-start_at)/60.0,-1.0)
		if chosen[side] in [2,5]:
			var age: int = next-entries[side]
			var previous_age: int = tick-entries[side]
			var contacts: Array[int] = [0,walk_ticks(side)]
			if chosen[side] == 2:
				contacts.append(approach_length(side)+14)
			elif side == 1:
				contacts.insert(1,floori(walk_ticks(side)/2.0))
			for contact in contacts:
				if previous_age < contact and contact <= age and age-contact < 4:
					footsteps[side].pitch_scale = .97 if contact == 0 else 1.045
					if chosen[side] == 2:
						play_sound(footsteps[side],asset("pitch/smoke-step.wav"),0,-5.0)
					elif contact > 0:
						play_sound(footsteps[side],asset("pitch/fillet-in.wav"),0,-4.0)
		if tick < finish_tick and finish_tick <= next and next < finish_tick+clip_length(side,"finish"):
			play_sound(feet[side],asset("pitch/"+name_id+"-out.wav"),(next-finish_tick)/60.0,-2.5)
	speaker_turn = -1
	for turn in 3:
		var age := next-speech_ticks[turn]
		if age < 0 or age >= durations[turn]: continue
		speaker_turn = turn
		if tick < speech_ticks[turn]:
			play_sound(voice,recorded(ids[turn]),age/60.0,1.5)
			accessibility_name = "%s. %s" % [CombatModel.CHARACTERS[chosen[SPEAKERS[turn]]],exchange[turn]]
	tick = next
	queue_redraw()

func addressed_frame(side: int, time: int) -> int:
	var info: Dictionary = art.fighters[NAMES[chosen[side]]]
	var age: int = time-entries[side]
	if age < 0:
		if chosen[side] == 0 and time >= 0: return int(info.clips.walk[0])
		return -1
	var clips: Dictionary = info.clips
	var approach := approach_length(side)
	if age < approach:
		if chosen[side] in [2,5]:
			if age < walk_ticks(side): return int(clips.walk[0])+age
			if chosen[side] == 2:
				var rest := age - walk_ticks(side) - int(clips.gather[1])
				if rest >= 0 and side == 0:
					# She can finish a thought on two feet before her closing step.
					var room := approach-walk_ticks(side)-int(clips.gather[1])
					var phrase := mini(room,int(clips.speak[1]))
					if rest < phrase and phrase >= 15:
						return int(clips.speak[0])+floori(rest*float(clips.speak[1])/phrase)
					return int(clips.idle[0])+posmod(rest-phrase,int(clips.idle[1]))
				return int(clips.gather[0])+gather_frame(side,age)
			return int(clips.step_in[0])+age-walk_ticks(side)
		return int(clips.walk[0])+age%int(clips.walk[1])
	if age < arrival_length(side): return int(clips.arrive[0])+age-approach
	if time >= finish_tick:
		var ending: Array = clips.finish_clean if reduced and clips.has("finish_clean") else clips.finish
		return int(ending[0])+mini(time-finish_tick,int(ending[1])-1)
	if chosen[side] == 4:
		var pose := shark_expression(side,time)
		var loop: Array = clips[pose]
		var phase := floori(keep_clock(side,time)*int(loop[1])+0.00001)
		return int(loop[0])+posmod(phase,int(loop[1]))
	var idle: Array = clips.idle
	var speak: Array = clips.speak
	if chosen[side] == 1:
		var age_throw := time-discard_tick(side)+int(info.blocking.throw_release)
		if age_throw >= 0:
			if age_throw < int(clips.throw[1]): return int(clips.throw[0])+age_throw
			idle = clips.empty_idle
			speak = clips.empty_speak
	# Listening and speaking share a physical anchor. Fit whole loops into each
	# conversational gap, so a line or a joint finish never pops to another pose.
	var first: int = entries[side]+arrival_length(side)
	var last := finish_tick
	for turn in 3:
		if SPEAKERS[turn] != side: continue
		var start_at := speech_ticks[turn]
		var stop_at := start_at + durations[turn]
		if time >= stop_at:
			first = stop_at
		elif time < start_at:
			last = start_at
			break
		else:
			# A spoken accent changes only the registered mouth ink.
			var offset := maxi(0,time-start_at-mini(12,durations[turn]/8))
			if chosen[side] == 0:
				var accents: PackedFloat32Array = gesture_timing[turn]
				var syllable := time-start_at
				if accents[syllable+1]-accents[syllable]<.7: offset = 0
				return int(speak[0])+offset%int(speak[1])
			return int(speak[0])+mini(offset,int(speak[1])-1)
	var span := maxi(1,last-first)
	if span < 15: return int(idle[0])
	var cycles := maxi(1,roundi(span/float(idle[1])))
	return int(idle[0]) + floori((time-first)*cycles*float(idle[1])/span)%int(idle[1])

func mark(side: int) -> Vector2:
	return Vector2(size.x*(.5+(frame_zero.players[side].x/100000.0-float(field.center))*float(field.zoom)),ArenaStage.floor_line(size)+float(field.lift))

func screen_unit() -> float:
	return size.x/1000.0*float(field.zoom)/float(art.unit)

func actor_space(side: int) -> Transform2D:
	var unit := screen_unit()
	return Transform2D(0.0,Vector2(unit if side == 0 else -unit,unit),0,mark(side))

func travel_offset(side: int, time: int) -> float:
	if chosen[side] == 0: return 0.0
	if chosen[side] in [1,3,4]:
		var walk: Array = art.fighters[NAMES[chosen[side]]].blocking.walk_root
		return float(walk[clampi(time-int(entries[side]),0,walk.size()-1)])
	if chosen[side] in [2,5]:
		var block: Dictionary = art.fighters[NAMES[chosen[side]]].blocking
		var age := maxi(0,time-int(entries[side]))
		var walk_end := walk_ticks(side)
		var distance := float(block.full_stride if chosen[side] == 5 and side == 1 else block.half_stride)
		var stop := float(block.arrive_root[0]) if chosen[side] == 2 else 0.0
		if age < walk_end:
			return float(block.walk_root[age])-distance+float(block.gather_root[0])+stop
		if age < approach_length(side):
			var gather := gather_frame(side,age) if chosen[side] == 2 else age-walk_end
			return float(block.gather_root[gather])+stop
		if chosen[side] == 2:
			return float(block.arrive_root[mini(age-approach_length(side),block.arrive_root.size()-1)])
		return 0.0
	return 0.0

# Count whole keep-ups across the entire conversation. The last repetition
# always meets the knee on the shared cue, even with a different recorded line.
func keep_clock(side: int, time: int) -> float:
	var first: int = entries[side]+arrival_length(side)
	var span := maxi(1,finish_tick-first)
	var cycles := maxi(1,roundi(float(span)/clip_length(side,"idle")))
	return (time-first)*float(cycles)/span

func shark_expression(side: int, time: int) -> String:
	for turn in 3:
		var age := time-speech_ticks[turn]
		if SPEAKERS[turn]!=side or age<0 or age>=durations[turn]: continue
		var accents: PackedFloat32Array = gesture_timing[turn]
		if accents[age+1]-accents[age]<.7: return "idle"
		return ["idle","speak","speak_wide","speak_mid","speak","idle"][int(age/3)%6]
	return "idle"

func ball_pose(side: int, time: int) -> Transform2D:
	var block: Dictionary = art.fighters.shark.blocking
	var age: int = maxi(0,time-int(entries[side]))
	var scoop := approach_length(side)+int(block.scoop)
	var first := arrival_length(side)
	var ground := Vector2(float(block.ground_x),-float(block.radius))
	var knee := Vector2(block.knee[0],block.knee[1])
	var kick := Vector2(block.kick_point[0],block.kick_point[1])
	var spin := 0.0
	var center := ground
	if age<scoop:
		# Each pair of points is a measured toe contact in stage coordinates.
		var taps: Array = block.dribble
		for i in range(1,taps.size()):
			var stop: Array = taps[i]
			if age>int(stop[0]): continue
			var start_at: Array = taps[i-1]
			var u := float(age-int(start_at[0]))/(int(stop[0])-int(start_at[0]))
			center.x = lerpf(float(start_at[1]),float(stop[1]),u+.42*u*(1.0-u))
			break
		spin = center.x/float(block.radius)
	elif age<first:
		var lift: Array = block.toe_lift
		var last: Array = lift.back()
		var local := age-approach_length(side)
		if local<int(last[0]):
			for i in range(1,lift.size()):
				var next: Array = lift[i]
				if local>int(next[0]): continue
				var prior: Array = lift[i-1]
				var u := float(local-int(prior[0]))/(int(next[0])-int(prior[0]))
				center = Vector2(prior[1],prior[2]).lerp(Vector2(next[1],next[2]),u)
				break
		else:
			var u := (local-int(last[0]))/float(clip_length(side,"arrive")-int(last[0]))
			center = Vector2(last[1],last[2]).lerp(knee,u)-Vector2.DOWN*(4.0*62*u*(1.0-u))
		spin = ground.x/float(block.radius)+(age-scoop)*.12
	else:
		var finish_age := time-finish_tick
		spin = ground.x/float(block.radius)+(first-scoop)*.12
		spin += (mini(time,finish_tick)-int(entries[side])-first)*.086
		if finish_age<0:
			var u := fposmod(keep_clock(side,time),1.0)
			center = knee+Vector2(7*sin(u*TAU),-4.0*61*u*(1.0-u))
		elif finish_age<int(block.kick):
			var u := finish_age/float(block.kick)
			center = knee.lerp(kick,u)-Vector2.DOWN*(4.0*71*u*(1.0-u))
			spin += finish_age*.12
		else:
			var since := finish_age-int(block.kick)
			var gap := absf(frame_zero.players[1-side].x-frame_zero.players[side].x)*float(art.unit)/100
			var speed := maxf(17.0,(gap+105-kick.x)/18.0)
			center = kick+Vector2(speed*since,0)
			if since<=10:
				var u := since/10.0
				center.y = lerpf(kick.y,ground.y,u)-4.0*14*u*(1.0-u)
			else:
				var u := clampf((since-10)/8.0,0,1)
				center.y = ground.y-4.0*6*u*(1.0-u)
			spin += float(block.kick)*.12+(center.x-kick.x)/float(block.radius)
	return Transform2D(spin,center)

func draw_ball(canvas: CanvasItem, side: int) -> void:
	if tick<entries[side] or tick>=end_tick: return
	var pose := ball_pose(side,tick)
	var radius := float(art.fighters.shark.blocking.radius)
	var home := actor_space(side)
	var proximity := clampf(1.0-(-pose.origin.y-radius)/270.0,0,1)
	canvas.draw_set_transform_matrix(home*Transform2D(0,Vector2(1.0,.22),0,Vector2(pose.origin.x,-1)))
	canvas.draw_circle(Vector2.ZERO,radius*(.4+.6*proximity),Color(.08,.105,.12,.09+.23*proximity),true,-1,true)
	canvas.draw_set_transform_matrix(home*pose)
	canvas.draw_texture_rect(asset("ball.webp"),Rect2(-radius,-radius,2*radius,2*radius),false)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_loose_turf(canvas: CanvasItem, side: int) -> void:
	var block: Dictionary = art.fighters.anvil.blocking
	var elapsed := tick-finish_tick-int(block.unlodge)
	if reduced or elapsed<0 or elapsed>=22: return
	var floor_mark := Vector2(block.floor[0],block.floor[1])
	canvas.draw_set_transform_matrix(actor_space(side))
	for i in 7:
		var t := elapsed-i%4
		if t<0: continue
		var dx := (i%2*2-1)*(.45+.19*i)
		var chip := floor_mark+Vector2((i-3)*2.5+dx*t,minf(0,-9-i%3*3-(1.25+i%4*.37)*t+.16*t*t))
		var scale_factor := 1.0-smoothstep(13,22,elapsed)
		var extent := Vector2(2.6-i%2,.0)*scale_factor
		var bottom := Vector2(.7,2.4)*scale_factor
		canvas.draw_colored_polygon(PackedVector2Array([chip-extent,chip+extent,chip+bottom]),Color("695143") if i%2 else Color("ac8b63"))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func steel_event(side: int, event: String) -> int:
	return int(entries[side])+approach_length(side)+int(art.fighters.fillet.blocking[event])

func steel_floor_world(side: int) -> float:
	var other := 1-side
	var facing := 1.0 if side == 0 else -1.0
	var clearance := float(art.front_boot[NAMES[chosen[other]]])+14.0
	return frame_zero.players[other].x - facing*clearance*100.0/float(art.unit)

func steel_floor(side: int) -> Vector2:
	var facing := 1.0 if side == 0 else -1.0
	return Vector2((steel_floor_world(side)-frame_zero.players[side].x)*float(art.unit)*facing/100.0,0)

func held_steel(side: int, time: int) -> Transform2D:
	var frame := addressed_frame(side,time)
	var trace: Array = art.fighters.fillet.blocking.grips
	var grip: Array = trace[frame]
	return Transform2D(deg_to_rad(float(grip[2])),Vector2(grip[0]+travel_offset(side,time),grip[1]))

func steel_pose(side: int, time: int) -> Transform2D:
	var release := steel_event(side,"release")
	if time < release: return held_steel(side,time)
	var stick := steel_event(side,"stick")
	var ground := steel_floor(side)
	var angle := EntranceHoningSteel.PLANTED
	if time >= stick:
		var recoil := [0.0,-.090,.040,-.012,0.0]
		angle += float(recoil[mini(time-stick,recoil.size()-1)])
		return EntranceHoningSteel.planted_grip(ground,angle)
	# Fly by the balance point. At impact the point meets the floor exactly.
	var launch := held_steel(side,release)
	var start_angle := launch.get_rotation()
	var planted := EntranceHoningSteel.planted_grip(ground)
	var u := (time-release)/float(stick-release)
	var start_center := launch*Vector2(EntranceHoningSteel.BALANCE,0)
	var end_center := planted*Vector2(EntranceHoningSteel.BALANCE,0)
	var angle_delta := fposmod(angle-start_angle,TAU)+TAU
	var turn := start_angle+angle_delta*u
	var control := Vector2(lerpf(start_center.x,end_center.x,.64),start_center.y-26.0)
	var center := start_center.lerp(control,u).lerp(control.lerp(end_center,u),u)
	return Transform2D(turn,center-Vector2.RIGHT.rotated(turn)*EntranceHoningSteel.BALANCE)

func draw_steel(canvas: CanvasItem, side: int, time: int) -> void:
	if chosen[side] != 5 or time < entries[side]: return
	if time >= end_tick and not embedded[side]: return
	var pose := steel_pose(side,time)
	var home := actor_space(side)
	var since_release := time-steel_event(side,"release")
	if not reduced and since_release in [1,2]:
		# One narrow directional accent behind the metal for its two fastest exposures.
		var previous := steel_pose(side,time-1)*Vector2(EntranceHoningSteel.BALANCE,0)
		var balance := pose*Vector2(EntranceHoningSteel.BALANCE,0)
		var along := balance-previous
		var normal := along.normalized().orthogonal()
		canvas.draw_set_transform_matrix(home)
		canvas.draw_colored_polygon(PackedVector2Array([balance-along*.35+normal*1.6,
			balance-along*1.35,balance-along*.35-normal*1.6]),Color(.86,.82,.74,.72))
	EntranceHoningSteel.draw_rod(canvas,home*pose,time < steel_event(side,"release"))
	var impact := time-steel_event(side,"stick")
	if reduced or impact < 0 or impact >= 8: return
	var tip := steel_floor(side)
	canvas.draw_set_transform_matrix(home)
	for k in 5:
		var u := impact/8.0
		var ray := Vector2(-1,-.3).rotated(.43*k)*(6.0+k*1.2)
		var glint := tip+ray*(.4+u)+Vector2(0,5*u*u)
		canvas.draw_line(glint,glint+ray*.35,Color(.94,.86,.72,(1.0-u)*.8),1.5,true)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func stance_clock(info: Dictionary, finish_age: int) -> int:
	# Each fighter reaches guard on her own drawing. Carry that phase through
	# peer waiting and the opening calls, landing on phase zero at release.
	var lead := maxi(0,finish_age-int(info.blocking.guard_start))
	if countdown_progress <= 0.0: return guard_tick+lead
	var period := int(info.clips.guard[1])
	var offset := wrapi(lead,-floori(period*.5),ceili(period*.5))
	return floori(lerpf(guard_origin+lead,countdown_target+lead-offset,countdown_progress))

func smoke_height(info: Dictionary, finish_age: int, clock: int) -> float:
	var height := 24.0*smoothstep(float(info.blocking.lift),float(info.blocking.aloft),finish_age)
	if finish_age < int(info.blocking.guard_start): return height
	var half_period := float(info.clips.guard[1])*.5
	# Ease off the higher entrance crest once. Join the natural gameplay hover
	# at its first crest, with zero vertical velocity on both sides of the join.
	if clock < half_period:
		return lerpf(height,float(info.blocking.guard_hover),smoothstep(0.0,half_period,clock))
	var loop: Dictionary = PoseTransitions.catalog(2).idle.stand
	return PoseTransitions.hover_lift(loop,clock)*float(art.unit)

func draw_guard_vapor(canvas: CanvasItem, home: Transform2D) -> void:
	# The ground vapor has its own eight-drawing clock and stays at floor
	# level as Smoke floats. Arrive at its first gameplay exposure on release.
	var effect: Dictionary = FighterArt.sheet(2,"idle_smoke")
	var idle: Dictionary = FighterArt.sheet(2,"idle")
	var render_height: float = idle.frames[0].get("render_body_height",idle.body_height)
	var space := home.scaled_local(Vector2.ONE*150.0*float(art.unit)/render_height)
	var presentation: Dictionary = effect.presentations.idle
	var interval := int(presentation.get("frame_ticks",effect.frame_ticks))
	var ticks := posmod(guard_tick-countdown_target,interval*effect.frames.size())
	for layer in 2:
		var drawing := FighterArt.smoke_drawing(2,"idle_smoke",effect,presentation,idle.body_height,ticks,layer)
		var tex: Texture2D = drawing.texture
		canvas.draw_set_transform_matrix(space*Transform2D(0,drawing.scale,0,drawing.position))
		canvas.draw_texture_rect(tex,Rect2(drawing.offset,tex.get_size()),false,Color(1,1,1,drawing.opacity*(1.0-guard_blend)))

func draw_stance(canvas: CanvasItem, id: int, clock: int, ink: Color) -> void:
	var catalog := PoseTransitions.catalog(id)
	var key := int(PoseTransitions.idle_key(catalog.idle.stand,clock)[1])
	var frame: Array = catalog.frames[key]
	var texture := PoseTransitions.drawing(id,key)
	var factor := float(art.unit)/float(catalog.scale)
	canvas.draw_texture_rect(texture,Rect2(-Vector2(frame[5],frame[6])*factor,texture.get_size()*factor),false,ink)

func draw_actor(canvas: CanvasItem, side: int) -> void:
	var index := addressed_frame(side,tick)
	if index < 0: return
	var id: int = chosen[side]
	var actor: String = NAMES[id]
	var info: Dictionary = art.fighters[actor]
	if tick >= end_tick:
		var guard: Array = info.clips.guard
		index = int(guard[0])+guard_tick%int(guard[1])
	var frame: Array = info.frames[index]
	var local: int = tick-entries[side]
	var finish_age := tick-finish_tick
	var home := actor_space(side)
	var shift := travel_offset(side,tick)
	var body_space := home.translated_local(Vector2(shift,0))
	canvas.draw_set_transform_matrix(body_space)
	var shadow := PackedVector2Array()
	for i in 36: shadow.append(Vector2(cos(i*TAU/36.0)*77,sin(i*TAU/36.0)*5))
	canvas.draw_colored_polygon(shadow,Color("15202b55"))
	var settled := finish_age >= int(info.blocking.guard_start)
	var clock := stance_clock(info,finish_age) if settled else 0
	var lift := 0.0
	if id == 2:
		lift = smoke_height(info,finish_age,clock)
		if guard_blend < 1.0: draw_guard_vapor(canvas, body_space)
		draw_wisp(canvas, side,lift,false)
	canvas.draw_set_transform_matrix(body_space.translated_local(Vector2(0,-lift)))
	var region := Rect2(frame[1],frame[2],frame[3],frame[4])
	var pos := -Vector2(frame[5],frame[6])
	var ink := Color.WHITE
	if id == 2:
		ink = Color(.24,.25,.29).lerp(Color.WHITE,smoothstep(9,51,local))
		if side == 1: ink.a = smoothstep(5,18,local)
	if settled:
		draw_stance(canvas, id,clock,ink)
	else:
		canvas.draw_texture_rect_region(asset("pitch/%s-%02d.webp"%[actor,int(frame[0])]),Rect2(pos,region.size),region,ink)
	if id == 0: draw_loose_turf(canvas, side)
	if id in [1,3]: draw_discard(canvas, side)
	if id == 1 and not reduced: draw_chalk(canvas, side)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	if id == 2: draw_wisp(canvas, side,lift,true)

func discard_tick(side: int) -> int:
	if chosen[side] == 1:
		# Each Hammer has one pouch. His first line determines its release,
		# including the responding player and either side of a mirror.
		return speech_ticks[side]+durations[side]
	return int(entries[side])+approach_length(side)+int(art.fighters.tapper.blocking.release)

func discard_pose(side: int, age: int) -> Transform2D:
	var hammer: bool = chosen[side]==1
	var point: Array = art.fighters[NAMES[chosen[side]]].blocking.launch
	var origin := Vector2(point[0],point[1])
	var velocity := Vector2(-9.3,-7.1) if hammer else Vector2(-11.4,-5.7)
	var where := origin+velocity*age+Vector2.DOWN*(.19*age*age)
	var tumble := (-.115 if hammer else -.175)*age
	return Transform2D(tumble,where)

func draw_discard(canvas: CanvasItem, side: int) -> void:
	var age := tick-discard_tick(side)
	if age < 0 or age >= 60: return
	var hammer: bool = chosen[side]==1
	var extent: Array = art.fighters[NAMES[chosen[side]]].blocking.prop_size
	var prop_size := Vector2(extent[0],extent[1])
	var file := "pitch/hammer-bag.webp" if hammer else "pitch/tapper-stein.webp"
	canvas.draw_set_transform_matrix(actor_space(side)*discard_pose(side,age))
	canvas.draw_texture_rect(asset(file),Rect2(-prop_size*.5,prop_size),false)

func draw_chalk(canvas: CanvasItem, side: int) -> void:
	var block: Dictionary = art.fighters.hammer.blocking
	var age := tick-int(entries[side])-approach_length(side)-int(block.chalk)
	if age < 0 or age >= 44: return
	var hand := Vector2(block.chalk_point[0],block.chalk_point[1])
	var u := age/44.0
	canvas.draw_set_transform_matrix(actor_space(side))
	for i in 18:
		var spread := Vector2(cos(i*2.4)*(12+i%5*3),-13-fmod(i*7.9,27))
		var mote := hand+spread*(.08+u*1.65)+Vector2(-9*u,35*u*u)
		canvas.draw_circle(mote,1.0+fmod(i*1.3,2.3),Color(.94,.90,.77,(1.0-u)*.67),true,-1,true)

func draw_bank(canvas: CanvasItem, side: int, front: bool) -> void:
	if chosen[side] != 2 or tick < entries[side]: return
	var info: Dictionary = art.fighters.smoke.blocking
	var age: int = tick-entries[side]
	var finish_age := tick-finish_tick
	var clear := smoothstep(float(info.dismiss),float(info.clear),finish_age)
	if clear >= 1.0: return
	var born := smoothstep(0,18,age) if side == 1 else 1.0
	var time := age*(.46 if reduced else 1.0)
	var breath := time/33.0+(1.4 if front else 0.0)
	# The first three drawings circulate in place. The last three are the
	# illustrator's dissipating bank and play once, on the dismissing hand.
	var rolling_phase := 1.0-cos(breath)
	var phase := lerpf(rolling_phase,5.0,clear)
	var frame := floori(phase)
	var mix := smoothstep(0,1,phase-frame)
	var tex: Texture2D = asset("pitch/smoke-bank.webp")
	var cell := Vector2(tex.get_width()/3.0,tex.get_height()/2.0)
	var destination := Rect2(-309,-376,385,380)
	var opacity := born*(1.0-clear)
	if front:
		# The nearer curl covers her boots at the reveal, then her walk clears it.
		destination = Rect2(-297,-294,257,298)
		opacity *= .92
	destination.position.x -= clear*(207.0 if front else 253.0)
	destination.position.y += clear*48.0+sin(breath*.9)*2.0
	destination.size.y *= 1.0-clear*.14
	canvas.draw_set_transform_matrix(actor_space(side))
	for layer_index in 2:
		var k := (frame+layer_index)%6
		var alpha := opacity*minf(1.0,1.65*((1.0-mix) if layer_index == 0 else mix))
		if alpha > .002:
			canvas.draw_texture_rect_region(tex,destination,Rect2(Vector2(k%3,int(k/3))*cell,cell),Color(1,1,1,alpha))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_wisp(canvas: CanvasItem, side: int, lift: float, front: bool) -> void:
	var age := tick-finish_tick
	var start_at := int(art.fighters.smoke.blocking.lift)
	if age < start_at: return
	var opacity := smoothstep(start_at,start_at+22,age)*guard_blend
	var movement := float(age+guard_tick)*(.025 if reduced else .048)
	canvas.draw_set_transform_matrix(actor_space(side).translated_local(Vector2(0,-lift)))
	for strand in 2:
		var points := PackedVector2Array()
		for edge in 2:
			for n in 25:
				var t := (n if edge == 0 else 24-n)/24.0
				var theta := (0.0 if front else PI)+t*PI
				var width := pow(sin(t*PI),.8)*(1.4 if strand == 0 else 1.0)
				var x := cos(theta)*(88.0+strand*8.0+sin(movement+strand)*6.0)
				var y := -118.0-strand*69.0+sin(theta)*(8.0+strand*2.0)-x*.13+sin(movement+theta+strand)*6.0
				points.append(Vector2(x,y+(width if edge == 0 else -width)))
		canvas.draw_colored_polygon(points,Color(.78,.83,.73,(.56 if front else .32)*opacity))
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_caption(canvas: CanvasItem, turn: int) -> void:
	var side: int = SPEAKERS[turn]
	var actor: int = chosen[side]
	var u := minf(size.x/1280.0,size.y/720.0)
	var top := size.y*.933
	var h := size.y-top
	var x := size.x*.064
	var accent: Color = FighterSelectPortrait.COLORS[actor].lightened(.22)
	canvas.draw_rect(Rect2(0,top,size.x,h),Color("101921f4"))
	canvas.draw_rect(Rect2(x-12*u,top+h*.22,3*u,h*.56),accent)
	var baseline := top+h*.69
	var name_text: String = CombatModel.CHARACTERS[actor].to_upper()
	canvas.draw_string(GuildTheme.SEMIBOLD,Vector2(x,baseline),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(26*u),accent)
	var start := x+147*u
	var width := size.x-start-x
	var font_size := roundi(26*u)
	while font_size > roundi(16*u) and GuildTheme.REGULAR.get_string_size(exchange[turn],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
		font_size-=1
	canvas.draw_string(GuildTheme.REGULAR,Vector2(start,baseline),exchange[turn],HORIZONTAL_ALIGNMENT_LEFT,width,font_size,GuildTheme.IVORY)

func _draw() -> void:
	if not visible or field.is_empty(): return
	ArenaStage.draw(self,false,stage,field.center,field.zoom,field.lift)
	for side in 2:
		draw_bank(self, side,false)
		if chosen[side]==4 and tick>finish_tick+int(art.fighters.shark.blocking.kick): draw_ball(self, side)
	for layer in actor_layers: layer.queue_redraw()
	foreground.queue_redraw()

func draw_actor_layer(canvas: CanvasItem, side: int) -> void:
	if field.is_empty() or tick < 0: return
	draw_actor(canvas, side)
	draw_bank(canvas, side, true)

func draw_foreground() -> void:
	if field.is_empty() or tick < 0: return
	# Keep the close dribble visible in front of both fighters' equipment.
	# The earlier layer carries the outgoing pass behind the opposing boots.
	for side in 2:
		if chosen[side]==4 and tick<=finish_tick+int(art.fighters.shark.blocking.kick): draw_ball(foreground, side)
	for side in 2: draw_steel(foreground, side,tick)
	if speaker_turn >= 0: draw_caption(foreground, speaker_turn)
	var u := minf(size.x/1280.0,size.y/720.0)
	if not headline.is_empty():
		FightHud.stamp(foreground,headline,Vector2(size.x*.5,size.y*.185),roundi(47*u),GuildTheme.BRASS,1.0)
	if not note.is_empty():
		FightHud.stamp(foreground,note,Vector2(size.x*.5,size.y*.25),roundi(18*u),GuildTheme.IVORY,1.0)
