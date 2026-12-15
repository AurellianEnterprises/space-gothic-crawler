class_name SwarmUnit
extends DamageableEntity
## Weak melee swarm enemy that spawns in groups and rushes the knight.
##
## Starts asleep and wakes when it has a clear line of sight to the player
## (reusing BasicDemon's Bresenham sight rule). Waking one member wakes every
## living member of its group. Once awake, on each turn it attacks if cardinally
## adjacent to the player, or otherwise steps one cell closer along a shortest
## BFS path (N, E, S, W neighbor order). Never moves and attacks in one turn.

## Emitted once when this unit wakes up.
signal woke_up(unit: SwarmUnit)

## Emitted when this unit steps to a new cell.
signal moved(unit: SwarmUnit, from_cell: Vector2i, to_cell: Vector2i)

## Emitted when this unit attacks an adjacent player.
## Matches BasicDemon.attacked_player so Main hooks both to the same hit path.
signal attacked_player(
	unit: SwarmUnit,
	damage_half_hearts: int,
	from_cell: Vector2i,
	from_direction: Facing.Dir
)

var facing: Facing.Dir = Facing.Dir.SOUTH
var _sleep_through_turn := -1
var awake: bool = false

var _grid: GridMapData
var _player: PlayerState
var _turns_ref: WeakRef
var _group_peers: Array[WeakRef] = []


func _init(
	start_cell: Vector2i,
	grid: GridMapData,
	player: PlayerState,
	turns: TurnManager = null,
	starting_hp: int = CombatConfig.SWARM_UNIT_HP,
	start_facing: Facing.Dir = Facing.Dir.SOUTH
) -> void:
	super(start_cell, starting_hp)
	_grid = grid
	_player = player
	facing = start_facing
	if turns != null:
		_turns_ref = weakref(turns)
	died.connect(_on_died)


## Links this unit to its swarm group using weak references (no reference cycles).
func set_group(members: Array[SwarmUnit]) -> void:
	_group_peers.clear()
	for member in members:
		if member != null and member != self:
			_group_peers.append(weakref(member))


## Wakes this unit and every living peer in its group. Safe to call repeatedly
## or from NoiseBus.
func wake() -> void:
	# Peers can act before or after this unit during the shove turn.
	var turns := _turns_ref.get_ref() as TurnManager if _turns_ref != null else null
	if turns != null and turns.get_turn() == _sleep_through_turn:
		return
	if not is_alive() or awake:
		return
	awake = true
	woke_up.emit(self)
	for peer_ref in _group_peers:
		var peer: SwarmUnit = peer_ref.get_ref() as SwarmUnit
		if peer != null and peer.is_alive() and not peer.awake:
			peer.wake()


## Reacts to a noise event within range by waking this unit and its whole group.
func on_noise(_source_cell: Vector2i, _loudness: int) -> void:
	wake()


## Registers this unit as a TurnManager actor and remembers the manager so
## death removes it from the turn order and occupancy checks see peer actors.
func register_with(turns: TurnManager) -> bool:
	if turns == null:
		return false
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


## Live swarm units occupy their cell and block movement onto it.
func blocks_cell(target_cell: Vector2i) -> bool:
	return is_alive() and cell == target_cell


func on_shoved() -> void:
	if not awake and _turns_ref != null:
		var turns := _turns_ref.get_ref() as TurnManager
		if turns != null:
			_sleep_through_turn = turns.get_turn() + 1


## Runs this unit's turn after the player's action.
func take_turn(turn: int) -> void:
	if turn == _sleep_through_turn:
		return
	if not is_alive() or _grid == null or _player == null:
		return
	if not awake:
		if not BasicDemon.has_line_of_sight(_grid, cell, _player.cell):
			return
		wake()

	for dir: Facing.Dir in Facing.Dir.values():
		if cell + Facing.offset(dir) == _player.cell:
			facing = dir
			attacked_player.emit(
				self,
				CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS,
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


static func _dir_from_offset(delta: Vector2i) -> Facing.Dir:
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == delta:
			return dir
	return Facing.Dir.SOUTH


func _find_next_step() -> Vector2i:
	var step := _bfs_next_step(true)
	if step == cell:
		step = _bfs_next_step(false)
	if step == cell or step == _player.cell:
		return cell
	if not _grid.is_walkable(step) or _is_occupied_by_other_actor(step):
		return cell
	return step


func _bfs_next_step(avoid_actors: bool) -> Vector2i:
	var goal := _player.cell
	if cell == goal:
		return cell
	var queue: Array[Vector2i] = [cell]
	var head := 0
	var first_step: Dictionary[Vector2i, Vector2i] = {}
	var visited: Dictionary[Vector2i, bool] = {cell: true}

	while head < queue.size():
		var current := queue[head]
		head += 1
		for neighbor in _grid.get_neighbors(current):
			if neighbor == goal:
				return first_step[current] if current != cell else cell
			if visited.has(neighbor) or not _grid.is_walkable(neighbor):
				continue
			if avoid_actors and _is_occupied_by_other_actor(neighbor):
				continue
			visited[neighbor] = true
			first_step[neighbor] = neighbor if current == cell else first_step[current]
			queue.append(neighbor)
	return cell


func _is_occupied_by_other_actor(target_cell: Vector2i) -> bool:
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
		"kind": "swarm", "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"awake": awake, "warning": {},
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake


func assign_group_id(ids: Dictionary) -> int:
	if not ids.has(self):
		ids[self] = ids.size()
		for peer in _group_peers:
			var member := peer.get_ref() as SwarmUnit
			if member != null and member.is_alive():
				ids[member] = ids[self]
	return ids[self]
