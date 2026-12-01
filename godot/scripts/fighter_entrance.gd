class_name FighterEntrance
extends Control

const DIRECTORY := "res://assets/entrances/"
const NAMES := ["anvil", "hammer", "smoke", "tapper", "shark", "fillet"]
const SPEAKERS := [0, 1, 0]
const WALK_TICKS := 72
const BANK := DIRECTORY + "voices/guide-cast.zip"
static var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/pitch_entrances.json"))
static var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/entrance_dialogue.json"))
static var recordings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/entrance_recordings.json"))
var assets := {}
var audio_settings: CombatAudio
var feet: Array[AudioStreamPlayer] = []
var voice := AudioStreamPlayer.new()
var announcer := AudioStreamPlayer.new()
var bank := ZIPReader.new()
var bank_open := false
var streams := {}
var chosen := [0, 1]
var exchange: Array = []
var ids: Array[String] = []
var speech_ticks: Array[int] = []
var durations: Array[int] = []
var syllables: Array = []
var entries := [0, 0]
var finish_tick := 0
var end_tick := 0
var guard_tick := 0
var guard_origin := 0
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
	feet.assign([AudioStreamPlayer.new(), AudioStreamPlayer.new()])
	for player: AudioStreamPlayer in [feet[0], feet[1], voice, announcer]:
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
	if 2 in pair: paths.append(DIRECTORY+"fog.webp")
	if 3 in pair: paths.append(DIRECTORY+"crate.webp")
	if 4 in pair: paths.append(DIRECTORY+"ball.webp")
	return paths

func asset(file: String) -> Resource:
	var path := DIRECTORY + file
	if not assets.has(path): assets[path] = load(path)
	return assets[path]

func recorded(id: String) -> AudioStream:
	if streams.has(id): return streams[id]
	var path := DIRECTORY+"voices/"+id+".ogg"
	var stream: AudioStream
	if ResourceLoader.exists(path):
		stream = load(path)
	else:
		if not bank_open: bank_open = bank.open(BANK) == OK
		if bank_open and bank.file_exists(id+".ogg"):
			stream = AudioStreamOggVorbis.load_from_buffer(bank.read_file(id+".ogg"))
	streams[id] = stream
	return stream

func play_sound(player: AudioStreamPlayer, stream: AudioStream, offset: float, db: float) -> void:
	player.stop()
	if stream == null or offset >= stream.get_length(): return
	if audio_settings != null and (not audio_settings.enabled or audio_settings.volume <= 0.0): return
	player.stream = stream
	player.volume_db = linear_to_db(audio_settings.volume if audio_settings != null else .65) + db
	player.play(maxf(offset,0.0))

func stop_actors() -> void:
	for player: AudioStreamPlayer in feet + [voice]:
		player.stop()
		player.stream = null

func stop() -> void:
	stop_actors()
	announcer.stop()
	announcer.stream = null
	streams.clear()
	assets.clear()
	if bank_open:
		bank.close()
		bank_open = false
	headline = ""
	note = ""
	hide()

func notify_call(id: String) -> void:
	play_sound(announcer, recorded("announcer-"+id), 0.0, 1.0)

func clip_length(side: int, clip: String) -> int:
	return int(art.fighters[NAMES[chosen[side]]].clips[clip][1])

func arrival_length(side: int) -> int:
	return WALK_TICKS + clip_length(side,"arrive")

func start(pair: Array, take: int, reduce_motion: bool) -> void:
	chosen = pair.duplicate()
	reduced = reduce_motion
	exchange = lines[pair_id(pair)][take]
	headline = ""
	note = ""
	ids.clear()
	durations.clear()
	syllables.clear()
	for turn in 3:
		var id := clip_id(pair,take,turn)
		var stream := recorded(id)
		ids.append(id)
		var frames := ceili(stream.get_length()*60.0) if stream else int(recordings[id].frames)
		durations.append(maxi(frames,52))
		# Meter the guide performance at 20 Hz. A replacement recording runs on
		# its own clock and receives evenly spaced, full-body speaking accents.
		var guide := not ResourceLoader.exists(DIRECTORY+"voices/"+id+".ogg")
		var envelope: String = recordings[id].mouth if guide else ""
		var cumulative := PackedFloat32Array([0.0])
		for t in durations[-1]:
			var talking := envelope.is_empty() or (int(t/3) < envelope.length() and envelope[int(t/3)] == "1")
			cumulative.append(cumulative[-1] + (1.0 if talking else .42))
		syllables.append(cumulative)
	entries[0] = 0
	speech_ticks.assign([arrival_length(0) + 5, 0, 0])
	entries[1] = speech_ticks[0] + durations[0] + 10
	speech_ticks[1] = int(entries[1]) + arrival_length(1) + 5
	speech_ticks[2] = speech_ticks[1] + durations[1] + 13
	finish_tick = speech_ticks[2] + durations[2] + 10
	end_tick = finish_tick + maxi(clip_length(0,"finish"),clip_length(1,"finish")) + 4
	tick = -1
	guard_tick = 0
	guard_origin = 0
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
	var clock := seconds
	var total := 0.0
	for i in beats.size():
		total += float(beats[i])
		if i < beat: clock += float(beats[i])
	var period := clip_length(0,"guard")
	var target := roundi((guard_origin+total*60)/period)*period
	guard_tick = floori(lerpf(guard_origin,target,clampf(clock/total,0,1)))
	queue_redraw()

func advance(seconds: float) -> void:
	var next := mini(floori(seconds*60.0+.0001),end_tick)
	if next == tick: return
	for side in 2:
		var name_id: String = NAMES[chosen[side]]
		if tick < entries[side] and entries[side] <= next and next < entries[side]+arrival_length(side):
			play_sound(feet[side],asset("pitch/"+name_id+"-in.wav"),(next-entries[side])/60.0,-1.5)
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
	if age < 0: return -1
	var clips: Dictionary = info.clips
	if age < WALK_TICKS: return int(clips.walk[0])+age%int(clips.walk[1])
	if age < arrival_length(side): return int(clips.arrive[0])+age-WALK_TICKS
	if time >= finish_tick: return int(clips.finish[0])+mini(time-finish_tick,int(clips.finish[1])-1)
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
			var clock: PackedFloat32Array = syllables[turn]
			var cycles := maxi(1,roundi(durations[turn]/float(clips.speak[1])))
			var progress := clock[time-start_at]/clock[-1]
			return int(clips.speak[0]) + floori(progress*cycles*int(clips.speak[1]))%int(clips.speak[1])
	var span := maxi(1,last-first)
	if span < 15: return int(clips.idle[0])
	var cycles := maxi(1,roundi(span/float(clips.idle[1])))
	return int(clips.idle[0]) + floori((time-first)*cycles*float(clips.idle[1])/span)%int(clips.idle[1])

func mark(side: int) -> Vector2:
	return Vector2(size.x*(.5+(frame_zero.players[side].x/100000.0-float(field.center))*float(field.zoom)),ArenaStage.floor_line(size)+float(field.lift))

func draw_actor(side: int) -> void:
	var index := addressed_frame(side,tick)
	if index < 0: return
	var id: int = chosen[side]
	var actor: String = NAMES[id]
	var info: Dictionary = art.fighters[actor]
	if tick >= end_tick:
		var guard: Array = info.clips.guard
		index = int(guard[0])+guard_tick%int(guard[1])
	var frame: Array = info.frames[index]
	var direction := 1.0 if side == 0 else -1.0
	var unit := size.x/1000.0*float(field.zoom)/float(art.unit)
	var origin := mark(side)
	var local: int = tick-entries[side]
	var finish_age := tick-finish_tick
	var home := Transform2D(0.0,Vector2(direction*unit,unit),0.0,origin)
	# Each visible stride advances with its foot contacts and decelerates on the
	# last plant. Props are fixed to the floor, independently of the walker.
	var walk := clampf(local/float(WALK_TICKS),0.0,1.0)
	var travel := (walk if walk < .80 else .80 + (walk-.80)*(1.0-(walk-.80)/.40))/.90
	var outside := -((origin.x if side == 0 else size.x-origin.x)/unit+150.0)
	var shift := outside*(1.0-travel)
	var prop_space := home.translated_local(Vector2(-float(info.rear_offset),0)).scaled_local(Vector2.ONE*float(info.source_scale))
	draw_set_transform_matrix(prop_space)
	if id == 3 and finish_age < 53:
		var crate_alpha := 1.0-smoothstep(37,53,finish_age)
		draw_texture_rect(asset("crate.webp"),Rect2(243,-75,106,77),false,Color(1,1,1,crate_alpha))
	if id == 4 and local >= WALK_TICKS and finish_age < 47:
		var ball_x := lerpf(560,164,1.0-pow(1.0-clampf((local-WALK_TICKS)/60.0,0,1),1.3))
		ball_x -= 393.0*smoothstep(1,46,finish_age)
		var radius := 67.0
		draw_set_transform_matrix(prop_space*Transform2D((ball_x-164.0)/radius,Vector2(ball_x,1.0-radius)))
		draw_texture_rect(asset("ball.webp"),Rect2(-radius,-radius,2*radius,2*radius),false,Color(1,1,1,1.0-smoothstep(32,47,finish_age)))
	var body_space := home.translated_local(Vector2(shift,0))
	draw_set_transform_matrix(body_space)
	var shadow := PackedVector2Array()
	for i in 36: shadow.append(Vector2(cos(i*TAU/36.0)*77,sin(i*TAU/36.0)*5))
	draw_colored_polygon(shadow,Color("15202b55"))
	if id==2 and finish_age<45:
		var vapor_index := floori(local/12.0)%6
		var fog_rect := Rect2((vapor_index%3)*320,int(vapor_index/3)*160,320,160)
		draw_texture_rect_region(asset("fog.webp"),Rect2(-120,-56,200,68),fog_rect,Color(1,1,1,.36*(1.0-smoothstep(12,45,finish_age))))
	var region := Rect2(frame[1],frame[2],frame[3],frame[4])
	var pos := -Vector2(frame[5],frame[6])
	draw_texture_rect_region(asset("pitch/%s-%02d.webp"%[actor,int(frame[0])]),Rect2(pos,region.size),region)
	draw_set_transform_matrix(prop_space)
	var contact := local-WALK_TICKS-60
	if id==1 and contact>=0 and contact<36 and not reduced:
		for i in 17:
			var u := contact/36.0
			var spread := Vector2(sin(i*4.31)*37, -13.0-fmod(i*9.7,39))
			var motes := Vector2(201,-335)+spread*(.15+1.4*u)+Vector2(u*u*9,u*u*20)
			draw_circle(motes,1.2+fmod(i*1.7,2.6),Color(.93,.91,.82,(1.0-u)*.65),true,-1,true)
	if id==5 and absi(contact)<5 and not reduced:
		var strength := 1.0-absi(contact)/5.0
		var diamond := PackedVector2Array()
		for point in [Vector2(-11,2),Vector2(-2,-1),Vector2(-1,-11),Vector2(2,-2),Vector2(12,-3),Vector2(2,1),Vector2(2,9),Vector2(-1,2)]:
			diamond.append(Vector2(142,-243)+point*strength)
		draw_colored_polygon(diamond,Color("fff6ce"))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_caption(turn: int) -> void:
	var side: int = SPEAKERS[turn]
	var actor: int = chosen[side]
	var u := minf(size.x/1280.0,size.y/720.0)
	var top := size.y*.933
	var h := size.y-top
	var x := size.x*.064
	var accent: Color = FighterSelectPortrait.COLORS[actor].lightened(.22)
	draw_rect(Rect2(0,top,size.x,h),Color("101921f4"))
	draw_rect(Rect2(x-12*u,top+h*.22,3*u,h*.56),accent)
	var baseline := top+h*.69
	var name_text: String = CombatModel.CHARACTERS[actor].to_upper()
	draw_string(GuildTheme.SEMIBOLD,Vector2(x,baseline),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(26*u),accent)
	var start := x+147*u
	var width := size.x-start-x
	var font_size := roundi(26*u)
	while font_size > roundi(16*u) and GuildTheme.REGULAR.get_string_size(exchange[turn],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
		font_size-=1
	draw_string(GuildTheme.REGULAR,Vector2(start,baseline),exchange[turn],HORIZONTAL_ALIGNMENT_LEFT,width,font_size,GuildTheme.IVORY)

func _draw() -> void:
	if not visible or field.is_empty(): return
	ArenaStage.draw(self,false,stage,field.center,field.zoom,field.lift)
	draw_actor(0)
	draw_actor(1)
	if speaker_turn >= 0: draw_caption(speaker_turn)
	var u := minf(size.x/1280.0,size.y/720.0)
	if not headline.is_empty():
		FightHud.stamp(self,headline,Vector2(size.x*.5,size.y*.185),roundi(47*u),GuildTheme.BRASS,1.0)
	if not note.is_empty():
		FightHud.stamp(self,note,Vector2(size.x*.5,size.y*.25),roundi(18*u),GuildTheme.IVORY,1.0)
