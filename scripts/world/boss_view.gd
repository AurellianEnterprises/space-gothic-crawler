class_name BossView
extends Sprite2D
## Draws the FinalBoss's cell and facing. Holds no game state.

const _HIT_TINT := Color(1.8, 0.15, 0.35)
const _HIT_FLASH_SECONDS := 0.25

var _flash: Tween


func _ready() -> void:
	texture = load(WorldConfig.BOSS_TEXTURE)


func show_boss(boss: FinalBoss) -> void:
	visible = boss.is_alive()
	if not visible:
		return
	position = WorldConfig.cell_center(boss.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * boss.facing
	var pips := get_node_or_null(^"HealthPips") as HealthPips
	if pips != null:
		pips.sync_orientation()


## Keep the pip bar neutral while the sprite flashes crimson.
func flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	self_modulate = _HIT_TINT
	_flash = create_tween()
	_flash.tween_property(self, ^"self_modulate", Color.WHITE, _HIT_FLASH_SECONDS)
