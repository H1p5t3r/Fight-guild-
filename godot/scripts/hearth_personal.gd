extends RefCounted
## The local DLC fighter's airborne, knockdown, Momentum and motion-input clocks.
const SUPER_COST := 6667
const METER_MAX := 10000
const JUMP_FRAMES := 40
const JUMP_HEIGHT := 93.0
var meter := 0
var y := 0.0
var air_tick := -1
var drift := 0.0
var down_left := 0
var down_length := 0
var down_from_y := 0.0
var down_face := 1
var input_tick := 0
var directions: Array[Vector2i] = []

func reset() -> void:
	meter = 0
	y = 0
	air_tick = -1
	drift = 0
	down_left = 0
	down_length = 0
	clear_input()

func clear_input() -> void:
	input_tick = 0
	directions.clear()

func sample_direction(horizontal: int, low: bool, face: int, advance := false) -> void:
	if advance: input_tick += 1
	var value := Vector2i(input_tick,(2 if low else 5)+clampi(horizontal*face,-1,1))
	if directions.is_empty() or directions.back() != value: directions.append(value)
	while not directions.is_empty() and directions.front().x <= input_tick-32: directions.pop_front()

func motion(sequence: Array, window: int) -> bool:
	var want := sequence.size()-1
	var previous := input_tick
	for n in range(directions.size()-1,-1,-1):
		var sample := directions[n]
		if input_tick-sample.x >= window or previous-sample.x > 8: break
		if sample.y == sequence[want]:
			previous = sample.x
			want -= 1
			if want < 0: return true
	return false

func jump(horizontal: int) -> bool:
	if air_tick >= 0 or down_left > 0: return false
	air_tick = 0
	drift = horizontal*1.8
	return true

func knockdown(frames: int, face: int) -> void:
	down_from_y = y
	air_tick = -1
	drift = 0.0
	down_left = frames
	down_length = frames
	down_face = face

func fall_pose() -> int:
	var age := down_length-down_left
	if age < 4 or down_left < 4: return 0
	if age < 8 or down_left < 7: return 1
	if age < 12 or down_left < 10: return 2
	return 3

func advance() -> float:
	if down_left > 0:
		var age := down_length-down_left+1
		var t := minf(1.0,age/12.0)
		y = lerpf(down_from_y,0.0,t*t) - 28.0*t*(1.0-t)
		down_left -= 1
		return down_face * (2.6 if age <= 12 else (1.1 if age <= 21 else 0.0))
	if air_tick >= 0:
		air_tick += 1
		var t := minf(1.0,float(air_tick)/JUMP_FRAMES)
		y = -4*JUMP_HEIGHT*t*(1-t)
		var travel := drift
		if air_tick >= JUMP_FRAMES:
			air_tick = -1
			drift = 0
		return travel
	return 0.0

func earn(damage: int, attacking: bool, blocked: bool) -> void:
	var rate := (42 if blocked else 105) if attacking else (65 if blocked else 112)
	meter = mini(METER_MAX,meter+damage*rate)
