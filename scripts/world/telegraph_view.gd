class_name TelegraphView
extends Node2D

var _board: TelegraphBoard
var _tile: Texture2D = load(WorldConfig.DANGER_TEXTURE)


func setup(board: TelegraphBoard) -> void:
	if _board != null:
		_board.changed.disconnect(queue_redraw)
	_board = board
	_board.changed.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if _board != null:
		for cell in _board.active_cells():
			draw_texture(_tile, cell * WorldConfig.TILE_SIZE)
