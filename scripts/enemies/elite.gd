class_name Elite
extends BasicDemon
## Close-range counterpart. A heard noise gives it a destination without revealing the knight.

const PATROL_RADIUS := 2
const MAX_RANK := 3
## Body colors from ART_DIRECTION.md "Enemy color and rank": teal, violet, pink. Never Danger red.
const RANK_COLORS: Array[Color] = [Color("#3fc4b8"), Color("#b48cf5"), Color("#f7a8e0")]

## Counterpart rank, 1 (base) to MAX_RANK. Higher ranks spawn deeper or at higher streaks with extra HP.
var rank := 1:
	set(value):
		rank = clampi(value, 1, MAX_RANK)
var attack: TelegraphedAttack
var patrolling := false
var investigating := false
var investigate_cell := Vector2i.ZERO
var _breaking_door := false


func _init(
	start: Vector2i,
	grid: GridMapData,
	player: PlayerState,
	board: TelegraphBoard,
	starting_rank: int = 1
) -> void:
	rank = starting_rank
	super(start, grid, player, null, CombatConfig.elite_hp_for_rank(rank))
	attack = TelegraphedAttack.new(board, self)


func on_noise(source_cell: Vector2i, _loudness: int) -> void:
	if _breaking_door or not is_alive():
		return
	patrolling = false
	investigating = true
	investigate_cell = source_cell
	_wake()


## AggroSpread hook: drop any investigation or patrol and pursue the knight.
func alert_from_ally() -> void:
	if not is_alive():
		return
	patrolling = false
	investigating = false
	_wake()


func _wake() -> void:
	if not awake:
		awake = true
		woke_up.emit(self)


func on_shoved() -> void:
	super()
	if attack.is_active() and CombatConfig.SHOVE_CANCELS_WARNING:
		attack.cancel()
		_interrupted = true


func take_turn(turn: int) -> void:
	if not is_alive():
		return
	if has_line_of_sight(_grid, cell, _player.cell):
		patrolling = false
		investigating = false
		_wake()
	if _interrupted:
		_interrupted = false
		return
	if attack.is_active():
		attack.advance(turn, _player.cell)
		return
	if not awake:
		return
	if _try_begin_warning(turn):
		return
	if patrolling:
		_patrol_step()
		return
	var chasing := not investigating
	if chasing and _try_bash_crate():
		return
	var target := investigate_cell if investigating else _player.cell
	var from_cell := cell
	var progressed := cell != target and _step_toward(target)
	if investigating and (cell == investigate_cell or not progressed):
		investigating = false
		patrolling = true
	# Move, then act (#240): a chase step that ends next to the knight starts the warning now.
	if chasing and cell != from_cell and is_alive():
		_try_begin_warning(turn)


## Starts the 1-turn warning on the knight's tile when adjacent. Returns true if it did.
func _try_begin_warning(turn: int) -> bool:
	var offset := _player.cell - cell
	if offset.length_squared() != 1:
		return false
	facing = _dir_from_offset(offset)
	attack.begin(cell, [_player.cell], CombatConfig.ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS, turn)
	return true


func _crate_bash_damage() -> int:
	return CombatConfig.ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS


func _patrol_step() -> void:
	var next := choose_patrol_cell(
		_grid, cell, facing, investigate_cell,
		func(tile: Vector2i) -> bool:
			return (
				tile == _player.cell
				or _is_occupied_by_other_demon(tile)
				or _grid.is_hazard_blocked_for_enemy(tile)
			)
	)
	if next != cell:
		_try_step(next)


## Picks the next patrol cell within PATROL_RADIUS of center using saved facing.
## Reverses only at dead ends; returns from when no legal neighbor is in range.
static func choose_patrol_cell(
	grid: GridMapData,
	from: Vector2i,
	dir: Facing.Dir,
	center: Vector2i,
	is_blocked: Callable
) -> Vector2i:
	var choices: Array[Vector2i] = [
		Facing.cell_front(from, dir), Facing.cell_right(from, dir),
		Facing.cell_left(from, dir), Facing.cell_behind(from, dir),
	]
	for next in choices:
		if NoiseBus.manhattan_distance(next, center) > PATROL_RADIUS:
			continue
		if DoorBreaking.can_enter(grid, next) and not is_blocked.call(next):
			return next
	return from


func _step_toward(target: Vector2i) -> bool:
	var path := _path_toward(target, true)
	var allow_boss_hazard := false
	if path.is_empty() and not investigating:
		path = _path_toward(target, false)
		allow_boss_hazard = not path.is_empty()
	if investigating:
		investigate_cell = cell if path.is_empty() else path[-1]
	if path.is_empty():
		return false
	return _try_step(path[0], allow_boss_hazard)


func _path_toward(target: Vector2i, avoid_boss_hazards: bool) -> Array[Vector2i]:
	var blocked := func(tile: Vector2i) -> bool:
		if tile == _player.cell and tile == target:
			return false
		var hazard := (
			_grid.is_hazard_blocked_for_enemy(tile)
			if avoid_boss_hazards
			else _grid.is_hard_hazard_blocked_for_enemy(tile)
		)
		if hazard:
			return true
		return tile != target and _is_occupied_by_other_demon(tile)
	return DoorBreaking.path(_grid, cell, {target: true}, blocked, investigating)


func _try_step(next: Vector2i, allow_boss_hazard: bool = false) -> bool:
	var hazard_blocked := (
		_grid.is_hard_hazard_blocked_for_enemy(next)
		if allow_boss_hazard
		else _grid.is_hazard_blocked_for_enemy(next)
	)
	if next == _player.cell or _is_occupied_by_other_demon(next) or hazard_blocked:
		return false
	facing = _dir_from_offset(next - cell)
	# The door signal broadcasts noise synchronously to all listeners.
	_breaking_door = true
	var broke := DoorBreaking.try_break(_grid, next)
	_breaking_door = false
	if broke:
		return true
	var previous := cell
	cell = next
	moved.emit(self, previous, cell)
	return true


func to_dict() -> Dictionary:
	var row := super()
	row.kind = "elite"
	row.warning = attack.to_dict()
	row.investigate = [investigate_cell.x, investigate_cell.y] if investigating or patrolling else []
	row.patrolling = patrolling
	# Rank 1 rows stay identical to saves from before #251.
	if rank > 1:
		row.rank = rank
	return row


func restore_state(data: Dictionary, turn: int) -> void:
	rank = int(data.get("rank", 1))
	max_hp = CombatConfig.elite_hp_for_rank(rank)
	super(data, turn)
	patrolling = data.get("patrolling", false)
	investigating = not patrolling and not data.investigate.is_empty()
	if investigating or patrolling:
		investigate_cell = Vector2i(data.investigate[0], data.investigate[1])
	attack.restore_warning(data.warning, turn)
