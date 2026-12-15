class_name AcidPool
extends Hazard

var remaining: int


func _init(cell: Vector2i, turns: int = CombatConfig.ACID_TURNS) -> void:
	super([cell], 0, 0, 1)
	affects_enemies = false
	remaining = turns


func advance() -> void:
	remaining -= 1
