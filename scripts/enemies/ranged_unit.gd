class_name RangedUnit
extends DamageableEntity

## Emitted once when this unit first wakes from sight, noise or an ally.
signal woke_up(unit: RangedUnit)

var facing := Facing.Dir.SOUTH
var _interrupted := false
var awake := false
## True while walking toward the last heard noise without sight of the knight.
var investigating := false
var patrolling := false
var investigate_cell := Vector2i.ZERO
## True only while this unit's own door break (and its noise) is resolving.
var _breaking_door := false
## Set by _choose_step when this turn's step backs away from a too-close knight (#240).
var _retreating := false
var attack: TelegraphedAttack
var _grid: GridMapData
var _player: PlayerState
var _turns_ref: WeakRef


func _init(
	start: Vector2i, grid: GridMapData, player: PlayerState, board: TelegraphBoard,
	max_hp: int = CombatConfig.RANGED_UNIT_HP
) -> void:
	super(start, max_hp)
	_grid = grid
	_player = player
	attack = TelegraphedAttack.new(board, self)
	died.connect(_on_died)


func register_with(turns: TurnManager) -> bool:
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


func _on_died() -> void:
	if _turns_ref != null:
		var turns := _turns_ref.get_ref() as TurnManager
		if turns != null:
			turns.unregister_actor(self)


func blocks_cell(target: Vector2i) -> bool:
	return is_alive() and cell == target


func on_shoved() -> void:
	_interrupted = not awake
	if CombatConfig.SHOVE_CANCELS_WARNING and attack.is_active():
		attack.cancel()
		_interrupted = true


## NoiseBus hook: ranged units hear this many cells beyond the noise loudness.
func noise_hearing_bonus() -> int:
	return CombatConfig.RANGED_UNIT_NOISE_HEARING_BONUS


## NoiseBus hook: wake and head for the newest noise source.
func on_noise(source_cell: Vector2i, _loudness: int) -> void:
	if not is_alive() or _breaking_door:
		return
	patrolling = false
	investigating = true
	investigate_cell = source_cell
	_wake()


## AggroSpread hook: drop any investigation or patrol and act on the knight.
func alert_from_ally() -> void:
	if not is_alive():
		return
	investigating = false
	patrolling = false
	_wake()


func _wake() -> void:
	if not awake:
		awake = true
		woke_up.emit(self)


## One step toward the noise source. Arriving (or being stopped next to it by
## someone standing on it, or finding no route) ends the investigation, and the
## unit patrols near the closest reachable cell until it sees the knight or
## hears another noise.
func _investigate_step() -> void:
	if cell == investigate_cell:
		_stop_investigating()
		return
	var actors := _actors()
	var blocked := func(tile: Vector2i) -> bool:
		if _grid.is_hazard_blocked_for_enemy(tile):
			return true
		return tile != investigate_cell and (tile == _player.cell or _occupied(tile, actors))
	var route := DoorBreaking.path(_grid, cell, {investigate_cell: true}, blocked, true)
	investigate_cell = cell if route.is_empty() else route[-1]
	if route.is_empty():
		_stop_investigating()
		return
	var next := route[0]
	_face(next - cell)
	if _try_break_door(next):
		return
	if next == _player.cell or _occupied(next, actors):
		if next == investigate_cell:
			_stop_investigating()
		return
	cell = next
	if cell == investigate_cell:
		_stop_investigating()


func _stop_investigating() -> void:
	investigating = false
	patrolling = true


func _patrol_step() -> void:
	var actors := _actors()
	var next := Elite.choose_patrol_cell(
		_grid, cell, facing, investigate_cell,
		func(tile: Vector2i) -> bool:
			return (
				tile == _player.cell
				or _occupied(tile, actors)
				or _grid.is_hazard_blocked_for_enemy(tile)
			)
	)
	if next == cell:
		return
	_face(next - cell)
	if _try_break_door(next):
		return
	cell = next


func take_turn(turn: int) -> void:
	if _interrupted:
		_interrupted = false
		return
	if not is_alive():
		return
	# Sight of the knight always ends an investigation or patrol, even mid-telegraph.
	if (investigating or patrolling) and BasicDemon.has_line_of_sight(_grid, cell, _player.cell):
		investigating = false
		patrolling = false
	if attack.is_active():
		attack.advance(turn, _player.cell, _shot_reaches_player())
		return
	if investigating:
		_investigate_step()
		return
	if patrolling:
		_patrol_step()
		return
	if not awake:
		if not BasicDemon.has_line_of_sight(_grid, cell, _player.cell):
			return
		_wake()

	if _try_fire(turn):
		return

	var delta := _player.cell - cell
	_retreating = false
	var next := _choose_step(absi(delta.x) + absi(delta.y))
	if next != cell:
		_face(next - cell)
		if _try_break_door(next):
			return
		cell = next
		# Move, then act (#240): a chase step into a clear lane starts the warning now.
		# Backing off from a too-close knight is a retreat and gets no follow-up.
		if is_alive() and not _retreating:
			_try_fire(turn)


## Locks a straight lane through the knight when one is in range. Returns true if it fired.
func _try_fire(turn: int) -> bool:
	var delta := _player.cell - cell
	var distance := absi(delta.x) + absi(delta.y)
	if distance > CombatConfig.RANGED_UNIT_RANGE or (delta.x != 0 and delta.y != 0):
		return false
	var lane: Array[Vector2i] = []
	for i in range(1, CombatConfig.RANGED_UNIT_RANGE + 1):
		var target := cell + delta.sign() * i
		if not _grid.is_open(target):
			break
		lane.append(target)
	if not lane.has(_player.cell):
		return false
	_face(delta.sign())
	attack.begin(cell, lane, CombatConfig.RANGED_UNIT_DAMAGE_HALF_HEARTS, turn)
	return true


## Whether a due shot still reaches the knight. Regular shots always hit their whole lane.
func _shot_reaches_player() -> bool:
	return true


## Breaks a closed door without hearing the noise of our own break (other
## listeners still hear it), so the break doesn't replace our current target.
func _try_break_door(target: Vector2i) -> bool:
	_breaking_door = true
	var broke := DoorBreaking.try_break(_grid, target)
	_breaking_door = false
	return broke


func _face(step: Vector2i) -> void:
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == step:
			facing = dir
			return


func _actors() -> Array[Object]:
	if _turns_ref != null:
		var turns := _turns_ref.get_ref() as TurnManager
		if turns != null:
			return turns.get_actors()
	return []


func _choose_step(distance: int) -> Vector2i:
	var actors := _actors()
	# A door directly between us and the knight blocks a shot even at close range.
	var delta := _player.cell - cell
	if distance == 2 and (delta.x == 0 or delta.y == 0):
		var between := cell + delta.sign()
		if _grid.get_cell(between) == GridMapData.Cell.DOOR_CLOSED and not _grid.is_door_sealed(between):
			return between
	if distance < CombatConfig.RANGED_UNIT_MIN_DISTANCE:
		for neighbor in _grid.get_walkable_neighbors(cell):
			if neighbor == _player.cell:
				return cell
			if (
				not _occupied(neighbor, actors)
				and not _grid.is_hazard_blocked_for_enemy(neighbor)
				and NoiseBus.manhattan_distance(neighbor, _player.cell) > distance
			):
				_retreating = true
				return neighbor
		return cell
	var blocked := func(tile: Vector2i) -> bool:
		return tile != _player.cell and (_occupied(tile, actors) or _grid.is_hazard_blocked_for_enemy(tile))
	var route := DoorBreaking.path(_grid, cell, {_player.cell: true}, blocked)
	if route.is_empty():
		var cross_boss := func(tile: Vector2i) -> bool:
			return tile != _player.cell and (_occupied(tile, actors) or _grid.is_hard_hazard_blocked_for_enemy(tile))
		route = DoorBreaking.path(_grid, cell, {_player.cell: true}, cross_boss)
	if route.is_empty():
		return cell
	var step := route[0]
	if _grid.get_cell(step) == GridMapData.Cell.DOOR_CLOSED:
		return step
	if NoiseBus.manhattan_distance(step, _player.cell) < CombatConfig.RANGED_UNIT_MIN_DISTANCE:
		return cell
	return step


func _occupied(target: Vector2i, actors: Array[Object]) -> bool:
	for actor in actors:
		if actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target):
			return true
	return false


func to_dict() -> Dictionary:
	return {
		"kind": "ranged", "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"interrupted": _interrupted,
		"awake": awake, "warning": attack.to_dict(),
		"investigate": [investigate_cell.x, investigate_cell.y] if investigating or patrolling else [],
		"patrolling": patrolling,
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
	_interrupted = data.get("interrupted", false)
	# Saves before #125 omit "investigate"; saves before #150 omit "patrolling".
	var target: Array = data.get("investigate", [])
	patrolling = data.get("patrolling", false)
	investigating = not patrolling and target.size() == 2
	if investigating or patrolling:
		investigate_cell = Vector2i(int(target[0]), int(target[1]))
	attack.restore_warning(data.warning, _turn)
