class_name TelegraphView
extends Node2D

var _board: TelegraphBoard
var _tile: Texture2D = load(WorldConfig.DANGER_TEXTURE)
var _diagonal_tile: Texture2D = load(WorldConfig.DIAGONAL_DANGER_TEXTURE)


func setup(board: TelegraphBoard) -> void:
	if _board != null:
		_board.changed.disconnect(queue_redraw)
	_board = board
	_board.changed.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if _board == null:
		return
	var plain := _board.cells_with_style(TelegraphBoard.Style.DEFAULT)
	for cell in plain:
		draw_texture(_tile, cell * WorldConfig.TILE_SIZE)
	# Where lanes overlap, the regular warning is drawn once and wins.
	for cell in _board.cells_with_style(TelegraphBoard.Style.DIAGONAL):
		if not plain.has(cell):
			draw_texture(_diagonal_tile, cell * WorldConfig.TILE_SIZE)
