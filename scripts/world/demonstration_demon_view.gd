class_name DemonstrationDemonView
extends Sprite2D

const MENACING := preload("res://assets/placeholder/enemy_demonstration_menacing_placeholder.svg")
const FEARFUL := preload("res://assets/placeholder/enemy_demonstration_fearful_placeholder.svg")


func refresh(demon: DemonstrationDemon) -> void:
	visible = demon != null and demon.state != DemonstrationDemon.State.DUST
	if visible:
		position = WorldConfig.cell_center(demon.cell)
		texture = FEARFUL if demon.state == DemonstrationDemon.State.FEARFUL else MENACING
