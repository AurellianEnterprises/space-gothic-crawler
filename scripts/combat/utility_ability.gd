class_name UtilityAbility
extends RefCounted

var id: StringName
var icon_path: String
var cooldown_turns: int


func use(_grid: GridMapData, _player: PlayerState, _targets: Array[DamageableEntity]) -> bool:
	return false
