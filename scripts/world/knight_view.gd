class_name KnightView
extends Sprite2D
## Draws the player's cell and facing. Holds no game state.

const _HIT_TINT := Color(1.0, 0.15, 0.15)
const _HIT_FLASH_SECONDS := 0.35

var _flash: Tween


func _ready() -> void:
	texture = load(WorldConfig.KNIGHT_TEXTURE)


func show_player(player: PlayerState) -> void:
	position = WorldConfig.cell_center(player.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * player.facing


## Turns red and fades back, to show the knight was hurt.
func flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	modulate = _HIT_TINT
	_flash = create_tween()
	_flash.tween_property(self, ^"modulate", Color.WHITE, _HIT_FLASH_SECONDS)
