class_name AggroSpread
extends RefCounted
## Design doc "Aggro Propagation": an enemy that sees the knight alerts allies
## that can see it. Sight uses BasicDemon.has_line_of_sight, so walls and
## closed doors block the alert. The spread is one step only: who sees the
## knight is decided before anyone is alerted, so an alerted ally never passes
## the alert on during the same check.
##
## Only enemies with `alert_from_ally()` take part. The Warden (Miniboss) and
## the final boss have none, so they neither spread nor receive this alert and
## stay in their encounter areas. No randomness; order follows `enemies`.


## Alerts every eligible ally that sees an enemy which sees `knight_cell`.
## Returns the enemies that were alerted (in `enemies` order).
static func spread(enemies: Array, grid: GridMapData, knight_cell: Vector2i) -> Array:
	var spotters: Array = []
	for enemy in enemies:
		if _eligible(enemy) and BasicDemon.has_line_of_sight(grid, enemy.cell, knight_cell):
			spotters.append(enemy)
	var alerted: Array = []
	if spotters.is_empty():
		return alerted
	for ally in enemies:
		if not _eligible(ally) or spotters.has(ally):
			continue
		for spotter in spotters:
			# Trace from the ally's side: the line algorithm is not symmetric on
			# diagonal ties, and the ally is the one who must see the spotter.
			if BasicDemon.has_line_of_sight(grid, ally.cell, spotter.cell):
				ally.call(&"alert_from_ally")
				alerted.append(ally)
				break
	return alerted


static func _eligible(enemy: Variant) -> bool:
	return (
		enemy is DamageableEntity and is_instance_valid(enemy) and enemy.is_alive()
		and enemy.has_method(&"alert_from_ally")
	)
