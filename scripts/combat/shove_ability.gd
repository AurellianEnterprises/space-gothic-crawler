class_name ShoveAbility
extends UtilityAbility

signal shoved(origin: Vector2i, destination: Vector2i)

const ICON := "res://assets/placeholder/button_utility_shove_placeholder.svg"

var _upgrades: RunUpgrades


func _init(upgrades: RunUpgrades = null) -> void:
	_upgrades = upgrades
	id = &"shove"
	icon_path = ICON
	cooldown_turns = CombatConfig.SHOVE_COOLDOWN_TURNS


func get_cooldown_turns() -> int:
	return cooldown_turns if _upgrades == null else _upgrades.shove_cooldown_turns()


func use(grid: GridMapData, player: PlayerState, targets: Array[DamageableEntity]) -> bool:
	var front := Facing.cell_front(player.cell, player.facing)
	var destination := front + Facing.offset(player.facing) * CombatConfig.SHOVE_DISTANCE
	if destination == player.cell or not grid.is_walkable(destination):
		return false
	var target: DamageableEntity
	for enemy in targets:
		if not enemy.is_alive():
			continue
		if enemy.cell == destination:
			return false
		if enemy.cell == front:
			target = enemy
	if target == null or target.shove_immune:
		return false

	target.cell = destination
	target.on_shoved()
	shoved.emit(front, destination)
	return true
