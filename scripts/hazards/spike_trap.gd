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
