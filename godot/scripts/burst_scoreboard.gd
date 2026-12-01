class_name BurstScoreboard
extends Control

# Three aligned plates extracted from the selected Scoreboard Lights artwork.
const LAMPS := preload("res://assets/ui/burst/scoreboard.png")
const TILE := Vector2(480, 112)
# Boundaries fall between physical bulb columns, including the letter spacing.
const COLUMNS := [0, 20, 32, 43, 55, 66, 86, 106, 118, 130, 142, 155, 174,
	194, 206, 218, 230, 243, 264, 283, 295, 307, 319, 331, 347,
	363, 375, 387, 399, 411, 422, 438, 452, 463, 480]
var charge_columns := [-1, -1]
var locked := false

func present(state: Dictionary) -> void:
	var next_lock := bool(state.get("burstLocked", false))
	var changed := locked != next_lock
	locked = next_lock
	for player in 2:
		var units := int(state.players[player].get("burstCharge", 0))
		var count := clampi(units, 0, CombatModel.BURST_MAX) * (COLUMNS.size() - 1) / CombatModel.BURST_MAX
		if charge_columns[player] != count:
			charge_columns[player] = count
			changed = true
	if changed: queue_redraw()

static func meter_rect(area_width: float, player: int) -> Rect2:
	var width := 152.0
	return Rect2(259.0 if player == 0 else area_width - 259.0 - width, 61.5, width, 30.0)

func _draw() -> void:
	if charge_columns[0] < 0 or size.x <= 0: return
	var ui_scale := minf(size.x / 1280.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * ui_scale)
	for player in 2:
		var rect := meter_rect(size.x / ui_scale, player)
		FightHud.plate(self, rect.grow(-0.5), Color("12191eec"), Color("7e7057a6"), 3.5, 1)
		var lamps := Rect2(rect.position + Vector2(3, 0), rect.size - Vector2(6, 0))
		draw_texture_rect_region(LAMPS, lamps, Rect2(Vector2.ZERO, TILE))
		if locked:
			draw_texture_rect_region(LAMPS, lamps, Rect2(Vector2(0, TILE.y * 2), TILE))
			continue
		var count: int = charge_columns[player]
		if count == 0: continue
		var start := 0.0 if player == 0 else float(COLUMNS[COLUMNS.size() - 1 - count])
		var end := float(COLUMNS[count]) if player == 0 else TILE.x
		var section := Rect2(lamps.position + Vector2(lamps.size.x * start / TILE.x, 0),
			Vector2(lamps.size.x * (end - start) / TILE.x, lamps.size.y))
		draw_texture_rect_region(LAMPS, section, Rect2(start, TILE.y, end - start, TILE.y))
	draw_set_transform(Vector2.ZERO)
