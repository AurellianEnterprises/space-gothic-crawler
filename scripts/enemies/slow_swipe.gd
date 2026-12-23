class_name SlowSwipe
extends BasicDemon

enum Swing { NONE, CLOSE, LONG }

var _next_move_turn := 0


func _init(start: Vector2i, grid: GridMapData, player: PlayerState, turns: TurnManager = null) -> void:
	super(start, grid, player, turns, CombatConfig.SLOW_SWIPE_HP)


func take_damage(amount: int) -> int:
	if amount <= 0:
		return 0
	return super(maxi(1, amount - CombatConfig.SLOW_SWIPE_RESISTANCE))


func on_shoved() -> void:
	alert_from_ally()


## Each of the three lanes stops independently at solid terrain.
func swing_for(target: Vector2i) -> Swing:
	var front := Facing.offset(facing)
	var side := Vector2i(-front.y, front.x)
	for lane in range(-1, 2):
		var near := cell + front + side * lane
		if not _grid.is_walkable(near):
			continue
		if target == near:
			return Swing.CLOSE
		if target == near + front and _grid.is_walkable(target):
			return Swing.LONG
	return Swing.NONE


func take_turn(turn: int) -> void:
	if not is_alive() or _grid == null or _player == null:
		return
	if not awake:
		if not has_line_of_sight(_grid, cell, _player.cell):
			return
		alert_from_ally()

	if swing_for(_player.cell) != Swing.NONE:
		attacked_player.emit(self, CombatConfig.SLOW_SWIPE_DAMAGE_HALF_HEARTS, cell, Facing.opposite(facing))
		return

	var delta := _player.cell - cell
	var front := Facing.offset(facing)
	if delta != Vector2i.ZERO and delta.x * front.x + delta.y * front.y <= 0:
		var axis := Vector2i(signi(delta.x), 0) if absi(delta.x) > absi(delta.y) else Vector2i(0, signi(delta.y))
		facing = _dir_from_offset(axis)
		return
	if turn < _next_move_turn:
		return
	if _try_bash_crate():
		return
	var step := _find_next_step()
	if step == cell:
		return
	facing = _dir_from_offset(step - cell)
	if DoorBreaking.try_break(_grid, step):
		return
	var origin := cell
	cell = step
	_next_move_turn = turn + CombatConfig.SLOW_SWIPE_MOVE_EVERY_N_TURNS
	moved.emit(self, origin, cell)
	# Move, then act (#240): swing now if the knight is in the swing from the new tile.
	if is_alive() and swing_for(_player.cell) != Swing.NONE:
		attacked_player.emit(self, CombatConfig.SLOW_SWIPE_DAMAGE_HALF_HEARTS, cell, Facing.opposite(facing))


func _crate_bash_damage() -> int:
	return CombatConfig.SLOW_SWIPE_DAMAGE_HALF_HEARTS


func to_dict() -> Dictionary:
	var row := super()
	row.kind = "slow_swipe"
	row.next_move_turn = _next_move_turn
	return row


func restore_state(data: Dictionary, turn: int) -> void:
	super(data, turn)
	_next_move_turn = int(data.next_move_turn)
