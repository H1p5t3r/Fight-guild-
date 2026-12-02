class_name CombatOverhead
extends RefCounted

# Shared high-guard mark. The saved action age drives every drawing through pause and rollback.
const MARK := preload("res://assets/effects/overhead-cut.svg")
const MARK_SIZE := Vector2(75, 39)
# Includes the first-frame overshoot and rotation, in the mark's own units.
const HALF_BOUNDS := Vector2(45, 27)
const INK_WIDTH := 200.0
const LABEL_HALF_WIDTH := 57.0
const LETTER_COLOR := Color("#fff6db")

static func value(model: CombatModel, base: int, field: String) -> int:
	return model.config[base + CombatModel.FIELDS.find(field)]

static func describe(model: CombatModel, state: Dictionary, reduced: bool = false) -> Array:
	var result := []
	if state.is_empty() or int(state.get("wallBreakTime", 0)) > 0 or int(state.get("pairKind", 0)) > 0: return result
	for p in state.players.size():
		var fighter: Dictionary = state.players[p]
		var move := int(fighter.move)
		if move < 0 or int(fighter.reaction) != 0 or int(fighter.stun) > 0 or int(fighter.contact) > 0 or int(fighter.variant) != 0: continue
		var character := int(fighter.character)
		var base := (character * CombatModel.MOVE_IDS.size() + move) * CombatModel.FIELDS.size()
		# Classify the action's origin, not the fighter's current height: a
		# grounded overhead can hop during startup, while jump-ins never warn.
		if value(model, base, "hitLevel") != 2 or value(model, base, "air") != 0 or value(model, base, "enabled") == 0: continue
		# Throws/captures and non-striking movement cannot be defended by high
		# guard, even if their dormant guard-level field is edited to overhead.
		var action := value(model, base, "actionType")
		if value(model, base, "category") == 4 or action in [1, 7, 8, 10, 11] or value(model, base, "mechanic") in [4, 5]: continue
		if model.config[model.extension_offset(character, -1)] == 1 and model.config[model.extension_offset(character, move) + 1] != 0: continue
		var age := int(fighter.age)
		var startup := value(model, base, "startup")
		# Native charge anticipation extends startup while its button is held.
		if action == 5 and int(fighter.guardButton) != 0: startup = maxi(startup, age + 2)
		var active := value(model, base, "active")
		if age >= startup + mini(2, active): continue
		var angle := 0.0
		var size_factor := 1.0
		var alpha := 1.0
		if not reduced:
			var entry := maxf(0.0, 1.0 - age / 5.0)
			var release := clampf((age - startup + 1.0) / 2.0, 0.0, 1.0)
			angle = deg_to_rad(-5.0 * entry)
			size_factor += 0.12 * entry
			alpha -= 0.55 * release
		result.append({"player": p, "move": move, "age": age, "startup": startup, "facing": int(fighter.facing),
			"angle": angle, "size_factor": size_factor, "alpha": alpha})
	return result

static func clip_anchor(clip: Dictionary, cue: Dictionary) -> Vector2:
	# Sample the illustrated tuck and extension on the same normalized startup clock as the attack cels.
	var at := float(cue.age) * int(clip.timing[0]) / maxi(1, int(cue.startup))
	var keys: Array = clip.overhead_anchors
	var first: Array = keys[0]
	var point := Vector2(first[1], first[2])
	for i in range(1, keys.size()):
		var next: Array = keys[i]
		var destination := Vector2(next[1], next[2])
		if at <= float(next[0]):
			return point.lerp(destination, smoothstep(float(keys[i - 1][0]), float(next[0]), at))
		point = destination
	return point

static func place(cues: Array, model: CombatModel, state: Dictionary, sprites: Array, scale: float, viewport: Vector2) -> Array:
	var result := []
	if cues.is_empty(): return result
	var minimum_width := minf(viewport.x * 0.16, clampf(viewport.x * 0.10, 90.0, 168.0))
	var mark_scale := clampf(MARK_SIZE.x * scale, minimum_width, viewport.x * 0.16) / MARK_SIZE.x
	var margin := HALF_BOUNDS * mark_scale + Vector2(3, 3)
	var top := FightHud.TOP_CLEARANCE * minf(viewport.x / 1248.0, 1.0) + margin.y
	for cue in cues:
		var p := int(cue.player)
		var fighter: Dictionary = state.players[p]
		var character := int(fighter.character)
		var presentation: Dictionary = FighterArt.catalog().fighters[character].get("attack_presentation", {})
		var clip: Dictionary = presentation.get("clips", {}).get(str(cue.move), {})
		var head := Vector2(0, -145)
		if clip.has("overhead_anchors") and sprites[p].get_meta("phase", "") == clip.get("phase"):
			head = clip_anchor(clip, cue)
		else:
			# The third unmasked body box is the head. Weapons and invulnerability do not move this anchor.
			var boxes := model.core.pose_boxes(character, int(fighter.posePhase), int(fighter.poseIndex))
			if boxes.size() >= 12: head = Vector2((boxes[8] + boxes[10]) * 0.005, -boxes[11] * 0.01)
		head = sprites[p].position + head * Vector2(cue.facing, 1) * scale
		var center := head + Vector2(-9 * int(cue.facing) * scale, -mark_scale * HALF_BOUNDS.y - 4.0 * scale)
		var beside := 1.0 - smoothstep(0.0, 18.0 * scale, center.y - top)
		if beside > 0.0:
			# Ease sideways as the head approaches the HUD, including during Crown Split's rise.
			var side_offset := (margin.x + 15.0 * scale) * int(cue.facing)
			var side_x := head.x - side_offset
			if side_x < margin.x or side_x > viewport.x - margin.x: side_x = head.x + side_offset
			center = center.lerp(Vector2(side_x, head.y - 6.0 * scale), beside)
		var placed: Dictionary = cue.duplicate()
		placed.mark_scale = mark_scale
		placed.point = center.clamp(Vector2(margin.x, top), viewport - margin)
		result.append(placed)
	# When both fighters threaten high, give each its own space on the correct side.
	if result.size() == 2 and absf(result[0].point.y - result[1].point.y) < 2.0 * margin.y:
		var left := 0 if sprites[0].position.x <= sprites[1].position.x else 1
		var right := 1 - left
		var separation := 2.0 * margin.x
		if result[right].point.x - result[left].point.x < separation:
			var middle := clampf((result[left].point.x + result[right].point.x) * 0.5, separation, viewport.x - separation)
			result[left].point.x = middle - margin.x
			result[right].point.x = middle + margin.x
	return result

static func draw_front(canvas: CanvasItem, cues: Array) -> void:
	for cue in cues:
		var facing := int(cue.facing)
		var angle := float(cue.angle) * facing
		var extent := MARK_SIZE * float(cue.mark_scale) * float(cue.size_factor)
		canvas.draw_set_transform(cue.point, angle, Vector2(facing, 1))
		canvas.draw_texture_rect(MARK, Rect2(-extent * 0.5, extent), false, Color(1, 1, 1, cue.alpha))
		# Flip the label's seat with the plate, then typeset it left-to-right in both directions.
		var ink_scale := extent.x / INK_WIDTH
		var label_seat := Vector2(-25.0 * facing - 3.0, -8.0) * ink_scale
		canvas.draw_set_transform(cue.point + label_seat.rotated(angle), angle - deg_to_rad(3.0) * facing, Vector2.ONE * ink_scale)
		canvas.draw_string(CombatTypography.FONT, Vector2(-LABEL_HALF_WIDTH, 15), "HIGH",
				HORIZONTAL_ALIGNMENT_CENTER, LABEL_HALF_WIDTH * 2.0, 40, Color(LETTER_COLOR, cue.alpha))
		canvas.draw_set_transform(Vector2.ZERO)
