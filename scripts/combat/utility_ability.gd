class_name UtilityAbility
extends RefCounted

var id: StringName
var icon_path: String
var cooldown_turns: int


## Read on each use, so upgrades can change it mid-floor.
func get_cooldown_turns() -> int:
	return cooldown_turns


func use(_grid: GridMapData, _player: PlayerState, _targets: Array[DamageableEntity]) -> bool:
	return false
