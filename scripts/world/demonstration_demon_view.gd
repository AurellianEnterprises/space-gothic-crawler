class_name DemonstrationDemonView
extends Sprite2D

const MENACING := preload("res://assets/placeholder/enemy_demonstration_menacing_placeholder.svg")
const FEARFUL := preload("res://assets/placeholder/enemy_demonstration_fearful_placeholder.svg")
const BLOOD_PILE := preload("res://assets/placeholder/blood_pile_placeholder.svg")

var blood_pile: Sprite2D


func _init() -> void:
	blood_pile = Sprite2D.new()
	blood_pile.name = &"BloodPile"
	blood_pile.texture = BLOOD_PILE
	blood_pile.show_behind_parent = true
	blood_pile.visible = false
	add_child(blood_pile)


func refresh(demon: DemonstrationDemon) -> void:
	var shown := demon != null and demon.state != DemonstrationDemon.State.DUST
	var fearful := shown and demon.state == DemonstrationDemon.State.FEARFUL
	visible = shown
	blood_pile.visible = fearful
	if shown:
		position = WorldConfig.cell_center(demon.cell)
		texture = FEARFUL if fearful else MENACING
