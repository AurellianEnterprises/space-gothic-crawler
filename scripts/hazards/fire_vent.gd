class_name FireVent
extends Hazard
## Single-cell floor vent that cycles off -> warn -> on and hurts both the knight and enemies.


func _init(cell: Vector2i, offset: int = 0) -> void:
	super([cell], CombatConfig.HAZARD_OFF_TURNS, CombatConfig.HAZARD_WARN_TURNS,
			CombatConfig.HAZARD_ON_TURNS, offset)
