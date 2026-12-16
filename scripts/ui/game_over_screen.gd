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
