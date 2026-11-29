class_name DashEffects
extends RefCounted

const DUST := preload("res://assets/effects/movement/run-dust.svg")
const DUST_TICKS := 17
const WAKE_TICKS := 6

# Each line has its own tail, point, height and weight in facing-right space.
const STREAKS := [
	Vector4(-97, -21, -83, 4.4), Vector4(-53, 22, -72, 1.9),
	Vector4(-123, -8, -60, 5.8), Vector4(-76, 7, -48, 3.5),
	Vector4(-99, -29, -34, 2.3), Vector4(-48, -9, -24, 3.0)
]

static func capture(state: Dictionary, prior: Dictionary, fighter: Dictionary, previous_x: int) -> void:
	state.running = bool(fighter.running)
	state.air_uses = int(fighter.airDashUsed)
	var direction := int(fighter.dashDirection)
	if state.running and not prior.get("running", false) and int(fighter.y) == 0:
		state.dust = {"x": previous_x, "y": 0, "direction": direction, "age": 0}
	elif prior.has("dust") and int(prior.dust.age) + 1 < DUST_TICKS:
		state.dust = prior.dust.duplicate()
		state.dust.age += 1

	if state.air_uses > int(prior.get("air_uses", 0)) and int(fighter.dashTicks) > 0:
		state.wake = {"x": previous_x, "y": fighter.y, "direction": direction, "age": 0,
			"hold": int(fighter.dashPause) + (1 if int(fighter.dashAge) == 0 else 0)}
	elif prior.has("wake") and int(fighter.y) > 0 and int(fighter.stun) == 0 and int(fighter.reaction) == 0:
		var wake: Dictionary = prior.wake
		var age := int(wake.age) + 1
		if age < int(wake.hold) + WAKE_TICKS:
			state.wake = wake.duplicate()
			state.wake.age = age

static func draw(canvas: CanvasItem, gait: Dictionary, project: Callable, scale: float) -> void:
	if gait.has("dust"):
		var dust: Dictionary = gait.dust
		var key := 0 if dust.age < 2 else 1 if dust.age < 5 else 2 if dust.age < 9 else 3 if dust.age < 13 else 4
		var point: Vector2 = project.call(Vector2(dust.x, 0))
		canvas.draw_set_transform(point, 0, Vector2(dust.direction, 1) * scale * 0.81)
		var opacity := 1.0 if key < 3 else 0.84 if key == 3 else 0.62
		canvas.draw_texture_rect_region(DUST, Rect2(-146,-62,144,72), Rect2(288*key,0,288,144), Color(1,1,1,opacity))
		canvas.draw_set_transform(Vector2.ZERO)
	if gait.has("wake"):
		var wake: Dictionary = gait.wake
		var origin: Vector2 = project.call(Vector2(wake.x, wake.y))
		canvas.draw_set_transform(origin, 0, Vector2(wake.direction, 1) * scale)
		draw_wake(canvas, int(wake.age), int(wake.hold))
		canvas.draw_set_transform(Vector2.ZERO)

static func draw_wake(canvas: CanvasItem, age: int, hold: int) -> void:
	var released := age >= hold
	var charge := minf(1, float(age + 2) / maxf(2, hold - 1)) if not released else 1.0
	var decay := float(age - hold) / WAKE_TICKS if released else 0.0
	for i in STREAKS.size():
		var line: Vector4 = STREAKS[i]
		# Short dashes of ink align first. Their tips extend toward travel while
		# the fighter is held. On release the tails catch up and break apart.
		var tip := line.y - 24.0 + charge * 29.0 + decay * 24.0
		var span := (line.y - line.x) * lerpf(.52, 1.0, charge) * (1.0 - decay)
		var y := line.z
		var weight := line.w * (1.0 - decay * .7)
		var tail := tip - span
		var ridge := tail + span * .38
		var shape := PackedVector2Array([Vector2(tail,y+1),Vector2(ridge,y-weight),Vector2(tip,y-1),Vector2(ridge+span*.24,y+weight*.55)])
		var ink := Color("294858")
		ink.a = .95 - decay * .5
		canvas.draw_colored_polygon(shape, ink)
		var highlight := PackedVector2Array([Vector2(tail+span*.11,y+.2),Vector2(ridge,y-weight*.78),Vector2(tip-1,y-1),Vector2(ridge+span*.21,y+weight*.24)])
		var pearl := Color("bdebe8") if i % 3 != 0 else Color("f9edc9")
		pearl.a = 1.0 - decay * .55
		canvas.draw_colored_polygon(highlight, pearl)
