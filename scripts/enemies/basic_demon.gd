class_name BasicDemon
extends DamageableEntity
## Basic melee demon enemy (v0).
##
## Starts asleep on its spawned cell and wakes when it has a clear Bresenham
## line of sight to the player (no WALL or DOOR_CLOSED in between). Once awake,
## on each turn it attacks if cardinally adjacent to the player, or otherwise
## follows a shortest BFS path (N, E, S, W order), queueing on excessive detours.

## Emitted once when the demon first spots the player and wakes up.
signal woke_up(demon: BasicDemon)

## Emitted when the demon steps to a new cell.
signal moved(demon: BasicDemon, from_cell: Vector2i, to_cell: Vector2i)

## Emitted when the demon attacks an adjacent player.
## `from_cell` is the demon's cell and `from_direction` is the cardinal side
## of the player the attack came from (e.g. NORTH if the demon is north of the player).
signal attacked_player(
	demon: BasicDemon,
	damage_half_hearts: int,
	from_cell: Vector2i,
	from_direction: Facing.Dir
)

const MAX_DETOUR_CELLS := 2

var facing: Facing.Dir = Facing.Dir.SOUTH
var _interrupted := false
var awake: bool = false

var _grid: GridMapData
var _player: PlayerState
var _turns_ref: WeakRef


func _init(
	start_cell: Vector2i,
	grid: GridMapData,
	player: PlayerState,
	turns: TurnManager = null,
	starting_hp: int = CombatConfig.BASIC_DEMON_HP,
	start_facing: Facing.Dir = Facing.Dir.SOUTH
) -> void:
	super(start_cell, starting_hp)
	_grid = grid
	_player = player
	facing = start_facing
	if turns != null:
		_turns_ref = weakref(turns)
	died.connect(_on_died)


## Registers this demon as a TurnManager actor and remembers the manager so
## death removes it from the turn order and occupancy checks see peer actors.
func register_with(turns: TurnManager) -> bool:
	if turns == null:
		return false
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


## Live demons occupy their cell and block movement onto it.
func blocks_cell(target_cell: Vector2i) -> bool:
	return is_alive() and cell == target_cell


func on_shoved() -> void:
	_interrupted = not awake


## Runs this demon's turn after the player's action.
func take_turn(_turn: int) -> void:
	if _interrupted:
		_interrupted = false
		return
	if not is_alive() or _grid == null or _player == null:
		return
	if not awake:
		if not has_line_of_sight(_grid, cell, _player.cell):
			return
		awake = true
		woke_up.emit(self)

	for dir: Facing.Dir in Facing.Dir.values():
		if cell + Facing.offset(dir) == _player.cell:
			facing = dir
			attacked_player.emit(
				self,
				CombatConfig.NORMAL_DEMON_DAMAGE_HALF_HEARTS,
				cell,
				Facing.opposite(dir)
			)
			return

	var next_cell := _find_next_step()
	if next_cell == cell:
		return
	var from_cell := cell
	facing = _dir_from_offset(next_cell - from_cell)
	cell = next_cell
	moved.emit(self, from_cell, cell)


## Returns true if a straight Bresenham line between `from` and `to` has no
## WALL or DOOR_CLOSED cell strictly between the endpoints.
static func has_line_of_sight(grid: GridMapData, from: Vector2i, to: Vector2i) -> bool:
	if from == to:
		return true
	var x0 := from.x
	var y0 := from.y
	var x1 := to.x
	var y1 := to.y
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy

	while true:
		var current := Vector2i(x0, y0)
		if current != from and current != to:
			if _blocks_sight(grid, current):
				return false
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy
	return true


static func _blocks_sight(grid: GridMapData, query_cell: Vector2i) -> bool:
	var type := grid.get_cell(query_cell)
	return type == GridMapData.Cell.WALL or type == GridMapData.Cell.DOOR_CLOSED


static func _dir_from_offset(delta: Vector2i) -> Facing.Dir:
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == delta:
			return dir
	return Facing.Dir.SOUTH


func _find_next_step() -> Vector2i:
	var direct := _bfs_path(false)
	if direct.is_empty():
		return cell
	for tile in direct:
		if not _is_occupied_by_other_demon(tile):
			continue
		var detour := _bfs_path(true)
		if detour.is_empty() or detour.size() > direct.size() + MAX_DETOUR_CELLS:
			# Close the gap on the direct route, then wait behind the blocker.
			return cell if tile == direct[0] else direct[0]
		return detour[0]
	return direct[0]


## Walkable steps in order, excluding the starting cell and the knight.
func _bfs_path(avoid_demons: bool) -> Array[Vector2i]:
	var goal := _player.cell
	if cell == goal:
		return []
	var queue: Array[Vector2i] = [cell]
	var head := 0
	var parent: Dictionary[Vector2i, Vector2i] = {cell: cell}

	while head < queue.size():
		var current := queue[head]
		head += 1
		for neighbor in _grid.get_neighbors(current):
			if neighbor == goal:
				var path: Array[Vector2i] = []
				while current != cell:
					path.append(current)
					current = parent[current]
				path.reverse()
				return path
			if parent.has(neighbor) or not _grid.is_walkable(neighbor):
				continue
			if avoid_demons and _is_occupied_by_other_demon(neighbor):
				continue
			parent[neighbor] = current
			queue.append(neighbor)
	return []


func _is_occupied_by_other_demon(target_cell: Vector2i) -> bool:
	var turns := _get_turn_manager()
	if turns == null:
		return false
	for actor in turns.get_actors():
		if actor != self and actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target_cell):
			return true
	return false


func _get_turn_manager() -> TurnManager:
	if _turns_ref == null:
		return null
	return _turns_ref.get_ref() as TurnManager


func _on_died() -> void:
	var turns := _get_turn_manager()
	if turns != null:
		turns.unregister_actor(self)


func to_dict() -> Dictionary:
	return {
		"kind": "demon", "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"awake": awake, "warning": {},
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
