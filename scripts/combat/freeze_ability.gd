class_name FreezeAbility
extends UtilityAbility

const DURATION := 2
const ICON := "res://assets/placeholder/button_utility_freeze_placeholder.svg"


func _init() -> void:
	id = &"freeze"
	icon_path = ICON
	cooldown_turns = 4


func use(_grid: GridMapData, player: PlayerState, targets: Array[DamageableEntity]) -> bool:
	var front := Facing.cell_front(player.cell, player.facing)
	for enemy in targets:
		if enemy.cell == front and enemy.is_alive() and not enemy.shove_immune:
			enemy.frozen_turns = DURATION
			return true
	return false
