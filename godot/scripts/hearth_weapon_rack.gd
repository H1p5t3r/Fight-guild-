extends RefCounted

## One physical set per Hearth. Positions are pitch-local world coordinates.
## The combat caller decides when Alloy may attack or retreat. His recovery,
## invulnerability and offline timer never advance a weapon to Hearth's rack.
enum State { STOCKED, OUTBOUND, HELD, FALLING, PLANTED, CARRIED }
const LOADOUT := [&"daggers", &"daggers", &"scythe", &"hatchet", &"broadsword"]
const REACH := 4.0

class Piece:
	var kind: StringName
	var state := State.STOCKED
	var serial := 0
	var area := -1
	var facing := 1
	var release := Vector2.ZERO
	var release_angle := 0.0
	var turns := 0
	var release_scale := 1.0
	var rear_parallax := 0.0
	var anchor := Vector2.ZERO
	var fall_ticks := 1
	var age := 0

	func progress() -> float:
		return clampf(float(age) / fall_ticks, 0.0, 1.0)

	func tip_position() -> Vector2:
		if state != State.FALLING:
			return anchor
		var t := progress()
		return release.lerp(anchor, t) + Vector2.UP * (20.0 * t * (1.0 - t))

var pieces: Array[Piece] = []
var sequence := 0
var delivery_order: Array[String] = []

func _init() -> void:
	for kind: StringName in LOADOUT:
		var piece := Piece.new()
		piece.kind = kind
		pieces.append(piece)

func stock(kind: StringName) -> int:
	var count := 0
	for p in pieces:
		if p.kind == kind and p.state == State.STOCKED:
			count += 1
	return count

func issue(kind: StringName) -> Piece:
	for p in pieces:
		if p.state == State.OUTBOUND:
			return null
	for p in pieces:
		if p.kind == kind and p.state == State.STOCKED:
			sequence += 1
			p.serial = sequence
			p.state = State.OUTBOUND
			return p
	return null

## Instruction empties the rack in one throw. Pieces already on the pitch keep their identity.
func empty_pack(program: Array[String]) -> Array[Piece]:
	delivery_order.clear()
	for kind in program:
		if not delivery_order.has(kind):
			delivery_order.append(kind)
	var launched: Array[Piece] = []
	for p in pieces:
		if p.state == State.STOCKED:
			sequence += 1
			p.serial = sequence
			p.state = State.OUTBOUND
			launched.append(p)
	return launched

func field_weapon(kind: String) -> Piece:
	for p in pieces:
		if p.state == State.HELD:
			return null
	var choice: Piece
	for p in pieces:
		if p.kind == StringName(kind) and p.state in [State.FALLING, State.PLANTED]:
			if choice == null or p.serial < choice.serial:
				choice = p
	return choice

func take_field_weapon(p: Piece) -> bool:
	if p == null or p != field_weapon(String(p.kind)):
		return false
	p.state = State.HELD
	sequence += 1
	p.serial = sequence
	return true

func pickup_rank(p: Piece) -> int:
	var i := delivery_order.find(String(p.kind))
	return delivery_order.size() if i < 0 else i

func catch_weapon(p: Piece) -> bool:
	if not pieces.has(p) or p.state != State.OUTBOUND:
		return false
	for other in pieces:
		if other.state == State.HELD:
			return false
	p.state = State.HELD
	return true

## Hit, block, whiff, interrupt and a cancel into the next call all release
## the same physical piece. This is idempotent across overlapping end events.
func discard(p: Piece, area: int, tip: Vector2, floor_mark: Vector2, facing: int, flight_ticks: int, angle := 0.0, interrupted := false) -> bool:
	if not pieces.has(p):
		return false
	if p.state != State.HELD and not (interrupted and p.state in [State.OUTBOUND, State.CARRIED]):
		return false
	p.area = area
	p.release = tip
	p.release_angle = angle
	p.turns = 0
	p.release_scale = 1.0
	p.rear_parallax = 0.0
	p.anchor = floor_mark
	p.facing = facing
	p.age = 0
	p.fall_ticks = maxi(1, flight_ticks)
	p.state = State.FALLING
	return true

func step() -> void:
	for p in pieces:
		if p.state == State.FALLING:
			p.age += 1
			if p.age >= p.fall_ticks:
				p.state = State.PLANTED

## The newest goes home first. Only two daggers share a delivery. If the
## newest piece is still falling, wait for it instead of taking the older one.
func next_pickup() -> Piece:
	var bundling_daggers := false
	for p in pieces:
		if p.state == State.CARRIED:
			if p.kind != &"daggers":
				return null
			bundling_daggers = true
	var newest: Piece
	for p in pieces:
		if p.state in [State.STOCKED, State.CARRIED]:
			continue
		if bundling_daggers and p.kind != &"daggers":
			continue
		if newest == null or pickup_rank(p) < pickup_rank(newest) or (pickup_rank(p) == pickup_rank(newest) and p.serial > newest.serial):
			newest = p
	if newest != null and newest.state == State.PLANTED:
		return newest
	return null

func collect(p: Piece, area: int, reach: Vector2) -> bool:
	if p == null or p != next_pickup() or p.area != area or p.anchor.distance_to(reach) > REACH:
		return false
	p.state = State.CARRIED
	return true

func ready_to_deliver() -> bool:
	var carrying := false
	for p in pieces:
		if p.state == State.CARRIED:
			carrying = true
			if p.kind != &"daggers":
				return true
	if carrying:
		for p in pieces:
			if p.kind == &"daggers" and p.state not in [State.STOCKED, State.CARRIED]:
				return false
	return carrying

func deliver(area: int, hand: Vector2, hearth_area: int, rack_position: Vector2) -> bool:
	if not ready_to_deliver() or area != hearth_area or hand.distance_to(rack_position) > REACH:
		return false
	for p in pieces:
		if p.state == State.CARRIED:
			p.state = State.STOCKED
			p.area = -1
	if pieces.all(func(p: Piece) -> bool: return p.state == State.STOCKED):
		delivery_order.clear()
	return true
