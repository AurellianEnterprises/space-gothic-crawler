class_name KnightView
extends Sprite2D
## Draws the player's cell and facing. Holds no game state.


func _ready() -> void:
	texture = load(WorldConfig.KNIGHT_TEXTURE)


func show_player(player: PlayerState) -> void:
	position = WorldConfig.cell_center(player.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * player.facing
