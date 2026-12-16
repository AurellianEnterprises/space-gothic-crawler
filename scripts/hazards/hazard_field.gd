class_name HazardField
extends RefCounted

signal changed

var hazards: Array[Hazard] = []


func add(hazard: Hazard) -> void:
	if hazard != null and not hazards.has(hazard):
		hazards.append(hazard)
		changed.emit()


func clear() -> void:
	hazards.clear()
	changed.emit()


func is_dangerous(cell: Vector2i) -> bool:
	for hazard in hazards:
		if hazard.phase() == Hazard.Phase.ON and hazard.cells.has(cell):
			return true
	return false


## Resolve each plate independently against final positions. Death removes enemies
## synchronously, so iterate a copy whenever a plate is live.
func advance(player: PlayerState, enemies: Array[DamageableEntity], hit_player: Callable) -> void:
	if hazards.is_empty():
		return
	# A carrier killed by a plate can add acid during this pass.
	for hazard: Hazard in hazards.duplicate():
		hazard.advance()
		if hazard.phase() != Hazard.Phase.ON:
			continue
		if hazard is VacuumBreach:
			hazard.pull(player, enemies)
		if hazard is SpikeTrap and not hazard.update_occupant(player, enemies):
			continue
		if hazard.cells.has(player.cell):
			hit_player.call(CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, player.cell)
		if hazard is AcidPool and hazard.remaining <= 0:
			hazards.erase(hazard)
		if not hazard.affects_enemies:
			continue
		for enemy: DamageableEntity in enemies.duplicate():
			if hazard.cells.has(enemy.cell):
				enemy.take_damage(CombatConfig.HAZARD_ENEMY_DAMAGE)
	changed.emit()
