class_name DashAbility
extends UtilityAbility

signal dashed(origin: Vector2i, destination: Vector2i)

var _elevator: Vector2i


func _init(elevator: Vector2i) -> void:
	_elevator = elevator
	id = &"dash"
	icon_path = "res://assets/placeholder/button_utility_dash_placeholder.svg"
	cooldown_turns = CombatConfig.DASH_COOLDOWN_TURNS


func use(grid: GridMapData, player: PlayerState, targets: Array[DamageableEntity]) -> bool:
	var origin := player.cell
	var step := Facing.offset(player.facing)
	for i in CombatConfig.DASH_DISTANCE:
		var next := player.cell + step
		if next == _elevator or not grid.is_walkable(next):
			break
		if targets.any(func(enemy: DamageableEntity) -> bool: return enemy.is_alive() and enemy.cell == next):
			break
		player.cell = next
	if player.cell == origin:
		return false
	dashed.emit(origin, player.cell)
	return true
