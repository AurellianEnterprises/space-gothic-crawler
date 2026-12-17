class_name DemonView
extends Sprite2D
## Draws a BasicDemon's cell and facing. Holds no game state.

const _HIT_TINT := Color(2.5, 2.2, 1.8)
const _HIT_FLASH_SECONDS := 0.25

var _flash: Tween


func _ready() -> void:
	texture = load(WorldConfig.BASIC_DEMON_TEXTURE)


func show_demon(demon: BasicDemon) -> void:
	visible = demon.is_alive()
	if not visible:
		return
	if demon is Carrier:
		texture = preload("res://assets/placeholder/carrier_placeholder.svg")
	elif demon is SlowSwipe:
		texture = preload("res://assets/placeholder/slow_swipe_placeholder.svg")
	elif demon is Elite:
		texture = preload("res://assets/placeholder/elite_placeholder.svg")
	position = WorldConfig.cell_center(demon.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * demon.facing


## Brightens briefly and fades back, to show the demon took a hit.
func flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	modulate = _HIT_TINT
	_flash = create_tween()
	_flash.tween_property(self, ^"modulate", Color.WHITE, _HIT_FLASH_SECONDS)
