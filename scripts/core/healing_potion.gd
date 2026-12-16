class_name HealingPotion
extends RefCounted
## A floor healing potion pickup. Stepping onto its cell holds it until drunk.

var cell: Vector2i


func _init(start_cell: Vector2i) -> void:
	cell = start_cell
