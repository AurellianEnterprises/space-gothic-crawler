class_name RushView
extends Sprite2D
## Draws a RushCrawler's cell, facing and crouch pause state. Holds no game state.

const _HIT_TINT := Color(2.5, 2.2, 1.8)
const _HIT_FLASH_SECONDS := 0.25

var _idle_texture: Texture2D
var _crouch_texture: Texture2D
var _flash: Tween


func _ready() -> void:
	_idle_texture = load(WorldConfig.RUSH_CRAWLER_TEXTURE)
	_crouch_texture = load(WorldConfig.RUSH_CRAWLER_CROUCH_TEXTURE)
	texture = _idle_texture


func show_crawler(crawler: RushCrawler) -> void:
	visible = crawler.is_alive()
	if not visible:
		return
	position = WorldConfig.cell_center(crawler.cell)
	# The art faces north, and Facing.Dir counts clockwise quarter turns from north.
	rotation_degrees = 90.0 * crawler.facing
	texture = _crouch_texture if crawler.paused else _idle_texture


## Brightens briefly and fades back, to show the crawler took a hit.
func flash_hit() -> void:
	if _flash != null:
		_flash.kill()
	modulate = _HIT_TINT
	_flash = create_tween()
	_flash.tween_property(self, ^"modulate", Color.WHITE, _HIT_FLASH_SECONDS)
