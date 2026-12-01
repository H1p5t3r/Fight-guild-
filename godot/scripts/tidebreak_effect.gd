extends RefCounted

const WATER := preload("res://assets/fighters/carving-arc-tidebreak/tidebreak.webp")
const CELL := Vector2(416, 212)
const ROLL := [0, 0, 1, 1, 2, 2, 2, 3, 3, 4, 4, 4, 5, 5]
const WHITEWATER := 6
const BACKWASH := 9

# All twelve paintings share a waterline. The right edge is the breaking lip.
static func paint(canvas: CanvasItem, cel: int, lip: float, width: float, height: float, opacity := 1.0) -> void:
	var tile := Rect2(Vector2(cel % 3, floori(cel / 3.0)) * CELL, CELL)
	canvas.draw_texture_rect_region(WATER, Rect2(lip - width, -height, width, height), tile, Color(1, 1, 1, opacity))

static func begin(canvas: CanvasItem, point: Vector2, facing: int, unit: float) -> void:
	canvas.draw_set_transform(point, 0, Vector2(facing, 1) * unit)

static func draw_scoop(canvas: CanvasItem, point: Vector2, facing: int, unit: float, remaining: int, size: Vector2) -> void:
	var lift := (5.0 - remaining) / 4.0
	begin(canvas, point, facing, unit)
	paint(canvas, BACKWASH, size.x * (0.02 + 0.16 * lift), size.x * (0.40 + 0.48 * lift), size.y * (0.08 + 0.19 * lift), 0.72 + 0.24 * lift)
	if remaining <= 2:
		paint(canvas, 0, size.x * 0.12, size.x * (0.43 + 0.36 * lift), size.y * (0.19 + 0.25 * lift))
	canvas.draw_set_transform(Vector2.ZERO)

static func front_edge(age: int, width: float, speed: float) -> float:
	var offset := clampf(speed * ((age % 6) - 5), -0.67 * width, 0.67 * width)
	if age < 6:
		# The first lip takes over exactly where the scoop leaves the hook.
		offset = lerpf(clampf(-2.5 * speed, -0.32 * width, 0.32 * width), 0.0, age / 5.0)
	return width * 0.5 + offset

static func draw_wave(canvas: CanvasItem, point: Vector2, unit: float, shot: Dictionary) -> void:
	var age := maxi(0, int(shot.age) - 1)
	var size := Vector2(shot.width, shot.height) * 0.01
	var speed := float(shot.vx) * int(shot.facing) * 0.01
	# The collision box steps every six ticks. Roll the shoulder through each
	# footprint, keeping the lip inside its forward edge and the wash on the floor.
	var lip := front_edge(age, size.x, speed)
	var traveled := age * absf(speed)
	var width := minf(2.23 * size.x, 0.81 * size.x + traveled * 1.07)
	var height := size.y * lerpf(0.64, 1.0, minf(1.0, age / 3.0))
	var wake := minf(traveled * 0.66, 1.35 * size.x)
	begin(canvas, point, int(shot.facing), unit)
	if wake > 1.0:
		paint(canvas, BACKWASH + (age / 4) % 2, lip - width * 0.68, width * 0.32 + wake, size.y * 0.15, 0.84)
	var cel: int = ROLL[age % ROLL.size()]
	if int(shot.life) <= 3:
		cel = 3
		height *= 0.79 + 0.07 * int(shot.life)
	paint(canvas, cel, lip, width, height)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_runout(canvas: CanvasItem, point: Vector2, unit: float, end: Dictionary) -> void:
	var age := int(end.age)
	var size := Vector2(end.width, end.height) * 0.01
	var lip := front_edge(int(end.shot_age) - 1, size.x, float(end.vx) * int(end.facing) * 0.01)
	begin(canvas, point, int(end.facing), unit)
	if age < 3:
		paint(canvas, 4, lip, size.x * 2.23, size.y * [0.62, 0.44, 0.31][age], 0.95 - age * 0.08)
	var cel := BACKWASH + mini(2, age / 3)
	paint(canvas, cel, lip, size.x * 2.51, size.y * lerpf(0.26, 0.09, age / 8.0), 1.0 - smoothstep(3, 9, age))
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_contact(canvas: CanvasItem, point: Vector2, unit: float, cue: Dictionary, size: Vector2, impact_height: float) -> void:
	var guarded := int(cue.kind) in [2, 5, 6, 7]
	# Let the foam open slightly on hitstop, then fall with the action clock.
	var beat := int(cue.age) + mini(3, int(cue.screen_age) / 3)
	var width := size.x * (1.27 if guarded else 1.55)
	var height := clampf(impact_height + size.y * 0.44, size.y * 0.78, size.y * 1.19)
	begin(canvas, point, int(cue.facing), unit)
	paint(canvas, BACKWASH + mini(2, beat / 5), width * 0.12, width * 1.47, height * 0.19, 1.0 - smoothstep(6, 14, beat))
	if beat < 10:
		var cel := WHITEWATER if beat < 2 else (WHITEWATER + 1 if beat < 6 else WHITEWATER + 2)
		var lift := 1.0 - 0.64 * smoothstep(5, 10, beat)
		paint(canvas, cel, width * 0.19, width, height * lift, 1.0 - 0.58 * smoothstep(5, 10, beat))
	canvas.draw_set_transform(Vector2.ZERO)
