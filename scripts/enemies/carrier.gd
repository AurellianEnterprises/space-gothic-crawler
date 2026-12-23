class_name Carrier
extends BasicDemon
## Uses demon pursuit, but a locked burst replaces the melee attack.

var attack: TelegraphedAttack
var next_move_turn := 0


func _init(start: Vector2i, grid: GridMapData, player: PlayerState, board: TelegraphBoard) -> void:
	super(start, grid, player, null, CombatConfig.CARRIER_HP)
	attack = TelegraphedAttack.new(board, self)


func on_shoved() -> void:
	super()
	if attack.is_active() and CombatConfig.SHOVE_CANCELS_WARNING:
		attack.cancel()
		_interrupted = true


func take_turn(turn: int) -> void:
	if not is_alive():
		return
	if _interrupted:
		_interrupted = false
		return
	if attack.is_active():
		if attack.advance(turn, _player.cell):
			take_damage(hp)
		return
	if not awake:
		if not has_line_of_sight(_grid, cell, _player.cell):
			return
		awake = true
		woke_up.emit(self)
	if _try_attack(turn):
		return
	if turn >= next_move_turn:
		# BasicDemon's move calls our _try_attack after a step (#240), so a step that
		# ends next to the knight starts the burst warning this same turn.
		super(turn)
		next_move_turn = turn + 2


func _crate_bash_damage() -> int:
	return CombatConfig.CARRIER_BURST_HALF_HEARTS


## The carrier's "attack" is its burst warning: starts it when cardinally adjacent.
func _try_attack(turn: int) -> bool:
	var offset := _player.cell - cell
	if offset.length_squared() != 1:
		return false
	facing = _dir_from_offset(offset)
	var zone: Array[Vector2i] = [cell]
	zone.append_array(_grid.get_neighbors(cell))
	attack.begin(cell, zone, CombatConfig.CARRIER_BURST_HALF_HEARTS, turn)
	return true


func to_dict() -> Dictionary:
	var row := super()
	row.kind = "carrier"
	row.warning = attack.to_dict()
	row.next_move_turn = next_move_turn
	return row


func restore_state(data: Dictionary, turn: int) -> void:
	super(data, turn)
	next_move_turn = int(data.next_move_turn)
	attack.restore_warning(data.warning, turn)
