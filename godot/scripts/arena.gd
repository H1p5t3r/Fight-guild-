extends Control

const TidebreakEffect := preload("res://scripts/tidebreak_effect.gd")

var model: CombatModel
var view := {}
var show_boxes := true
var paused := false
var round_label := ""
var score := [0, 0]
var diagnostics := true
var endless_training := false
var sprites: Array[Sprite2D] = []
var colors := [0, 0]
var hud_faces: Array[Node2D] = []
var weapons: Array[HookWeapon] = []
var collision_layer: Control
var impact_layer: Control
var impact_cues: Array = []
var release_cues: Array = []
var status_cues: Array = []
var overhead_cues: Array = []
var hud_layer: Control
var burst_scoreboard: BurstScoreboard
var burst_cues := []
var feedback := CombatFeedback.new()
var entrance_steels: Array[Vector2] = []
var break_shot := {}
var camera_center := 0.5
var stage_zoom := 1.0
var stage_lift := 0.0
var camera_accent := 1.0
var accent_offset := Vector2.ZERO
var camera_zoom := 1.0
var camera_offset := Vector2.ZERO
var font := GuildTheme.SEMIBOLD
const PROJECTILE_ART = preload("res://assets/fighters/appearance-v3/projectiles.png")
const ACCENT := Color("f4b45e")
const TEXT := Color("f0ede5")
const MUTED := Color("a3b8c7")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	custom_minimum_size = Vector2(720, 430)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	for _p in 2:
		var sprite := Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(sprite)
		sprites.append(sprite)
		var weapon := HookWeapon.new()
		add_child(weapon)
		weapons.append(weapon)
	impact_layer = Control.new()
	impact_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	impact_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(impact_layer)
	impact_layer.draw.connect(draw_impacts)
	collision_layer = Control.new()
	collision_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	collision_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(collision_layer)
	collision_layer.draw.connect(draw_collisions)
	hud_layer = Control.new()
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(hud_layer)
	for p in 2:
		var face := Node2D.new()
		hud_layer.add_child(face)
		hud_faces.append(face)
		face.draw.connect(draw_hud_face.bind(face, p))
	hud_layer.draw.connect(func():
		if not view.is_empty():
			draw_wall_break()
			ArenaStage.draw_footer(hud_layer, int(view.stage), not diagnostics)
			FightHud.draw(hud_layer, view, score, round_label, diagnostics, status_cues, endless_training, false)
			draw_takeout()
			draw_lab_result())
	burst_scoreboard = BurstScoreboard.new()
	burst_scoreboard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst_scoreboard.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(burst_scoreboard)
	burst_scoreboard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func draw_hud_face(canvas: Node2D, side: int) -> void:
	if view.is_empty(): return
	var factor := minf(hud_layer.size.x / 1280.0, 1.0)
	if factor <= 0.0: return
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * factor)
	FightHud.draw_portrait(canvas, int(view.players[side].character), side == 1, hud_layer.size.x / factor)

static func foreground_player(state: Dictionary) -> int:
	var cinematic := SuperAnimation.foreground(state)
	if cinematic >= 0: return cinematic
	return CombatGrabs.foreground_player(state)

func refresh(simulation: CombatModel, state: Dictionary, boxes: bool, frozen: bool) -> void:
	model = simulation
	view = state
	burst_cues.clear()
	burst_scoreboard.present(view)
	show_boxes = boxes
	paused = frozen
	feedback.refresh(view, size)
	impact_cues = CombatImpacts.visible(model.cues.visible_at(int(view.frame)))
	release_cues = model.cues.releases_at(int(view.frame))
	# Reorder only this arena's fighter children so menus keep their own layering.
	var draw_order := [1, 0] if foreground_player(view) == 0 else [0, 1]
	for depth in 2:
		var p: int = draw_order[depth]
		if sprites[p].get_index() != depth * 2: move_child(sprites[p], depth * 2)
		if weapons[p].get_index() != depth * 2 + 1: move_child(weapons[p], depth * 2 + 1)
	var scale_x := size.x / 1000.0
	var floor_y := ArenaStage.floor_line(size)
	var travel := int(view.wallBreakTime) > 0
	var victory := int(view.get("victoryPhase", 0))
	break_shot = StageTravel.compose(view, size, feedback.reduced_motion) if travel else {}
	var camera := ArenaStage.camera(view, size, feedback.reduced_motion)
	camera_center = camera.center
	camera_zoom = camera.zoom
	stage_zoom = camera.zoom
	stage_lift = camera.get("lift", 0.0)
	camera_accent = 1.0
	accent_offset = Vector2.ZERO
	camera_offset = camera.offset
	if not travel and victory == 0:
		var accent := feedback.zoom()
		var focus := screen_point(Vector2(clampf(float(view.get("impactX", 50000)) / 100.0 * scale_x, size.x * 0.2, size.x * 0.8), clampf(floor_y - float(view.get("impactY", 8000)) / 100.0 * scale_x, 180, floor_y)))
		camera_accent = accent
		accent_offset = focus * (1.0 - accent)
		camera_offset = accent_offset + camera_offset * accent
		camera_zoom *= accent
		var impulse := CombatImpacts.impulse(impact_cues, feedback.reduced_motion)
		accent_offset += impulse
		camera_offset += impulse
	for p in 2:
		var fighter: Dictionary = view.players[p]
		var sprite := sprites[p]
		var character := int(fighter.character)
		CombatBurst.warm(character)
		var bursting := int(fighter.get("burstTime", 0)) > 0
		sprite.set_meta("super_role", "")
		var phase: String = FighterArt.PHASES[int(fighter.posePhase)]
		var pose := int(fighter.poseIndex)
		var shot := StageTravel.fighter(view, p, size, feedback.reduced_motion, break_shot) if travel else {}
		var attack := {}
		if travel and int(shot.phase) >= 0:
			phase = FighterArt.PHASES[int(shot.phase)]
			pose = int(shot.pose)
		if not travel or (p == int(break_shot.actor) and break_shot.progress < 0.25):
			attack = FighterArt.attack_pose(model, fighter)
			var presentation := attack
			if presentation.is_empty() and phase == "stance" and int(fighter.move) < 0:
				presentation = FighterArt.stance_idle_pose(character, int(fighter.idleTime))
			if not presentation.is_empty():
				phase = str(presentation.phase)
				pose = int(presentation.pose)
		FighterArt.apply(sprite, character, phase, pose, scale_x * (float(shot.scale) if travel else camera_zoom), fighter.facing, -1 if travel or bursting else int(fighter.idleTime))
		if travel and int(shot.reel_key) >= 0:
			FighterArt.apply(sprite, character, "wall_reel", shot.reel_key, scale_x * shot.scale, -int(break_shot.side))
		elif travel and int(shot.run_key) >= 0:
			if character == 1: CombatMovement.apply_sheet(sprite, "hammer_run", shot.run_key, scale_x * shot.scale, int(break_shot.side))
			else: sprite.scale.x = absf(sprite.scale.x) * int(break_shot.side)
		if not travel:
			var movement_move := model.move(character, fighter.move) if attack.is_empty() and character == 3 and int(fighter.move) in [35, 36, 37, 38] else {}
			CombatMovement.apply(sprite, fighter, model.movement(character), scale_x * camera_zoom, model.locomotion.at(int(view.frame), p), movement_move)
			CombatReactions.apply(sprite, fighter, model.cues.reaction_at(int(view.frame), p), scale_x * camera_zoom)
		sprite.position = shot.position if travel else screen_point(Vector2(fighter.x / 100.0 * scale_x, floor_y - fighter.y / 100.0 * scale_x))
		sprite.rotation = float(shot.angle) if travel else 0.0
		sprite.modulate = Color(1, 1, 1, shot.alpha) if travel else CombatImpacts.tint(p, impact_cues)
		weapons[p].visible = false
		if not travel and character == 4 and fighter.weaponVisible:
			var move := model.move(character, fighter.move)
			var origin := Vector2((fighter.x + fighter.facing * move.hitboxBack) / 100.0 * scale_x, floor_y - (fighter.y + move.bottom) / 100.0 * scale_x)
			var back := Vector2(fighter.weaponBackX / 100.0 * scale_x, floor_y - fighter.weaponBackY / 100.0 * scale_x)
			var tip := Vector2(fighter.weaponTipX / 100.0 * scale_x, floor_y - fighter.weaponTipY / 100.0 * scale_x)
			var hand := screen_point(origin)
			if phase == "full_body_attacks" and pose>=0:
				var frame: Dictionary = FighterArt.sheet(character,phase).frames[pose]
				if frame.has("release_hand"):
					var mark: Array = frame.release_hand
					hand = sprite.position + (Vector2(mark[0],mark[1])+sprite.offset)*sprite.scale
			weapons[p].present(hand, screen_point(back), screen_point(tip), fighter.facing, scale_x * camera_zoom)
	if not travel: CombatGrabs.present(sprites, model, view, scale_x * camera_zoom)
	if not travel: CombatSupers.present(sprites, view, scale_x * camera_zoom)
	if not travel: SuperAnimation.present(sprites, model, view, scale_x * camera_zoom)
	for p in 2:
		var world_scale := scale_x * camera_zoom
		var bursting := not travel and int(view.players[p].get("burstTime", 0)) > 0
		var fighter: Dictionary = view.players[p]
		if victory >= RoundVictory.FALL and (p != int(view.winner) or victory >= RoundVictory.PERFORMING):
			var sprite := sprites[p]
			sprite.material = null
			sprite.modulate = Color.WHITE
			sprite.set_meta("bridge_cel", -1)
			sprite.set_meta("burst_cel", -1)
			for detail in sprite.get_children():
				if detail is CanvasItem: detail.hide()
			weapons[p].hide()
			if p == int(view.winner):
				RoundVictory.apply(sprite, fighter, int(view.victoryTake), int(view.victoryTick), world_scale)
			else:
				RoundVictory.fall(sprite, fighter, int(view.victoryTick), world_scale)
			continue
		var splat: bool = (p != int(break_shot.actor) and break_shot.progress < StageTravel.RELEASE) if travel else int(fighter.reaction) == 4
		if splat:
			var wall_side := int(break_shot.side) if travel else (-1 if int(fighter.x) < 50000 else 1)
			FighterArt.apply(sprites[p], int(fighter.character), "wall_splat", 0, scale_x * float(break_shot.zoom) if travel else world_scale, -wall_side)
			weapons[p].visible = false
		var baked: bool = splat or str(sprites[p].get_meta("phase", "")) == "kit_specials"
		PoseTransitions.prepare(sprites[p],model,view.players[p],world_scale,travel or bursting or splat,model.locomotion.at(int(view.frame),p))
		AttackMotion.update(sprites[p], model, view, p, world_scale, travel or bursting or baked)
		PoseTransitions.finish(sprites[p],int(view.players[p].character),world_scale)
		if weapons[p].visible and int(sprites[p].get_meta("bridge_cel", -1)) >= 0:
			var grips: Dictionary = PoseTransitions.catalog(4).get("rope_grips", {})
			var grip: Array = grips.get(str(sprites[p].get_meta("bridge_cel")), [])
			if not grip.is_empty():
				var facing := int(view.players[p].facing)
				weapons[p].hand = sprites[p].position + Vector2(grip[0] * facing, grip[1]) * world_scale / PoseTransitions.catalog(4).scale
		if bursting:
			burst_cues.append(CombatBurst.present(sprites[p], view.players[p], world_scale))
		else:
			sprites[p].set_meta("burst_cel", -1)
	for p in 2:
		var fighter := int(view.players[p].character)
		var sprite := sprites[p]
		var coat := FighterColors.material_for(fighter, colors[p])
		if sprite.material is ShaderMaterial and sprite.material.shader == AttackMotion.WEIGHT:
			FighterColors.bind(sprite.material, fighter, colors[p])
		else:
			sprite.material = coat
		var trail := sprite.get_node_or_null("SwingInk") as AttackMotion
		if trail: trail.material = FighterColors.material_for(fighter, colors[p], FighterColors.Surface.SWING)
		hud_faces[p].material = coat
		hud_faces[p].queue_redraw()
	status_cues = CombatStatusEffects.place(CombatStatusEffects.describe(view, feedback.reduced_motion), model, view, sprites, scale_x * camera_zoom, screen_point(Vector2(0, floor_y)).y)
	overhead_cues = CombatOverhead.place(CombatOverhead.describe(model, view, feedback.reduced_motion), model, view, sprites, scale_x * camera_zoom)
	queue_redraw()
	hud_layer.queue_redraw()
	collision_layer.queue_redraw()
	impact_layer.queue_redraw()

func draw_impacts() -> void:
	if view.is_empty() or int(view.wallBreakTime) > 0: return
	var sx := size.x / 1000.0
	var project := func(point: Vector2) -> Vector2:
		return screen_point(Vector2(point.x / 100.0 * sx, ArenaStage.floor_line(size) - point.y / 100.0 * sx))
	var ordinary := impact_cues.filter(func(cue: Dictionary) -> bool: return not SuperAnimation.replaces_impact(cue,sprites))
	CombatBurst.draw_rings(impact_layer, burst_cues, sx * camera_zoom, true, feedback.reduced_motion)
	CombatStatusEffects.draw_front(impact_layer, status_cues, sx * camera_zoom)
	CombatOverhead.draw_front(impact_layer, overhead_cues, sx * camera_zoom)
	for cue in impact_cues:
		if int(cue.character) != 4 or int(cue.move) != 15 or (int(cue.flags) & 1) == 0: continue
		if model.action_type(4, 15) != 17 or int(cue.kind) not in [1, 2, 3, 4, 5, 6, 7, 12]: continue
		var move := model.move(4, 15)
		var base_y := float(move.projectileOffsetY) - float(move.projectileHeight) * 0.5
		var dimensions := Vector2(move.projectileWidth, move.projectileHeight) * 0.01
		TidebreakEffect.draw_contact(impact_layer, pitch_point(cue.x, base_y), sx * camera_zoom, cue, dimensions, (float(cue.y) - base_y) * 0.01)
	SuperAnimation.draw_projectile_contacts(impact_layer,impact_cues,project,sx*camera_zoom)
	CombatImpacts.draw(impact_layer, ordinary, project, sx * camera_zoom)
	SuperAnimation.draw_front(impact_layer, sprites, view, sx * camera_zoom)

func pitch_point(x: float, y: float) -> Vector2:
	var sx := size.x / 1000.0
	return screen_point(Vector2(x * 0.01 * sx, ArenaStage.floor_line(size) - y * 0.01 * sx))

func draw_projectiles() -> void:
	if view.is_empty() or int(view.wallBreakTime) > 0: return
	var sx := size.x / 1000.0
	var floor_y := ArenaStage.floor_line(size)
	var unit := sx * camera_zoom
	for pool in model.cues.tidebreak_wash_at(int(view.frame)):
		TidebreakEffect.draw_runout(self, pitch_point(pool.x, pool.y - pool.height * 0.5), unit, pool)
	for fighter in view.players:
		if int(fighter.character) != 4 or int(fighter.move) != 15 or model.action_type(4, 15) != 17: continue
		var move := model.move(4, 15)
		var remaining := int(move.startup) - int(fighter.age)
		if remaining < 1 or remaining > 4 or int(fighter.age) < int(move.projectileSpawnFrame): continue
		var x := float(fighter.x) + int(fighter.facing) * float(move.projectileOffsetX)
		var y := float(fighter.y) + float(move.projectileOffsetY) - float(move.projectileHeight) * 0.5
		TidebreakEffect.draw_scoop(self, pitch_point(x, y), fighter.facing, unit, remaining, Vector2(move.projectileWidth, move.projectileHeight) * 0.01)
	for q in view.get("projectiles", []):
		var character := int(view.players[int(q.owner)].character)
		if character == 4 and int(q.move) == 15 and model.action_type(character, 15) == 17:
			TidebreakEffect.draw_wave(self, pitch_point(q.x, q.y - q.height * 0.5), unit, q)
			continue
		var from := screen_point(Vector2((q.x - q.width * 0.5) / 100.0 * sx, floor_y - (q.y + q.height * 0.5) / 100.0 * sx))
		var extent := Vector2(q.width, q.height) / 100.0 * sx * camera_zoom
		# Flip around the collision rectangle's center. A negative draw-rect width
		# flips the raster without moving its origin; adding its width displaced
		# every left-facing projectile by an entire hitbox.
		var target := Rect2(-extent*0.5,extent)
		var source := Rect2(797, 350, 708, 390) if int(q.kind) == 2 else Rect2(28, 326, 695, 432)
		var art: Texture2D = PROJECTILE_ART
		var custom := FighterArt.projectile_art(character, int(q.move), int(q.life), int(q.age))
		if not custom.is_empty():
			var path: String = FighterArt.DIRECTORY + custom.file
			if not FighterArt.textures.has(custom.file): FighterArt.textures[custom.file] = load(path)
			art = FighterArt.textures[custom.file]
			var r: Array = custom.region
			source = Rect2(r[0], r[1], r[2], r[3])
		draw_set_transform(from+extent*0.5,0.0,Vector2(float(q.facing),1.0))
		draw_texture_rect_region(art,target,source,Color(1,1,1,float(custom.get("opacity",1.0))))
		draw_set_transform(Vector2.ZERO)

func screen_point(point: Vector2) -> Vector2:
	return camera_offset + point * camera_zoom

func label(value: String, point: Vector2, font_size: int = 14, color: Color = TEXT) -> void:
	draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw() -> void:
	if int(view.get("wallBreakTime", 0)) > 0:
		StageTravel.draw_background(self, view, break_shot, feedback.reduced_motion)
		return
	draw_set_transform(accent_offset, 0.0, Vector2.ONE * camera_accent)
	ArenaStage.draw(self, show_boxes, int(view.get("stage", 0)), camera_center, stage_zoom, stage_lift)
	draw_set_transform(Vector2.ZERO)
	# Carry the floor prop across the cut at its pitch coordinate as live play begins.
	var age := int(view.get("frame",0))
	if age < 42:
		var unit := size.x/1000.0*camera_zoom/2.0
		for steel: Vector2 in entrance_steels:
			var tip := screen_point(Vector2(steel.x/100000.0*size.x,ArenaStage.floor_line(size)))
			var home := Transform2D(0,Vector2(steel.y*unit,unit),0,tip)
			EntranceHoningSteel.draw_rod(self,home*EntranceHoningSteel.planted_grip(Vector2.ZERO),false,1.0-smoothstep(15,42,age))
	ArenaStage.draw_boundaries(self, int(view.get("stage", 0)), camera_zoom, camera_offset)
	var sx := size.x / 1000.0
	var floor_y := ArenaStage.floor_line(size)
	if view.is_empty():
		return
	draw_ground_shadows()
	draw_projectiles()
	CombatBurst.draw_rings(self, burst_cues, sx * camera_zoom, false, feedback.reduced_motion)
	SuperAnimation.draw_behind(self, sprites, view, sx * camera_zoom)
	var project := func(point: Vector2) -> Vector2:
		return screen_point(Vector2(point.x / 100.0 * sx, floor_y - point.y / 100.0 * sx))
	for player in 2:
		DashEffects.draw(self, model.locomotion.at(int(view.frame), player), project, sx * camera_zoom)
	CombatImpacts.draw_releases(self, release_cues, project, sx * camera_zoom)
	CombatStatusEffects.draw_behind(self, status_cues, sx * camera_zoom)
	CombatOverhead.draw_behind(self, overhead_cues, sx * camera_zoom)
	# Draw in the stage background before the HUD and before child fighter sprites.
	if int(view.knockoutTime) == 0 and int(view.winner) < 0:
		feedback.draw(self)
	draw_walls()
	for p in 2:
		var fighter: Dictionary = view.players[p]
		var point := screen_point(Vector2(fighter.x / 100.0 * sx, floor_y - fighter.y / 100.0 * sx))
		var px := point.x
		var py := point.y
		if fighter.move >= 0:
			if diagnostics: label("%s · %df" % [model.move_name(fighter.character, fighter.move), fighter.age], Vector2(px + 28, py - 10), 12)
		elif diagnostics:
			var status := "HITSTUN" if fighter.stun else "READY"
			if fighter.burstTime:
				status = "BURST · %s" % TrainingLab.phase(model, fighter)
				if fighter.burstAirBlocked and fighter.y == 0: status += " · %df" % fighter.burstTime
			elif fighter.guarding and view.players[1-p].burstAirBlocked:
				status = "AIR BURST · %df after landing" % CombatModel.BURST_AIR_LANDING
			elif fighter.guarding:
				status = "GUARD BREAK" if fighter.guardBreak else "BLOCK · attacker %+df" % fighter.blockAdvantage
			elif fighter.faultless: status = "FAULTLESS"
			elif fighter.reaction == 1: status = "AIR REEL · %d%% gravity" % fighter.gravityPercent
			elif fighter.reaction == 2: status = "HARD DOWN" if fighter.knockdown == 2 else "SOFT DOWN · AUTO TECH"
			elif fighter.reaction == 3: status = "WAKEUP · %df" % fighter.recoveryTime
			elif fighter.reaction == 4: status = "WALL SPLAT · %df" % fighter.wallSplatTime
			elif fighter.reaction == 5: status = "HOOK PULL · %df" % fighter.pullTime
			elif fighter.prejumpTime: status = "PREJUMP · %df" % fighter.prejumpTime
			elif fighter.landingTime: status = "LANDING · %df" % fighter.landingTime
			elif fighter.running: status = "RUN"
			elif fighter.dashTicks: status = "AIR DASH PAUSE" if fighter.y > 0 and fighter.dashAge == 0 else "AIR DASH" if fighter.y > 0 else "STEP"
			if fighter.counterSlowTime: status += " · ½ SPEED %df" % fighter.counterSlowTime
			label(status, Vector2(clampf(px + 28, 12, size.x - 165), py - 10), 12, Color("f68b79") if fighter.guardBreak else MUTED)
		if fighter.faultless and not fighter.guarding:
			# A quiet field communicates held FD before contact. On block the
			# registered teal impact opens at the actual strike height instead.
			var normal := 0.0 if fighter.facing==1 else PI
			var center := Vector2(px,py-70*sx*camera_zoom)
			var radius := 58.0*sx*camera_zoom
			for side in [-1,1]:
				var mid := normal+float(side)*.83
				draw_arc(center,radius,mid-.38,mid+.38,20,Color("81dcbda8"),maxf(1.0,1.4*sx*camera_zoom),true)
	if paused:
		FightHud.centered(self, "PAUSED", Vector2(size.x * 0.5, 151), 17, GuildTheme.BRASS)
	if diagnostics:
		FightHud.centered(self, "%05d · %s" % [view.frame, "STOP" if view.hitstop else "60HZ"], Vector2(size.x * 0.5, size.y - 9), 12, MUTED)

func draw_lab_result() -> void:
	if not diagnostics or endless_training or not view.get("resultReady", false): return
	var call := MatchCeremony.winner_call(int(view.winner), [view.players[0].character, view.players[1].character])
	FightHud.stamp(hud_layer, call, Vector2(size.x * 0.5, size.y * 0.30), 36, GuildTheme.BRASS)
	FightHud.centered(hud_layer, "Reset to run it back.", Vector2(size.x * 0.5, size.y * 0.30 + 63), 18, MUTED)

func draw_takeout() -> void:
	var ticks := int(view.get("knockoutTime", 0))
	if ticks <= 0: return
	var scale_factor := minf(size.x / 1280.0, size.y / 720.0)
	var snap := 0.0 if feedback.reduced_motion else clampf((ticks - 42) / 6.0, 0.0, 1.0)
	var alpha := smoothstep(0.0, 9.0, ticks)
	var center := Vector2(size.x * 0.5, size.y * 0.31)
	var pixels := roundi((84.0 + 10.0 * snap) * scale_factor)
	CombatTypography.rule(hud_layer, center + Vector2(0, 54 * scale_factor), 300 * scale_factor, CombatTypography.COUNTER, alpha)
	CombatTypography.word(hud_layer, "Takeout!", center, pixels, size.x * 0.78, CombatTypography.PAPER, alpha, -0.055, 5 * scale_factor)

# Presentation reads fixed-tick state, so prediction corrections cannot leave stale effects.
func draw_walls() -> void:
	# Wall health is intentionally hidden. Only a pinned fighter announces a splat.
	for fighter in view.players:
		if fighter.reaction != 4: continue
		var side := -1 if fighter.x < 50000 else 1
		FightHud.stamp(self, "WALL SPLAT", Vector2(size.x * (0.24 if side < 0 else 0.76), 275), 23, ACCENT)

func draw_wall_break() -> void:
	if view.wallBreakTime <= 0: return
	StageTravel.draw_front(hud_layer, view, break_shot, feedback.reduced_motion)
	var progress: float = break_shot.progress
	var arrival := smoothstep(0.72, 0.85, progress) * (1.0 - smoothstep(0.96, 1.0, progress))
	var grants_bonus: bool = model.config[model.config.size() - CombatModel.RULE_COUNT + 23] > 0
	FightHud.centered(hud_layer, "POSITIVE BONUS" if grants_bonus else "NEUTRAL RESET", size * Vector2(0.5, 0.27) + Vector2(0, 60), 18, Color("a8e9b1", arrival), 2)

# Draw the simulation's actual rectangles above the sprites, below the HUD.
func draw_collisions() -> void:
	if not show_boxes or view.is_empty() or model == null or int(view.wallBreakTime) > 0: return
	var sx := size.x / 100000.0
	var floor_y := ArenaStage.floor_line(size)
	collision_layer.draw_set_transform(camera_offset, 0.0, Vector2.ONE * camera_zoom)
	var colors := [Color("67d5ff"), Color("9ce56b"), Color("ff8859")]
	for p in 2:
		for kind in [0, 1, 2, 4]:
			var boxes: PackedInt32Array = model.core.boxes(p, kind)
			for i in range(0, boxes.size(), 4):
				var rect := Rect2(boxes[i] * sx, floor_y - boxes[i + 3] * sx, (boxes[i + 2] - boxes[i]) * sx, (boxes[i + 3] - boxes[i + 1]) * sx)
				var color: Color = Color("d7a7ff") if kind == 4 else colors[kind]
				collision_layer.draw_rect(rect, Color(color, 0.07 if kind == 0 else 0.12))
				collision_layer.draw_rect(rect, color, false, 1.0 if kind == 0 else 2.0)
	var walls: PackedInt32Array = model.core.boxes(-1, 3)
	for i in range(0, walls.size(), 4):
		var wall := Rect2(walls[i] * sx, floor_y - walls[i + 3] * sx, (walls[i + 2] - walls[i]) * sx, (walls[i + 3] - walls[i + 1]) * sx)
		collision_layer.draw_rect(wall, Color("d49cf7", 0.12))
		collision_layer.draw_rect(wall, Color("d49cf7", 0.8), false, 2.0)
	collision_layer.draw_set_transform(Vector2.ZERO)
	collision_layer.draw_string(font, Vector2(460, 129), "WALL · boundary", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("d49cf7"))
	var left := 18.0
	for kind in 3:
		var caption: String = ["HURT · body", "PUSH · spacing", "HIT · active"][kind]
		collision_layer.draw_string(font, Vector2(left, 129), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, colors[kind])
		left += 145.0

func draw_ground_shadows() -> void:
	# Read the lowest body hurtbox, never the weapon or extended attack rectangle.
	# The shadow stays on the world floor and softens as the body leaves it.
	var sx := size.x / 100000.0
	for p in 2:
		var fighter: Dictionary = view.players[p]
		var boxes: PackedInt32Array = model.core.boxes(p, 0)
		if boxes.is_empty(): continue
		var leg := 0
		for i in range(4, boxes.size(), 4):
			if boxes[i + 1] < boxes[leg + 1]: leg = i
		var ground := screen_point(Vector2((boxes[leg] + boxes[leg + 2]) * 0.5 * sx, ArenaStage.floor_line(size)))
		var height := maxf(0, float(fighter.y) / 100.0)
		var width := clampf((boxes[leg + 2] - boxes[leg]) / 200.0, 20.0, 60.0)
		var spread := 1.0 + minf(height / 300.0, 0.5)
		var radius := Vector2(width * spread * 1.15, 5.0 * spread) * size.x / 1000.0 * camera_zoom
		draw_set_transform(ground, 0, radius)
		for ring in 7:
			draw_circle(Vector2.ZERO, 1.0 - ring * 0.10, Color("080d16", 0.075 / (1.0 + height / 120.0)), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		if height < 8.0:
			for side in [-1, 1]:
				var foot: Vector2 = ground + Vector2(side * radius.x * 0.68, 0)
				draw_set_transform(foot, 0, Vector2(radius.x * 0.36, radius.y * 0.55))
				for ring in 4:
					draw_circle(Vector2.ZERO, 1.0 - ring * 0.16, Color("080d16", 0.11 * (1.0 - height / 8.0)), true, -1, true)
				draw_set_transform(Vector2.ZERO)
