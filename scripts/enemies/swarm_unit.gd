class_name SwarmUnit
extends DamageableEntity
## Always-awake flanker. Escorts shooters out of sight and pins on contact.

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
var awake: bool = true
var herd_max_extra_steps := CombatConfig.HERD_MAX_EXTRA_STEPS

var _grid: GridMapData
var _player: PlayerState
var _turns_ref: WeakRef
## Rebuilt before each step so BFS does not copy the actor list per tile.
var _occupied: Dictionary[Vector2i, bool] = {}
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


## AggroSpread hook: wake exactly as if this unit had seen the knight itself.
func alert_from_ally() -> void:
	wake()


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
	# Spawn and restore always set awake. Explicit sleepers still use group wake.
	if not awake:
		if not BasicDemon.has_line_of_sight(_grid, cell, _player.cell):
			return
		wake()
	if _try_attack():
		return
	for step in CombatConfig.SWARM_MOVE_TILES:
		var crate := CrateBashing.crate_toward(_grid, cell, _player.cell)
		if crate != cell:
			facing = _dir_from_offset(crate - cell)
			CrateBashing.bash(_grid, crate, CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS)
			return
		var next_cell := _find_next_step()
		if next_cell == cell:
			return
		var from_cell := cell
		facing = _dir_from_offset(next_cell - from_cell)
		if DoorBreaking.try_break(_grid, next_cell):
			return
		cell = next_cell
		moved.emit(self, from_cell, cell)
		if not is_alive() or _try_attack():
			return


## Attacks the knight if it is cardinally adjacent. Returns true if it attacked.
func _try_attack() -> bool:
	for dir: Facing.Dir in Facing.Dir.values():
		if cell + Facing.offset(dir) == _player.cell:
			facing = dir
			var turns := _get_turn_manager()
			if turns != null:
				turns.pinned = true
			attacked_player.emit(
				self,
				CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS,
				cell,
				Facing.opposite(dir)
			)
			return true
	return false


static func _dir_from_offset(delta: Vector2i) -> Facing.Dir:
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == delta:
			return dir
	return Facing.Dir.SOUTH


func _find_next_step() -> Vector2i:
	var visible := BasicDemon.has_line_of_sight(_grid, cell, _player.cell)
	var turns := _get_turn_manager()
	_occupied.clear()
	var allies: Array[DamageableEntity] = []
	if turns != null:
		for actor in turns.get_actors():
			if actor == self or not actor is DamageableEntity or not actor.is_alive():
				continue
			if actor.has_method(&"blocks_cell") and actor.blocks_cell(actor.cell):
				_occupied[actor.cell] = true
			if actor is RangedUnit or actor is Grenadier:
				allies.append(actor)
	if not visible:
		var escort := _escort_step(allies)
		if escort != _player.cell:
			return escort
		var open_route := _chase(true, false)
		if not open_route.is_empty():
			return open_route[0]
	else:
		for ally in allies:
			if ally.awake and BasicDemon.has_line_of_sight(_grid, cell, ally.cell):
				var flank := _flank_route(ally.cell)
				if not flank.is_empty():
					if herd_max_extra_steps < 0:
						return flank[0]
					var direct := _chase(true, true)
					# Only the chase includes the knight's tile beyond attack range.
					if direct.is_empty() or flank.size() <= direct.size() - 1 + herd_max_extra_steps:
						return flank[0]
				break
	var route := _chase(true, true, true)
	if route.is_empty():
		route = _chase(false, true, true)
	if route.is_empty():
		route = _chase(true, true, false)
	if route.is_empty():
		route = _chase(false, true, false)
	if route.is_empty() or route[0] == _player.cell or _occupied.has(route[0]):
		return cell
	return route[0]


func _blocked(tile: Vector2i) -> bool:
	return tile == _player.cell or _grid.is_hazard_blocked_for_enemy(tile) or _occupied.has(tile)


func _flank_route(shooter: Vector2i) -> Array[Vector2i]:
	var away := _player.cell - shooter
	for dir: Facing.Dir in Facing.Dir.values():
		var offset := Facing.offset(dir)
		var target := _player.cell + offset
		if offset.x * away.x + offset.y * away.y > 0 and _grid.is_walkable(target) and not _blocked(target):
			return DoorBreaking.path(_grid, cell, {target: true}, _blocked)
	return []


## One multi-goal BFS per priority tier. The knight's cell signals no escort,
## while our current cell means we are already guarding a shooter.
func _escort_step(allies: Array[DamageableEntity]) -> Vector2i:
	var blocked := func(tile: Vector2i) -> bool:
		return not _grid.is_walkable(tile) or _blocked(tile)
	for active in [true, false]:
		var goals := {}
		for ally in allies:
			if ally.awake != active:
				continue
			for near in _grid.get_neighbors(ally.cell):
				if not _grid.is_walkable(near):
					continue
				goals[near] = true
				for outer in _grid.get_neighbors(near):
					if outer != ally.cell:
						goals[outer] = true
		if goals.has(cell):
			return cell
		if not goals.is_empty():
			var path := DoorBreaking.path(_grid, cell, goals, blocked)
			if not path.is_empty():
				return path[0]
	return _player.cell


func _chase(avoid_actors: bool, allow_doors: bool, avoid_boss_hazards: bool = true) -> Array[Vector2i]:
	var blocked := func(tile: Vector2i) -> bool:
		if tile == _player.cell:
			return false
		if not allow_doors and not _grid.is_walkable(tile):
			return true
		var hazard := (
			_grid.is_hazard_blocked_for_enemy(tile)
			if avoid_boss_hazards
			else _grid.is_hard_hazard_blocked_for_enemy(tile)
		)
		return hazard or (avoid_actors and _occupied.has(tile))
	return DoorBreaking.path(_grid, cell, {_player.cell: true}, blocked)


func _get_turn_manager() -> TurnManager:
	if _turns_ref == null:
		return null
	return _turns_ref.get_ref() as TurnManager


func _on_died() -> void:
	var turns := _get_turn_manager()
	if turns != null:
		turns.unregister_actor(self)


func to_dict() -> Dictionary:
	var turns := _turns_ref.get_ref() as TurnManager if _turns_ref != null else null
	return {
		"interrupted": turns != null and _sleep_through_turn == turns.get_turn() + 1,
		"kind": "swarm", "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"awake": awake, "warning": {},
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	_sleep_through_turn = -1
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = true


func assign_group_id(ids: Dictionary) -> int:
	if not ids.has(self):
		ids[self] = ids.size()
		for peer in _group_peers:
			var member := peer.get_ref() as SwarmUnit
			if member != null and member.is_alive():
				ids[member] = ids[self]
	return ids[self]
