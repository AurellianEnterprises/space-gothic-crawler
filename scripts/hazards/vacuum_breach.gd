class_name VacuumBreach
extends Hazard
## OFF is sealed, WARN is depressurizing, ON is breached.


func _init(cell: Vector2i, offset: int = 0) -> void:
	super([cell], CombatConfig.HAZARD_OFF_TURNS, CombatConfig.HAZARD_WARN_TURNS,
			CombatConfig.HAZARD_ON_TURNS, offset)


## Pulls only the knight if orthogonally adjacent and the breach cell is empty.
func pull_player(player: PlayerState, enemies: Array[DamageableEntity]) -> bool:
	var target := cells[0]
	if player.cell == target:
		return false
	for enemy in enemies:
		if enemy.is_alive() and enemy.cell == target:
			return false
	if player.cell.distance_squared_to(target) == 1:
		player.cell = target
		return true
	return false


## One occupant per tile, including during a simultaneous pull. Resolve ties
## in turn order (knight first, then roster) so the result can be saved.
func pull(player: PlayerState, enemies: Array[DamageableEntity]) -> void:
	var target := cells[0]
	if player.cell == target:
		return
	for enemy in enemies:
		if enemy.is_alive() and enemy.cell == target:
			return
	if pull_player(player, enemies):
		return
	for enemy in enemies:
		if enemy.is_alive() and enemy.cell.distance_squared_to(target) == 1:
			# Warnings are anchored to their origin, including in mid-floor saves.
			if enemy is RushCrawler and enemy.paused:
				enemy.cancel_pause()
			if "attack" in enemy and enemy.attack is TelegraphedAttack:
				enemy.attack.cancel()
			enemy.cell = target
			return
