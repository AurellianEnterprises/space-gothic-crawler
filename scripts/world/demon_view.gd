class_name DemonView
extends Sprite2D
## Draws a BasicDemon's cell and facing. Holds no game state.


func _ready() -> void:
	texture = load(WorldConfig.BASIC_DEMON_TEXTURE)


func show_demon(demon: BasicDemon) -> void:
	visible = demon.is_alive()
	if not visible:
		return
	position = WorldConfig.cell_center(demon.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * demon.facing
