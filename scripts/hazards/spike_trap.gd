class_name SpikeTrap
extends Hazard
## Always on. Remember the occupant at the last turn boundary, including after resume.

var _occupant_id := 0


func _init(cell: Vector2i, _offset: int = 0) -> void:
	super([cell], 0, 0, 1)


func update_occupant(player: PlayerState, enemies: Array[DamageableEntity]) -> bool:
	var previous := _occupant_id
	_occupant_id = 0
	if player.cell == cells[0]:
		_occupant_id = player.get_instance_id()
	else:
		for enemy in enemies:
			if enemy.cell == cells[0]:
				_occupant_id = enemy.get_instance_id()
				break
	return _occupant_id != 0 and _occupant_id != previous


## Tracks only the knight entering or leaving during a mid-turn step so pending
## enemy entries (e.g. from Shove) still resolve at turn end.
func update_player_step(player: PlayerState) -> bool:
	var player_id := player.get_instance_id()
	if player.cell == cells[0]:
		if _occupant_id == player_id:
			return false
		_occupant_id = player_id
		return true
	if _occupant_id == player_id:
		_occupant_id = 0
	return false
