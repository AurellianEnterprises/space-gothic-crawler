class_name PlayerState
extends RefCounted
## Where the player is and which way they face. PlayerMovement applies the rules.

var cell: Vector2i
var facing: Facing.Dir


func _init(start_cell: Vector2i, start_facing: Facing.Dir = Facing.Dir.NORTH) -> void:
	cell = start_cell
	facing = start_facing
