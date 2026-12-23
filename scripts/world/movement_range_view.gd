class_name MovementRangeView
extends Node2D
## Draws reachable 1-AP short-move tiles, dash tiles, ranged aiming cone tiles, or Charged Shot
## blue cone/committed-line tiles in four distinct colors.
##
## Avoids red (reserved for enemy warnings). Blue is the player's charged-shot telegraph.
## Redraws only when show_ranges(), show_aim_cone(), show_charge_line() or clear() is called;
## never runs in _process.

const SHORT_MOVE_FILL := Color(0.28, 0.78, 0.52, 0.28)
const SHORT_MOVE_BORDER := Color(0.38, 0.92, 0.62, 0.72)
const DASH_FILL := Color(0.92, 0.72, 0.22, 0.28)
const DASH_BORDER := Color(0.98, 0.82, 0.34, 0.78)
const AIM_FILL := Color(0.92, 0.90, 0.82, 0.30)
const AIM_BORDER := Color(0.98, 0.96, 0.88, 0.82)
const CHARGE_FILL := Color(0.25, 0.55, 1.0, 0.34)
const CHARGE_BORDER := Color(0.45, 0.72, 1.0, 0.88)
const _BORDER_WIDTH := 1.0

var short_move_cells: Array[Vector2i] = []
var dash_cells: Array[Vector2i] = []
var aim_cells: Array[Vector2i] = []
var charge_cells: Array[Vector2i] = []


func show_ranges(short_cells: Array[Vector2i], dash: Array[Vector2i]) -> void:
	short_move_cells = short_cells.duplicate()
	dash_cells = dash.duplicate()
	aim_cells.clear()
	charge_cells.clear()
	queue_redraw()


func show_aim_cone(cells: Array[Vector2i]) -> void:
	short_move_cells.clear()
	dash_cells.clear()
	aim_cells = cells.duplicate()
	charge_cells.clear()
	queue_redraw()


## Shows Charged Shot's blue tiles (either the charged aiming cone or the committed line).
func show_charge_line(cells: Array[Vector2i]) -> void:
	short_move_cells.clear()
	dash_cells.clear()
	aim_cells.clear()
	charge_cells = cells.duplicate()
	queue_redraw()


func clear() -> void:
	if (
		short_move_cells.is_empty() and dash_cells.is_empty() and aim_cells.is_empty()
		and charge_cells.is_empty()
	):
		return
	short_move_cells.clear()
	dash_cells.clear()
	aim_cells.clear()
	charge_cells.clear()
	queue_redraw()


func _draw() -> void:
	for cell in short_move_cells:
		_draw_tile(cell, SHORT_MOVE_FILL, SHORT_MOVE_BORDER)
	for cell in dash_cells:
		_draw_tile(cell, DASH_FILL, DASH_BORDER)
	for cell in aim_cells:
		_draw_tile(cell, AIM_FILL, AIM_BORDER)
	for cell in charge_cells:
		_draw_tile(cell, CHARGE_FILL, CHARGE_BORDER)


func _draw_tile(cell: Vector2i, fill: Color, border: Color) -> void:
	var origin := Vector2(cell * WorldConfig.TILE_SIZE)
	var rect := Rect2(origin, Vector2.ONE * WorldConfig.TILE_SIZE)
	draw_rect(rect, fill, true)
	draw_rect(rect.grow(-0.5), border, false, _BORDER_WIDTH)
