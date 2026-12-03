class_name MatchEntry
extends Control

signal intros_finished
signal music_cued
signal opening_finished
signal intermission_finished
signal canceled
signal failed(message: String)

var motion := MenuMotion.new()
var phase := "hidden"
var elapsed := 0.0
var characters := [5, 4]
var round_number := 1
var practice := false
var repeat_match := false
var online := false
var music_allowed := false
var entrance := FighterEntrance.new()
var past_exchanges := {}
var shared_variant := 0
var exchange_variant := 0
var beat := 0
var load_progress := 0.0
var asset_paths: Array[String] = []
var abandoned_loads: Array[String] = []
var load_frames := 0
var loaded_at := -1.0
var sprites: Array[Sprite2D] = []
var back_button: Button
var skip_button: Button
var waiting_text := ""
var score_winner := 2
var score_points := [0, 0]

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	for _p in 2:
		var sprite := Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(sprite)
		sprites.append(sprite)
	add_child(entrance)
	back_button = action("Back", func(): canceled.emit())
	back_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	back_button.offset_left = 36
	back_button.offset_right = 146
	back_button.offset_top = -64
	back_button.offset_bottom = -24
	skip_button = action("Skip intros", request_skip)
	skip_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_button.offset_left = -180
	skip_button.offset_right = -36
	skip_button.offset_top = -64
	skip_button.offset_bottom = -24
	resized.connect(queue_redraw)

func action(value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(110, 40)
	button.focus_mode = Control.FOCUS_NONE
	GuildTheme.apply(button, "secondary")
	button.pressed.connect(callback)
	add_child(button)
	return button

func begin(chosen: Array, number: int, is_practice: bool, is_online: bool, repeated: bool = false, colors: Array = [0, 0]) -> void:
	cancel()
	characters = chosen.duplicate()
	entrance.colors = colors.duplicate()
	for p in 2: sprites[p].material = FighterColors.material_for(characters[p], colors[p])
	round_number = number
	practice = is_practice
	online = is_online
	repeat_match = repeated
	music_allowed = practice or repeated
	visible = true
	modulate.a = 1.0 if motion.instant or repeated else 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	MenuMotion.interactive(self, true)
	back_button.visible = true
	back_button.text = "Back"
	skip_button.visible = false
	load_progress = 0.0
	load_frames = 0
	loaded_at = -1.0
	asset_paths.clear()
	set_phase("loading")
	if motion.instant or repeated:
		finish_intros()
		return
	# Prepare selected fighters and every adjoining area before revealing the stage.
	var paths: Array[String] = ArenaStage.asset_paths(ArenaStage.pitch_index(entrance.stage))
	if not practice and not repeat_match: paths.append_array(FighterEntrance.asset_paths(characters))
	var super_faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SuperFreeze.PORTRAITS_PATH)).get("moves",{})
	for character in characters:
		paths.append_array(PoseTransitions.asset_paths(character))
		if not practice: paths.append_array(RoundVictory.asset_paths(character))
		for record in super_faces.values():
			if int(record.get("character",-1))==character and record.has("file"):
				paths.append(("res://assets/ui/super-freeze/"+str(record.file)).simplify_path())
		var stages := FighterArt.phase_names(character)
		stages.append_array(["wall_splat", "wall_reel"])
		var attack: Dictionary = FighterArt.catalog().fighters[character].get("attack_presentation", {})
		if not attack.is_empty(): stages.append(str(attack.phase))
		for spec in FighterArt.catalog().fighters[character].get("super_presentations",{}).values():
			for key in ["phase","fx_phase"]:
				if spec.has(key) and str(spec[key]) not in stages: stages.append(str(spec[key]))
		for stage in stages:
			paths.append(FighterArt.DIRECTORY + FighterArt.sheet(character, stage).file)
			for frame in FighterArt.sheet(character, stage).frames:
				if frame.has("file"): paths.append(FighterArt.DIRECTORY + frame.file)
				if frame.has("effect"):
					var fx: Dictionary = FighterArt.sheet(character, frame.effect.sheet)
					paths.append(FighterArt.DIRECTORY + str(fx.frames[int(frame.effect.pose)].get("file", fx.file)))
		if FighterArt.catalog().fighters[character].has("hook_weapon"):
			paths.append(FighterArt.DIRECTORY + FighterArt.catalog().fighters[character].hook_weapon.file)
		for projectile in FighterArt.catalog().fighters[character].get("projectile_variants",{}).values():
			if projectile.has("file"):paths.append(FighterArt.DIRECTORY+str(projectile.file))
	for path in paths:
		if path in asset_paths: continue
		asset_paths.append(path)
		abandoned_loads.erase(path)
		var status := ResourceLoader.load_threaded_get_status(path)
		if status not in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED] and ResourceLoader.load_threaded_request(path) != OK:
			loading_failed("Could not prepare match artwork. Return and try again.")
			return

func cache_loaded(path: String) -> void:
	var resource := ResourceLoader.load_threaded_get(path)
	if path.begins_with(ArenaStage.DIRECTORY): ArenaStage.remember(path, resource)
	elif path.begins_with(FighterEntrance.DIRECTORY):
		if path in asset_paths: entrance.assets[path] = resource
	else: FighterArt.textures[path.trim_prefix(FighterArt.DIRECTORY)] = resource

func cancel() -> void:
	entrance.stop()
	phase = "hidden"
	visible = false
	for sprite in sprites: sprite.visible = false
	for path in asset_paths:
		if path not in abandoned_loads: abandoned_loads.append(path)
	asset_paths.clear()

func drain_abandoned_loads() -> void:
	for path in abandoned_loads.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			cache_loaded(path)
		abandoned_loads.erase(path)

func _exit_tree() -> void:
	for path in asset_paths + abandoned_loads:
		if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(path)

func set_phase(next: String) -> void:
	if next == "intro":
		var key := FighterEntrance.pair_id(characters)
		exchange_variant = shared_variant if online else int(past_exchanges.get(key, 0))
		if not online: past_exchanges[key] = 1 - exchange_variant
		entrance.start(characters,exchange_variant,motion.reduced)
	phase = next
	elapsed = 0.0
	skip_button.visible = phase == "intro"
	if repeat_match and phase in ["waiting", "opening", "ready"]:
		back_button.visible = phase != "opening"
	for button in [back_button,skip_button]:
		var is_left: bool = button == back_button
		var corner := Control.PRESET_TOP_LEFT if is_left else Control.PRESET_TOP_RIGHT
		if not entrance.visible: corner = Control.PRESET_BOTTOM_LEFT if is_left else Control.PRESET_BOTTOM_RIGHT
		button.set_anchors_and_offsets_preset(corner)
		button.offset_left = 36 if is_left else -180
		button.offset_right = 146 if is_left else -36
		button.offset_top = 19 if entrance.visible else -64
		button.offset_bottom = 59 if entrance.visible else -24
	queue_redraw()

func request_skip() -> void:
	if phase == "intro": finish_intros()

func finish_intros() -> void:
	if entrance.visible: entrance.finish()
	set_phase("waiting")
	waiting_text = "Waiting for your rival's introduction…" if online else "Taking the field…"
	entrance.note = waiting_text if online else ""
	intros_finished.emit()

func begin_opening() -> void:
	entrance.guard_origin = entrance.guard_tick
	beat = 2 if repeat_match else 0
	set_phase("opening")
	if not music_allowed:
		music_allowed = true
		music_cued.emit()
	if practice or motion.instant:
		finish_opening()
	else:
		call_beat()

func call_beat() -> void:
	var round_id := "round-%d" % clampi(round_number,1,3)
	entrance.note = ""
	entrance.headline = (MatchCeremony.round_call(round_number) if beat == 2 else str(MatchCeremony.script().opening[beat])).to_upper()
	entrance.notify_call(["stands","guilds",round_id][beat])
	entrance.queue_redraw()

func finish_opening() -> void:
	set_phase("ready")
	waiting_text = "Waiting for both players…" if online else "Ready."
	entrance.note = waiting_text if online else ""
	entrance.queue_redraw()
	opening_finished.emit()

func begin_intermission(winner: int, points: Array, fighters: Array) -> void:
	characters = fighters.duplicate()
	visible = true
	modulate.a = 1.0
	MenuMotion.interactive(self, true)
	mouse_filter = Control.MOUSE_FILTER_STOP
	score_winner = winner
	score_points = points.duplicate()
	back_button.visible = false
	set_phase("score")
	if motion.instant: finish_intermission()

func finish_intermission() -> void:
	set_phase("round_wait")
	intermission_finished.emit()

func release() -> void:
	back_button.visible = false
	skip_button.visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuMotion.interactive(self, false)
	# Reveal live inputs on the call. The settled body already matches the
	# two frame-zero gameplay poses, pivots and field projection beneath it.
	var fixed_shot := entrance.visible
	entrance.hide()
	set_phase("release")
	if not practice and not motion.instant: entrance.notify_call("release")
	set_meta("fixed_release",fixed_shot)
	if motion.instant: cancel()

func loading_failed(message: String) -> void:
	cancel()
	failed.emit(message)

func loading_end() -> float:
	return maxf(motion.duration(0.3 if repeat_match else 0.65), loaded_at + motion.duration(0.18))

func beat_seconds() -> float:
	return float(MatchCeremony.script().repeatRoundSeconds if repeat_match else MatchCeremony.script().beatSeconds[beat])

func release_seconds() -> float:
	if practice: return motion.duration(0.22)
	return float(MatchCeremony.script().repeatReleaseSeconds if repeat_match else MatchCeremony.script().releaseSeconds)

func poll_loading() -> void:
	load_frames += 1
	var total := 0.0
	var complete := true
	for path in asset_paths:
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status in [ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
			loading_failed("Match artwork could not be loaded. Return and try again.")
			return
		complete = complete and status == ResourceLoader.THREAD_LOAD_LOADED
		total += 1.0 if status == ResourceLoader.THREAD_LOAD_LOADED else float(progress[0]) if not progress.is_empty() else 0.0
	load_progress = total / maxf(1.0, asset_paths.size())
	if complete and loaded_at < 0.0: loaded_at = elapsed
	var end := loading_end()
	if not complete or load_frames < 2 or elapsed < end: return
	for path in asset_paths:
		cache_loaded(path)
	if practice or repeat_match:
		finish_intros()
	else:
		set_phase("intro")

func _process(delta: float) -> void:
	drain_abandoned_loads()
	if phase == "hidden": return
	elapsed += delta
	match phase:
		"loading":
			modulate.a = smoothstep(0.0, motion.duration(0.22), elapsed)
			poll_loading()
		"intro":
			entrance.advance(elapsed)
			if entrance.tick >= entrance.end_tick: finish_intros()
		"waiting":
			if entrance.visible:
				entrance.guard_tick = floori(elapsed*60.0)
				entrance.queue_redraw()
		"opening":
			if entrance.visible: entrance.countdown_pose(beat,elapsed)
			if elapsed >= beat_seconds():
				if beat < 2:
					beat += 1
					elapsed = 0.0
					call_beat()
				else: finish_opening()
		"release":
			if elapsed >= release_seconds(): cancel()
		"score":
			if elapsed >= float(MatchCeremony.script().intermissionSeconds): finish_intermission()
	queue_redraw()

func centered(value: String, center: Vector2, font_size: int, color: Color = GuildTheme.IVORY) -> void:
	var font := GuildTheme.SEMIBOLD
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string_outline(font, center - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0.02, 0.04, 0.05, color.a))
	draw_string(font, center - Vector2(width * 0.5, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw() -> void:
	for sprite in sprites: sprite.visible = false
	if phase == "hidden" or entrance.visible: return
	var w := size.x
	var h := size.y
	var scale_factor := minf(w / 1280.0, h / 720.0)
	var left: Color = FighterSelectPortrait.COLORS[characters[0]]
	var right: Color = FighterSelectPortrait.COLORS[characters[1]]
	if phase in ["score", "round_wait"]:
		draw_intermission(scale_factor)
		return
	if phase in ["opening", "ready", "release"]:
		draw_opening(scale_factor)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("081218"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.15), Vector2(w * 0.67, h * 0.10), Vector2(w * 0.48, h * 0.87), Vector2(0, h * 0.91)]), Color(left, 0.13))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.70, h * 0.10), Vector2(w, h * 0.15), Vector2(w, h * 0.91), Vector2(w * 0.51, h * 0.87)]), Color(right, 0.13))
	var logo_size := Vector2(130, 33) * scale_factor
	draw_texture_rect(ProjectBrand.WORDMARK, Rect2(Vector2(w * 0.5, h * 0.075) - logo_size * 0.5, logo_size), false)
	var content_alpha := 1.0
	if phase == "loading" and loaded_at >= 0.0:
		var end := loading_end()
		content_alpha = 1.0 - smoothstep(end - motion.duration(0.18), end, elapsed)
	for p in 2:
		var character: int = characters[p]
		var x := w * (0.25 if p == 0 else 0.75)
		FighterArt.apply(sprites[p], character, "windup", 0, h * 0.41 / 150.0, 1 if p == 0 else -1)
		sprites[p].position = Vector2(x, h * 0.62)
		sprites[p].modulate = Color(1, 1, 1, content_alpha)
		sprites[p].visible = true
		centered(CombatModel.CHARACTERS[character].to_upper(), Vector2(x, h * 0.72), int(44 * scale_factor), Color(GuildTheme.IVORY, content_alpha))
		var kit := FighterColors.label(character, entrance.colors[p]).to_upper()
		centered("%s   /   %s" % [FighterSelectPortrait.GUILDS[character], kit], Vector2(x, h * 0.76), int(18 * scale_factor), Color(FighterSelectPortrait.COLORS[character], content_alpha))
	centered("VS", Vector2(w * 0.5, h * 0.48), int(80 * scale_factor), Color(GuildTheme.BRASS, content_alpha))
	if phase == "loading":
		var caption := "FIGHTERS READY" if load_progress >= 1.0 else "PREPARING THE FIELD"
		centered(caption, Vector2(w * 0.5, h * 0.84), int(20 * scale_factor), Color(GuildTheme.MUTED, content_alpha))
		draw_rect(Rect2(w * 0.3, h * 0.87, w * 0.4, 4 * scale_factor), Color(Color("2b3b43"), content_alpha))
		draw_rect(Rect2(w * 0.3, h * 0.87, w * 0.4 * load_progress, 4 * scale_factor), Color(GuildTheme.BRASS, content_alpha))
	else: centered(waiting_text, Vector2(w * 0.5, h * 0.85), int(21 * scale_factor), GuildTheme.MUTED)

func draw_opening(scale_factor: float) -> void:
	var w := size.x
	var h := size.y
	if phase == "release":
		if get_meta("fixed_release",false):
			var alpha := 1.0-smoothstep(release_seconds()-.28,release_seconds(),elapsed)
			FightHud.stamp(self,str(MatchCeremony.script().releaseCall).to_upper(),Vector2(w*.5,h*.185),roundi(47*scale_factor),GuildTheme.BRASS,alpha)
			return
		var curtain := 1.0 - smoothstep(0.0, motion.duration(0.22), elapsed)
		if practice:
			draw_rect(Rect2(Vector2.ZERO, size), Color(Color("081218"), curtain))
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.045, 0.055, 0.48 * curtain))
		draw_rect(Rect2(0, 0, w, h * 0.10), Color(0.03, 0.07, 0.09, curtain))
		draw_rect(Rect2(0, h * 0.90, w, h * 0.10), Color(0.03, 0.07, 0.09, curtain))
		var end := release_seconds()
		var opacity := 1.0 - smoothstep(end - motion.duration(0.37), end, elapsed)
		var expansion := 1.0 if motion.reduced else 1.0 + 0.06 * (1.0 - smoothstep(0.0, motion.duration(0.20), elapsed))
		FightHud.stamp(self, str(MatchCeremony.script().releaseCall).to_upper(), Vector2(w * 0.5, h * 0.46), int(78 * scale_factor * expansion), GuildTheme.BRASS, opacity, true)
		return
	var duration := beat_seconds()
	var reveal := 1.0 if phase == "ready" else smoothstep(0.0, motion.duration(0.20), elapsed)
	var fade := 1.0 if phase == "ready" or (online and beat == 2) else 1.0 - smoothstep(duration - motion.duration(0.15), duration, elapsed)
	var opacity := minf(reveal, fade)
	var veil := lerpf(1.0, 0.48, smoothstep(0.0, motion.duration(0.3), elapsed)) if beat == 0 else 0.48
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.045, 0.055, veil))
	draw_rect(Rect2(0, 0, w, h * 0.10), Color("081218"))
	draw_rect(Rect2(0, h * 0.90, w, h * 0.10), Color("081218"))
	var text: String = MatchCeremony.round_call(round_number) if beat == 2 else MatchCeremony.script().opening[beat]
	var font_size := 82 if beat == 2 else 44
	var y := h * 0.49 + motion.distance(12.0) * (1.0 - reveal)
	FightHud.stamp(self, text.to_upper() if beat == 2 else text, Vector2(w * 0.5, y - 22 * scale_factor), int(font_size * scale_factor), GuildTheme.BRASS, opacity)
	if phase == "ready":
		centered(waiting_text, Vector2(w * 0.5, h * 0.64), int(20 * scale_factor), GuildTheme.MUTED)

func win_call() -> String:
	return MatchCeremony.winner_call(score_winner, characters)

func draw_intermission(scale_factor: float) -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.285)
	var accent: Color = GuildTheme.BRASS if score_winner == 2 else FighterSelectPortrait.COLORS[characters[score_winner]]
	var text := win_call()
	var pixels := roundi(56 * scale_factor)
	var width := CombatTypography.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	CombatTypography.rule(self, center + Vector2(0, 38 * scale_factor), width + 18 * scale_factor, accent, 0.95)
	CombatTypography.word(self, text, center, pixels, size.x * 0.80, CombatTypography.PAPER, 1.0, -0.025, 3.0 * scale_factor)
	centered("%d   —   %d" % [score_points[0], score_points[1]], center + Vector2(0, 75 * scale_factor), roundi(22 * scale_factor), GuildTheme.IVORY)
