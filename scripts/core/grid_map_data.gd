class_name GridMapData
extends RefCounted
## Plain data for one floor: a fixed-size 2D grid of cell types.
##
## Everything outside the grid counts as WALL, so callers need no bounds checks.

signal door_broken(cell: Vector2i)
## Emitted when a crate loses HP. `remaining_half_points` is 0 on the breaking hit,
## emitted just before `crate_broken`.
signal crate_hit(cell: Vector2i, remaining_half_points: int)
## Emitted once when a crate's HP reaches 0 and its cell becomes FLOOR.
signal crate_broken(cell: Vector2i)

## Visual variants of solid wall cells inside rooms.
enum Cover { PILLAR, CRATE }
## Which encounter rule sealed a doorway (final boss vs miniboss lock-in).
enum SealKind { BOSS, MINIBOSS }
var cover: Dictionary[Vector2i, Cover] = {}
## Remaining half-points of damaged crates (absent = full max HP).
var crate_hp: Dictionary[Vector2i, int] = {}
## Cells whose crates were broken on this floor (tracked for mid-floor saves).
var broken_crates: Dictionary[Vector2i, bool] = {}
## Door cells sealed by boss or miniboss encounter rules (cannot be opened or broken until unsealed).
var sealed_doors: Dictionary[Vector2i, bool] = {}
## Lock kind per sealed doorway cell (defaults to SealKind.BOSS if absent).
var sealed_door_kinds: Dictionary[Vector2i, SealKind] = {}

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
## Optional predicate func(cell: Vector2i) -> bool marking ordinary floor hazards enemies
## never cross (boss hazards are avoided only when another safe route exists).
var hard_hazard_blocks_enemy: Callable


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


## True when a floor or boss hazard should stop an enemy from choosing `cell` if possible.
func is_hazard_blocked_for_enemy(cell: Vector2i) -> bool:
	return hazard_blocks_enemy.is_valid() and bool(hazard_blocks_enemy.call(cell))


## True when an ordinary floor hazard forbids an enemy from stepping onto `cell`.
func is_hard_hazard_blocked_for_enemy(cell: Vector2i) -> bool:
	if hard_hazard_blocks_enemy.is_valid():
		return bool(hard_hazard_blocks_enemy.call(cell))
	if hazard_blocks_enemy.is_valid():
		var owner: Object = hazard_blocks_enemy.get_object()
		if owner is HazardField:
			return (owner as HazardField).hard_blocks_enemy(cell)
		return bool(hazard_blocks_enemy.call(cell))
	return false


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


## Returns remaining half-points for a crate cell, or 0 if the cell is not a crate.
func get_crate_hp(cell: Vector2i) -> int:
	if not cover.has(cell) or cover[cell] != Cover.CRATE:
		return 0
	return crate_hp.get(cell, CombatConfig.crate_max_half_points())


## Lowers a crate's HP by `half_points` and returns true when the crate breaks.
## Ignores pillars, non-cover cells and non-positive amounts.
func damage_crate(cell: Vector2i, half_points: int) -> bool:
	if half_points <= 0:
		return false
	if not cover.has(cell) or cover[cell] != Cover.CRATE:
		return false
	var current: int = crate_hp.get(cell, CombatConfig.crate_max_half_points())
	var remaining := maxi(0, current - half_points)
	if remaining <= 0:
		cover.erase(cell)
		crate_hp.erase(cell)
		broken_crates[cell] = true
		set_cell(cell, Cell.FLOOR)
		crate_hit.emit(cell, 0)
		crate_broken.emit(cell)
		return true
	crate_hp[cell] = remaining
	crate_hit.emit(cell, remaining)
	return false


## True when `cell` is a sealed door that cannot be opened or broken.
func is_door_sealed(cell: Vector2i) -> bool:
	return sealed_doors.has(cell)


## True when `cell` is sealed by a miniboss room lock-in (caution-tape overlay).
func is_miniboss_door_sealed(cell: Vector2i) -> bool:
	return sealed_doors.has(cell) and sealed_door_kinds.get(cell, SealKind.BOSS) == SealKind.MINIBOSS


## True when `cell` is sealed by the floor 10 final-boss encounter.
func is_boss_door_sealed(cell: Vector2i) -> bool:
	return sealed_doors.has(cell) and sealed_door_kinds.get(cell, SealKind.BOSS) == SealKind.BOSS


## Closes and seals a doorway cell so neither the knight nor enemies can open or break it.
func seal_door(cell: Vector2i, kind: SealKind = SealKind.BOSS) -> bool:
	var type := get_cell(cell)
	if type != Cell.DOOR_OPEN and type != Cell.DOOR_CLOSED and type != Cell.DOOR_BROKEN:
		return false
	set_cell(cell, Cell.DOOR_CLOSED)
	sealed_doors[cell] = true
	sealed_door_kinds[cell] = kind
	return true


## Unseals a sealed doorway cell and leaves it open.
func unseal_door(cell: Vector2i) -> bool:
	if not sealed_doors.erase(cell):
		return false
	sealed_door_kinds.erase(cell)
	set_cell(cell, Cell.DOOR_OPEN)
	return true


func _index(cell: Vector2i) -> int:
	return cell.y * _size.x + cell.x
