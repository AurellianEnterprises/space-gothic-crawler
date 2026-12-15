class_name MinibossView
extends Sprite2D
## Draws a Miniboss's cell and facing. Holds no game state.

const _HIT_TINT := Color(2.5, 2.2, 1.8)
const _HIT_FLASH_SECONDS := 0.25

var _flash: Tween


func _ready() -> void:
	texture = load(WorldConfig.MINIBOSS_TEXTURE)


func show_miniboss(miniboss: Miniboss) -> void:
	visible = miniboss.is_alive()
	if not visible:
		return
	position = WorldConfig.cell_center(miniboss.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * miniboss.facing
	var pips := get_node_or_null(^"HealthPips") as HealthPips
	if pips != null:
		pips.sync_orientation()


## Brightens briefly and fades back, to show the miniboss took a hit.
func flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	modulate = _HIT_TINT
	_flash = create_tween()
	_flash.tween_property(self, ^"modulate", Color.WHITE, _HIT_FLASH_SECONDS)
