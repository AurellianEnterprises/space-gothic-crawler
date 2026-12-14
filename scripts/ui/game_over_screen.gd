class_name GameOverScreen
extends ColorRect
## Covers the screen when the knight dies. Its one button asks for a new run.
##
## While visible it catches every touch, so nothing behind it can be pressed.

signal restart_requested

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

	var button := TextureButton.new()
	button.name = "RestartButton"
	button.texture_normal = load(WorldConfig.RESTART_TEXTURE)
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2.ONE * InputConfig.BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Without this, Space and the arrow keys could also operate the button.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(restart_requested.emit)
	button.button_down.connect(button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	button.button_up.connect(button.set_modulate.bind(Color.WHITE))
	column.add_child(button)
