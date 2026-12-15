class_name ElectricFloor
extends Hazard


func _init(tiles: Array[Vector2i], offset: int = 0) -> void:
	super(tiles, CombatConfig.HAZARD_OFF_TURNS, CombatConfig.HAZARD_WARN_TURNS,
			CombatConfig.HAZARD_ON_TURNS, offset)
