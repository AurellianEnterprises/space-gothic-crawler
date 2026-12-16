class_name TreasureChest
extends RefCounted
## A floor treasure chest that holds a one-time kill-currency pickup.

var cell: Vector2i
var opened := false


func _init(start_cell: Vector2i, is_opened: bool = false) -> void:
	cell = start_cell
	opened = is_opened


## A closed chest can be opened from its own cell or the cell facing it.
func can_open(player_cell: Vector2i, facing: Facing.Dir) -> bool:
	if opened:
		return false
	return player_cell == cell or Facing.cell_front(player_cell, facing) == cell


## Opens the chest once. Returns false if it was already open.
func open() -> bool:
	if opened:
		return false
	opened = true
	return true


func to_dict() -> Dictionary:
	return {"cell": [cell.x, cell.y], "opened": opened}
