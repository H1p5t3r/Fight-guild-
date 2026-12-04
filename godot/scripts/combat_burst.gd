class_name CombatBurst
extends RefCounted

const DIRECTORY := "res://assets/fighters/burst/"
const RINGS := preload("res://assets/fighters/burst/pressure-rings.webp")
const TIPS := preload("res://assets/fighters/burst/pressure-tips.webp")
const IMPACT_TICK := CombatModel.BURST_STARTUP
const FRONT_SEAM := 0.69
static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "clips.json"))
static var drawings := {}

static func warm(character: int) -> void:
	if drawings.has(character): return
	var clip: Dictionary = catalog.fighters[character]
	var sheet := load(DIRECTORY + str(clip.file)) as Texture2D
	var cell := Vector2(catalog.cell[0], catalog.cell[1])
	var frames: Array[AtlasTexture] = []
	for cel in clip.ticks.size():
		var texture := AtlasTexture.new()
		texture.atlas = sheet
		texture.region = Rect2(Vector2(cel % 3, cel / 3) * cell, cell)
		texture.filter_clip = true
		frames.append(texture)
	drawings[character] = frames

static func present(sprite: Sprite2D, fighter: Dictionary, scale_world: float) -> Dictionary:
	var character := int(fighter.character)
	var clip: Dictionary = catalog.fighters[character]
	var tick := int(fighter.age)
	var drawing_tick := tick
	if fighter.burstAirBlocked:
		# Keep the open recoil visible in flight. Settle into guard over the grounded penalty.
		var recoil := mini(tick, IMPACT_TICK + 3)
		var grounded := maxi(0, CombatModel.BURST_AIR_LANDING - int(fighter.burstTime))
		drawing_tick = recoil + grounded * (CombatModel.BURST_DURATION - recoil) / CombatModel.BURST_AIR_LANDING
	elif tick > IMPACT_TICK:
		# Space the recoil drawings across the actual recovery. The ring uses unscaled action time.
		var recovery := tick + int(fighter.burstTime) - IMPACT_TICK
		drawing_tick = IMPACT_TICK + (tick - IMPACT_TICK) * (CombatModel.BURST_DURATION - IMPACT_TICK) / recovery
	var cel: int = clip.ticks.size() - 1
	while cel > 0 and int(clip.ticks[cel]) > drawing_tick:
		cel -= 1
	var facing := int(fighter.facing)
	var scale_ink := scale_world / float(catalog.pixels_per_unit)
	sprite.texture = drawings[character][cel]
	sprite.centered = false
	sprite.offset = -Vector2(catalog.sole[0], catalog.sole[1])
	sprite.scale = Vector2(facing, 1) * scale_ink
	sprite.set_meta("burst_cel", cel)
	var chest: Array = clip.centers[cel]
	return {"character": character, "kind": int(fighter.burstKind), "tick": tick, "facing": facing,
		"center": sprite.position + Vector2(float(chest[0]) * facing, chest[1]) * scale_world}

static func draw_rings(canvas: CanvasItem, cues: Array, scale_world: float, front: bool, reduced: bool) -> void:
	for cue in cues:
		var tick := int(cue.tick)
		if tick >= IMPACT_TICK + 16: continue
		var gold := int(cue.kind) == 2
		var windup := tick < IMPACT_TICK
		var age := float(tick - IMPACT_TICK)
		var growth := 1.0 - pow(1.0 - clampf(age / 13.0, 0.0, 1.0), 2)
		var extent := Vector2(244, 195).lerp(Vector2(364, 240), growth)
		var alpha := 1.0 - smoothstep(3.0, 15.0, age)
		if windup:
			var load_amount := clampf(float(tick) / (IMPACT_TICK - 1), 0.0, 1.0)
			extent = Vector2(95, 76).lerp(Vector2(43, 35), load_amount)
			alpha = lerpf(0.14, 0.48, load_amount)
		var turn := 0.0 if reduced else deg_to_rad(lerpf(-5.0, 6.0, growth))
		canvas.draw_set_transform(cue.center, turn * int(cue.facing), Vector2(int(cue.facing), 1) * scale_world)
		var tile := Vector2(int(cue.character) % 3, int(cue.character) / 3 + (2 if gold else 0))
		# Only the outermost spray, chips and glints touch the reach of the gameplay pulse.
		if not windup and not reduced and age < 5:
			var echo := (0.48 if gold else 0.32) * (1.0 - age / 5.0)
			draw_arc_section(canvas, TIPS, tile, Vector2(420 + age * 3, 216 + age * 2), echo, front)
		draw_arc_section(canvas, RINGS, tile, extent, alpha, front)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_arc_section(canvas: CanvasItem, art: Texture2D, tile: Vector2, extent: Vector2, opacity: float, front: bool) -> void:
	# A single split image lets the near rim cross the boots and the far rim pass behind the torso.
	var start := FRONT_SEAM if front else 0.0
	var height := 1.0 - FRONT_SEAM if front else FRONT_SEAM
	var cell := art.get_width() / 3.0
	var source := Rect2((tile + Vector2(0, start)) * cell, Vector2(cell, cell * height))
	var destination := Rect2(-extent * 0.5 + Vector2(0, extent.y * start), extent * Vector2(1, height))
	canvas.draw_texture_rect_region(art, destination, source, Color(1, 1, 1, opacity))
