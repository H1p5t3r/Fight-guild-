class_name FighterEntrance
extends Control

const DIRECTORY := "res://assets/entrances/"
const NAMES := ["anvil", "hammer", "smoke", "tapper", "shark", "fillet"]
const ART_PATH := "res://data/entrance_art.json"
const LINES_PATH := "res://data/entrance_dialogue.json"
# Frame numbers are at 60 Hz. The long exposures leave the gesture and its answer readable.
const EXPOSURES := [
	[[0,0],[6,6],[13,1],[22,7],[32,8],[46,2],[58,9],[64,3],[117,9],[130,8],[137,4],[146,10],[153,11],[161,5]],
	[[0,0],[7,6],[13,1],[28,7],[42,8],[52,2],[64,9],[69,3],[108,9],[122,4],[135,10],[146,11],[153,5]],
	[[0,0],[7,6],[15,1],[24,7],[36,2],[48,8],[62,9],[74,3],[99,9],[111,10],[125,4],[142,11],[155,5]],
	[[0,0],[10,6],[22,1],[44,7],[70,2],[76,3],[87,8],[94,9],[121,8],[129,3],[135,10],[142,4],[150,11],[161,5]],
	[[0,0],[10,6],[23,1],[31,7],[43,2],[52,8],[59,9],[64,3],[112,4],[123,7],[132,10],[144,11],[152,5]],
	[[0,0],[10,6],[23,7],[34,1],[44,8],[55,2],[61,9],[67,3],[118,9],[130,8],[136,1],[142,10],[148,4],[157,11],[166,5]]
]
const FACE_PATH := "res://data/entrance_faces.json"
static var art: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ART_PATH))
static var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
static var faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FACE_PATH))
static var assets := {}
var audio_settings: CombatAudio
var foley := AudioStreamPlayer.new()
var voice := AudioStreamPlayer.new()
var side := 0
var actor := 0
var rival := 1
var clip := ""
var speech := ""
var voice_started := false
var voice_start := 0.0
var speech_length := 0.0
var elapsed := 0.0
var reduced := false
var mouth_cues: Array[Vector2] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for player: AudioStreamPlayer in [foley, voice]:
		if AudioServer.get_bus_index("Combat") >= 0: player.bus = "Combat"
		add_child(player)
	hide()

static func pair_id(chosen: Array) -> String:
	return "%s-%s" % [NAMES[chosen[0]], NAMES[chosen[1]]]

static func clip_id(chosen: Array, take: int, speaker: int) -> String:
	return "%s-%s-p%d" % [pair_id(chosen), "ab"[take], speaker + 1]

static func asset_paths(chosen: Array) -> Array[String]:
	var result: Array[String] = []
	for character: int in chosen:
		var name_id: String = NAMES[character]
		for suffix in [".webp", "-shoulder.webp", "-face.webp", ".wav"]:
			result.append(DIRECTORY + name_id + suffix)
	if 2 in chosen: result.append(DIRECTORY + "fog.webp")
	if 3 in chosen:
		result.append(DIRECTORY + "crate.webp")
		result.append(DIRECTORY + "tankard.webp")
	if 4 in chosen: result.append(DIRECTORY + "ball.webp")
	for take in 2:
		for speaker in 2:
			var path := DIRECTORY + "voices/" + clip_id(chosen,take,speaker) + ".ogg"
			if ResourceLoader.exists(path): result.append(path)
	return result

static func get_asset(file: String) -> Resource:
	var path := DIRECTORY + file
	if not assets.has(path): assets[path] = load(path)
	return assets[path]

func stop() -> void:
	foley.stop()
	voice.stop()
	foley.stream = null
	voice.stream = null
	voice_started = false
	hide()

func audible() -> bool:
	return audio_settings == null or (audio_settings.enabled and audio_settings.volume > 0)

func gain() -> float:
	return linear_to_db(audio_settings.volume if audio_settings != null else 0.65)

func start(chosen: Array, player: int, take: int, reduce_motion: bool) -> void:
	stop()
	side = player
	actor = chosen[player]
	rival = chosen[1-player]
	reduced = reduce_motion
	elapsed = 0.0
	clip = clip_id(chosen, take, player)
	speech = lines[pair_id(chosen)][take][player]
	accessibility_name = "%s. %s" % [CombatModel.CHARACTERS[actor], speech]
	voice_start = 1.19 if side == 0 else 0.48
	# All takes have stable IDs. Actor recordings dropped here take over the
	# reserved line, and actual recorded length sets the mouth and cut timing.
	var file := "voices/" + clip + ".ogg"
	if ResourceLoader.exists(DIRECTORY + file): voice.stream = get_asset(file)
	speech_length = voice.stream.get_length() if voice.stream != null else clampf(speech.split(" ", false).size() * 0.30 + 0.32, 1.42, 3.25)
	build_mouth_cues()
	if audible():
		foley.stream = get_asset(NAMES[actor] + ".wav")
		foley.volume_db = gain() - 1.5
		foley.play()
	show()
	queue_redraw()

func shot_duration() -> float:
	return maxf(float(MatchCeremony.script().introSeconds), voice_start + speech_length + 0.36)

func advance(seconds: float) -> void:
	elapsed = seconds
	if not audible():
		foley.stop()
		voice.stop()
	elif not voice_started and elapsed >= voice_start and voice.stream != null and elapsed < voice_start + speech_length:
		voice.volume_db = gain() + 1.5
		voice.play(maxf(0.0, elapsed - voice_start))
	if elapsed >= voice_start: voice_started = true
	queue_redraw()

func build_mouth_cues() -> void:
	mouth_cues.clear()
	var units := 0.0
	for word: String in speech.to_lower().split(" ", false):
		mouth_cues.append(Vector2(units, 1))
		var vowels := ""
		for letter: String in word:
			if letter in "aeiouy":
				vowels += letter
		var wide := 3 if vowels.begins_with("o") or vowels.begins_with("u") else 2
		units += 0.45
		mouth_cues.append(Vector2(units, wide))
		units += clampf(word.length()*0.17, 0.40, 1.25)
		mouth_cues.append(Vector2(units, 4))
		units += 0.38
		if word[-1] in ".,?!":
			mouth_cues.append(Vector2(units, 0))
			units += 0.85
	for i in mouth_cues.size(): mouth_cues[i].x = mouth_cues[i].x / units * speech_length

func expression() -> int:
	var t := elapsed - voice_start
	if t < 0: return 0
	if t >= speech_length: return 5
	var value := 0
	for cue in mouth_cues:
		if cue.x > t: break
		value = int(cue.y)
	return value

func body_cel() -> int:
	var index := 0
	for exposure: Array in EXPOSURES[actor]:
		if int(exposure[0]) > roundi(elapsed*60.0): break
		index = int(exposure[1])
	return index

func prop(file: String, rect: Rect2, tint: Color = Color.WHITE) -> void:
	draw_texture_rect(get_asset(file), rect, false, tint)

func ground_shadow(center: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for i in 40:
		var theta := TAU*i/40.0
		points.append(center + Vector2(cos(theta), sin(theta))*radius)
	draw_colored_polygon(points, Color("11192475"))

func draw_fog(t: float, foreground: bool) -> void:
	var index := clampi(floori((t - (0.20 if foreground else 0.0)) * 2.7), 0, 5)
	var region := Rect2((index%3)*320, (index/3)*160, 320, 160)
	var travel := 0.0 if reduced else smoothstep(0.0, 2.75, t)
	var x := -160.0 + travel*144 if foreground else -260.0 + travel*195
	var opacity := (0.86 if foreground else 0.68) * (1.0 - smoothstep(2.15, 3.08, t))
	draw_texture_rect_region(get_asset("fog.webp"), Rect2(x,-140 if foreground else -151,447,147), region, Color(1,1,1,opacity))

func draw_ball(t: float) -> void:
	var radius := 61.0
	var x := lerpf(627.0,164.0, 1.0-pow(1.0-clampf(t/1.06,0.0,1.0),1.30))
	x -= 522.0*smoothstep(1.85,2.75,t)
	if t > 2.82: return
	var parent := stage_transform
	draw_set_transform_matrix(parent * Transform2D((x-164.0)/radius, Vector2(x,-radius+1)))
	prop("ball.webp",Rect2(-radius,-radius,radius*2,radius*2))
	draw_set_transform_matrix(parent)

func draw_chalk(t: float) -> void:
	var age := t-1.15
	if age < 0 or age > 1.05: return
	for i in 22:
		var spread := Vector2(sin(i*4.31)*33, -13.0 - fmod(i*9.7,39))
		var offset := Vector2(201,-335) + spread*(0.16+age*1.6) + Vector2(age*age*11,age*age*23)
		draw_circle(offset, 1.2+fmod(i*1.7,2.8), Color(0.93,0.91,0.82,(1.0-age/1.05)*0.71),true,-1,true)

func draw_steel(t: float) -> void:
	var strength := 1.0-absf(t-1.125)/0.091
	if strength <= 0: return
	var center := Vector2(142,-243)
	draw_colored_polygon(PackedVector2Array([center+Vector2(-13,3)*strength,center+Vector2(-2,-1)*strength,
		center+Vector2(-3,-13)*strength,center+Vector2(2,-2)*strength,center+Vector2(14,-4)*strength,
		center+Vector2(3,1)*strength,center+Vector2(4,13)*strength,center+Vector2(-1,2)*strength]),Color("fff6ce"))

var stage_transform := Transform2D.IDENTITY

func draw_body(direction: float, floor_y: float, wide_scale: float) -> void:
	var info: Dictionary = art[NAMES[actor]]
	var index := body_cel()
	var frame: Dictionary = info.cels[index]
	var region := Rect2(frame.region[0],frame.region[1],frame.region[2],frame.region[3])
	var pivot := Vector2(frame.pivot[0],frame.pivot[1])
	var factor := size.y * 0.636 / float(info.height) * wide_scale
	var root_x := size.x * (0.405 if side == 0 else 0.595)
	var glide := lerpf(-139.0,0.0,smoothstep(0.08,1.80,elapsed)) if actor == 2 and not reduced else 0.0
	stage_transform = Transform2D(0,Vector2(direction*factor,factor),0,Vector2(root_x,floor_y))
	draw_set_transform_matrix(stage_transform)
	ground_shadow(Vector2(101,1), Vector2(119,9))
	if actor == 3:
		prop("crate.webp",Rect2(243,-75,106,77))
	if actor == 4: draw_ball(elapsed)
	if actor == 2: draw_fog(elapsed,false)
	var movement := Vector2(glide,0.0)
	if actor == 2: movement.y = -9.0 - (0.0 if reduced else 7.0*sin(elapsed*2.5))
	draw_texture_rect_region(get_asset(NAMES[actor]+".webp"),Rect2(movement-pivot,region.size),region)
	if actor == 3 and index in [8,9]: prop("tankard.webp",Rect2(265,-128,60,63))
	if actor == 2: draw_fog(elapsed,true)
	if actor == 1: draw_chalk(elapsed)
	if actor == 5: draw_steel(elapsed)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_shoulder(direction: float, close: bool) -> void:
	var texture: Texture2D = get_asset(NAMES[rival]+"-shoulder.webp")
	var h := size.y * (0.54 if close else 0.47)
	var w := h * texture.get_width()/texture.get_height()
	var edge := size.x+(w*0.15) if side == 0 else -w*0.15
	draw_set_transform(Vector2(edge,size.y*.822),0,Vector2(direction,1))
	draw_texture_rect(texture,Rect2(-w,-h,w,h),false,Color("777b83"))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_close(direction: float) -> void:
	var info: Dictionary = faces[NAMES[actor]]
	var id := expression()
	var box: Array = info.regions[id]
	var region := Rect2(box[0],box[1],box[2],box[3])
	var eye: Array = info.eyes[id]
	var zoom := size.y * 0.715 / float(info.height)
	var root_x := size.x * (0.44 if side == 0 else 0.56)
	draw_set_transform(Vector2(root_x,size.y*.36), 0, Vector2(direction*zoom,zoom))
	draw_texture_rect_region(get_asset(NAMES[actor]+"-face.webp"),Rect2(-Vector2(eye[0],eye[1]),region.size),region)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_caption() -> void:
	var w := size.x
	var h := size.y
	var u := minf(w/1280.0,h/720.0)
	var top := h*.813
	var accent: Color = FighterSelectPortrait.COLORS[actor]
	draw_rect(Rect2(0,top,w,h-top),Color("101920"))
	draw_rect(Rect2(0,top,w,1.5*u),Color("506068"))
	var start := w*.065
	draw_rect(Rect2(start-14*u,top+29*u,4*u,67*u),accent)
	draw_string(GuildTheme.SEMIBOLD,Vector2(start,top+43*u),"P%d   /   %s"%[side+1,FighterSelectPortrait.GUILDS[actor]],HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(19*u),accent.lightened(.16))
	draw_string(GuildTheme.SEMIBOLD,Vector2(start,top+89*u),CombatModel.CHARACTERS[actor].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(49*u),GuildTheme.IVORY)
	var x := maxf(start+205*u,w*.261)
	draw_line(Vector2(x-20*u,top+29*u),Vector2(x-20*u,top+96*u),Color("49545b"),1.0*u,true)
	if elapsed < voice_start-0.10: return
	var font := GuildTheme.REGULAR
	var text_size := roundi(37*u)
	var max_width := w-x-w*.052
	var line_width := font.get_string_size(speech,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x
	var baseline := top+(80.0 if line_width <= max_width else 53.0)*u
	draw_multiline_string(font,Vector2(x,baseline),speech,HORIZONTAL_ALIGNMENT_LEFT,max_width,text_size,2,GuildTheme.IVORY)

func _draw() -> void:
	if not is_visible_in_tree() or size.y <= 0: return
	var direction := 1.0 if side == 0 else -1.0
	var overrun := shot_duration() - float(MatchCeremony.script().introSeconds)
	var close := elapsed >= (2.65 if side == 0 else 1.49) and elapsed < (4.13+overrun if side == 0 else 2.25)
	if side == 1 and overrun > 0.0 and elapsed >= 3.20 and elapsed < shot_duration()-0.45: close = true
	var push := 0.0 if reduced else smoothstep(0,2.6,elapsed)
	var center := .5 - direction * (.055 if close else .027 + push*.014)
	ArenaStage.draw(self,false,0,center,1.12 + (0.17 if close else push*.024),-size.y*.14)
	draw_rect(Rect2(Vector2.ZERO,size),Color("10192362") if close else Color("10192342"))
	if close: draw_close(direction)
	else: draw_body(direction,size.y*.789,1.0)
	draw_shoulder(direction,close)
	draw_caption()
