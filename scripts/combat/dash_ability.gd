class_name DashAbility
extends RefCounted
## Passive discount shared across floors. The activation turn is not a full cooldown turn.

var cooldown := 0
var used_this_turn := false


func ready(upgrades: RunUpgrades) -> bool:
	return cooldown == 0 and upgrades != null and upgrades.level(&"dash") > 0


func consume() -> void:
	cooldown = CombatConfig.DASH_COOLDOWN_TURNS
	used_this_turn = true


func end_turn() -> void:
	if not used_this_turn and cooldown > 0:
		cooldown -= 1
	used_this_turn = false
