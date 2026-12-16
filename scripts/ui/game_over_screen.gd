class_name GameOverScreen
extends ColorRect
## Covers the screen when the knight dies, offering debrief sharing and restart.
##
## While visible it catches every touch, so nothing behind it can be pressed.

signal restart_requested
signal share_requested

const _BACKGROUND := Color(0.05, 0.02, 0.04, 0.88)
const _SKULL_SCALE := 3
const _SPACING := 160
## Placeholder streak-break animation: hull breach, burst, wreckage. It plays once and
## holds the wreckage frame. The bright start doubles as the visual for the death sound.
const EXPLOSION_FRAMES := 3
const EXPLOSION_SECONDS := 1.2
const _EXPLOSION_FLASH := Color(2.0, 2.0, 2.0)

var _explosion: TextureRect
var _explosion_atlas: AtlasTexture
var _explosion_tween: Tween


## Shows the screen. When `streak_broken` is true (this death reset a win streak above 0),
## the station explosion plays above the skull; otherwise it stays hidden.
func show_game_over(streak_broken: bool) -> void:
	if _explosion_tween != null:
		_explosion_tween.kill()
		_explosion_tween = null
	_explosion.visible = streak_broken
	_set_explosion_frame(0.0)
	_explosion.modulate = Color.WHITE
	show()
	if streak_broken:
		_explosion.modulate = _EXPLOSION_FLASH
		_explosion_tween = create_tween().set_parallel()
		_explosion_tween.tween_method(
			_set_explosion_frame, 0.0, float(EXPLOSION_FRAMES - 1), EXPLOSION_SECONDS
		)
		_explosion_tween.tween_property(_explosion, ^"modulate", Color.WHITE, EXPLOSION_SECONDS)


func is_explosion_shown() -> bool:
	return visible and _explosion.visible


## Index of the explosion frame on screen (0 breach, 1 burst, 2 wreckage).
func explosion_frame() -> int:
	return int(_explosion_atlas.region.position.x) / WorldConfig.TILE_SIZE


func _set_explosion_frame(progress: float) -> void:
	var frame := clampi(roundi(progress), 0, EXPLOSION_FRAMES - 1)
	_explosion_atlas.region = Rect2(
		frame * WorldConfig.TILE_SIZE, 0, WorldConfig.TILE_SIZE, WorldConfig.TILE_SIZE
	)


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	color = _BACKGROUND

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", _SPACING)
	center.add_child(column)

	_explosion_atlas = AtlasTexture.new()
	_explosion_atlas.atlas = load(WorldConfig.STATION_EXPLOSION_TEXTURE)
	_explosion = TextureRect.new()
	_explosion.name = "StationExplosion"
	_explosion.texture = _explosion_atlas
	_explosion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_explosion.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_explosion.custom_minimum_size = (
		Vector2.ONE * WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE * _SKULL_SCALE
	)
	_explosion.hide()
	_set_explosion_frame(0.0)
	column.add_child(_explosion)

	var skull := TextureRect.new()
	skull.texture = load(WorldConfig.GAME_OVER_TEXTURE)
	skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull.custom_minimum_size = (
		Vector2.ONE * WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE * _SKULL_SCALE
	)
	column.add_child(skull)

	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	column.add_child(buttons)

	ConfirmPopup.add_icon(
		buttons, "ShareButton", WorldConfig.BUTTON_SHARE_TEXTURE, share_requested.emit
	)
	ConfirmPopup.add_icon(
		buttons, "RestartButton", WorldConfig.RESTART_TEXTURE, restart_requested.emit
	)
