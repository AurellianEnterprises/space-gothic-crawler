class_name Elite
extends BasicDemon
## Close-range counterpart. A heard noise gives it a destination without revealing the knight.

var attack: TelegraphedAttack
var investigating := false
var investigate_cell := Vector2i.ZERO
var _breaking_door := false


func _init(start: Vector2i, grid: GridMapData, player: PlayerState, board: TelegraphBoard) -> void:
	super(start, grid, player, null, CombatConfig.ELITE_HP)
	attack = TelegraphedAttack.new(board, self)


func on_noise(source_cell: Vector2i, _loudness: int) -> void:
	if _breaking_door or not is_alive():
		return
	investigating = true
	investigate_cell = source_cell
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
	var offset := _player.cell - cell
	if offset.length_squared() == 1:
		facing = _dir_from_offset(offset)
		attack.begin(cell, [_player.cell], CombatConfig.ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS, turn)
		return
	var target := investigate_cell if investigating else _player.cell
	var progressed := cell != target and _step_toward(target)
	if investigating and (cell == target or not progressed):
		investigating = false
		awake = false


func _step_toward(target: Vector2i) -> bool:
	var blocked := func(tile: Vector2i) -> bool:
		return tile != target and _is_occupied_by_other_demon(tile)
	var path := DoorBreaking.path(_grid, cell, {target: true}, blocked)
	if path.is_empty():
		return false
	var next := path[0]
	if next == _player.cell or _is_occupied_by_other_demon(next):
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
	row.investigate = [investigate_cell.x, investigate_cell.y] if investigating else []
	return row


func restore_state(data: Dictionary, turn: int) -> void:
	super(data, turn)
	investigating = not data.investigate.is_empty()
	if investigating:
		investigate_cell = Vector2i(data.investigate[0], data.investigate[1])
	attack.restore_warning(data.warning, turn)
