extends "res://scripts/hearth_personal.gd"
## Hearth's hop has one shared air step. Heights are in pitch units, up is negative.
const PREJUMP := 4
const FLIGHT := 34
const APEX := 84.0
const DASH_FROM := PREJUMP + 4
const DASH_LIFT := 35.0
const FORWARD_PAUSE := 10
const BACK_PAUSE := 8
const BACK_DISTANCE := 24.0
const BACK_TRAVEL_TICKS := 4

var dash_used := false
var dash_age := -1
var dash_pause := 0
var dash_frames := 0
var dash_distance := 0.0
var dash_side := 1
var forward_dash := true
var dash_origin := Vector2.ZERO
var falling := false
var fall_speed := 0.0
var landing_lock := 0
var landing_pose := 0
var tap_side := 0
var tap_at := -100
var horizontal_held := 0

func clear_input() -> void:
	super.clear_input()
	tap_side = 0
	tap_at = -100
	horizontal_held = 0

func reset() -> void:
	super.reset()
	clear_flight()
	landing_lock = 0
	landing_pose = 0

func clear_flight() -> void:
	dash_used = false
	dash_age = -1
	falling = false
	fall_speed = 0.0
	tap_side = 0

func jump(horizontal: int) -> bool:
	if landing_lock or not super.jump(horizontal): return false
	clear_flight()
	landing_pose = 0
	return true

func knockdown(frames: int, face: int) -> void:
	super.knockdown(frames, face)
	clear_flight()
	landing_lock = 0
	landing_pose = 0

func horizontal_tap(value: int) -> bool:
	if value == horizontal_held: return false
	horizontal_held = value
	if value == 0 or air_tick < 0: return false
	var twice := value == tap_side and input_tick - tap_at <= 10
	tap_side = 0 if twice else value
	tap_at = input_tick
	return twice

func begin_dash(side: int, face: int, x: float, cancel: bool) -> void:
	dash_used = true
	dash_age = 0
	dash_side = side
	forward_dash = side == face
	dash_pause = FORWARD_PAUSE if forward_dash else BACK_PAUSE
	if cancel: dash_pause = ceili(dash_pause * .5)
	dash_frames = 5 if forward_dash else BACK_TRAVEL_TICKS
	dash_distance = 36.0 if forward_dash else BACK_DISTANCE
	dash_origin = Vector2(x, y)
	falling = false
	drift = 0.0

func interrupt_dash() -> void:
	if dash_age < 0: return
	dash_age = -1
	falling = true
	fall_speed = 0

func advance() -> float:
	if down_left > 0: return super.advance()
	if air_tick < 0:
		landing_lock = maxi(0, landing_lock - 1)
		landing_pose = maxi(0, landing_pose - 1)
		return 0.0
	air_tick += 1
	if air_tick <= PREJUMP: return 0.0
	if dash_age >= 0:
		dash_age += 1
		if dash_age <= dash_pause: return 0.0
		var travel_tick := dash_age - dash_pause
		if travel_tick <= dash_frames:
			var t := float(travel_tick) / dash_frames
			y = dash_origin.y - DASH_LIFT * t * (2.0 - t)
			return dash_side * dash_distance / dash_frames
		interrupt_dash()
	if falling:
		fall_speed += 1.05
		y += fall_speed
	else:
		var t := minf(1.0, float(air_tick - PREJUMP) / FLIGHT)
		y = -4.0 * APEX * t * (1.0 - t)
	var travel := drift
	if y >= 0.0:
		y = 0.0
		air_tick = -1
		drift = 0.0
		clear_flight()
		landing_pose = 4
	return travel

func hop_pose() -> String:
	if air_tick < 0: return "land"
	if air_tick <= PREJUMP: return "compress" if air_tick <= 2 else "spring"
	if dash_age >= 0:
		if dash_age <= dash_pause: return "tuck"
		return "step_in" if forward_dash else "step_out"
	if falling:
		if fall_speed < 3.2: return "step_in" if forward_dash else "step_out"
		return "tuck" if fall_speed < 6.0 else "descend"
	if air_tick < PREJUMP + 9: return "spring"
	if air_tick <= PREJUMP + 27: return "tuck"
	return "descend"
