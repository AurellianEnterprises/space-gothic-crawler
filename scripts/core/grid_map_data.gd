class_name GridMapData
extends RefCounted
## Plain data for one floor: a fixed-size 2D grid of cell types.
##
## Everything outside the grid counts as WALL, so callers need no bounds checks.

signal door_broken(cell: Vector2i)

## Visual variants of solid wall cells inside rooms.
enum Cover { PILLAR, CRATE }
var cover: Dictionary[Vector2i, Cover] = {}

enum Cell {
	WALL,
	FLOOR,
	DOOR_CLOSED,
	DOOR_OPEN,
	DOOR_BROKEN,
}

## Grid dimensions in cells (read-only; set on construction).
var size: Vector2i:
	get:
		return _size

var _size: Vector2i
var _cells: PackedByteArray
## Optional cage on this floor. Projectiles still pass through its cell.
var movement_blocker := Vector2i(-1, -1)
## Optional predicate func(cell: Vector2i) -> bool marking active hazards enemies avoid.
var hazard_blocks_enemy: Callable


## Creates a grid with every cell set to fill. Negative dimensions become 0.
func _init(grid_size: Vector2i, fill: Cell = Cell.WALL) -> void:
	_size = grid_size.max(Vector2i.ZERO)
	_cells.resize(_size.x * _size.y)
	_cells.fill(fill)


func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _size.x and cell.y < _size.y


func get_cell(cell: Vector2i) -> Cell:
	if not is_in_bounds(cell):
		return Cell.WALL
	return _cells[_index(cell)] as Cell


## Returns false (and changes nothing) if the cell is outside the grid.
func set_cell(cell: Vector2i, type: Cell) -> bool:
	if not is_in_bounds(cell):
		return false
	_cells[_index(cell)] = type
	return true


## Floor, open doors and broken doors can be walked on; walls and closed doors can't.
func is_walkable(cell: Vector2i) -> bool:
	return cell != movement_blocker and is_open(cell)


## True when a floor hazard should stop an enemy from choosing `cell` as a step.
func is_hazard_blocked_for_enemy(cell: Vector2i) -> bool:
	return hazard_blocks_enemy.is_valid() and bool(hazard_blocks_enemy.call(cell))


func is_open(cell: Vector2i) -> bool:
	var type := get_cell(cell)
	return type == Cell.FLOOR or type == Cell.DOOR_OPEN or type == Cell.DOOR_BROKEN


## In-bounds cardinal neighbors, always in N, E, S, W order.
func get_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dir: Facing.Dir in Facing.Dir.values():
		var neighbor := cell + Facing.offset(dir)
		if is_in_bounds(neighbor):
			result.append(neighbor)
	return result


## Walkable cardinal neighbors, always in N, E, S, W order.
func get_walkable_neighbors(cell: Vector2i) -> Array[Vector2i]:
	return get_neighbors(cell).filter(is_walkable)


func _index(cell: Vector2i) -> int:
	return cell.y * _size.x + cell.x
