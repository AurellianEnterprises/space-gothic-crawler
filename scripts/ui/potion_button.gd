class_name PotionButton
extends MarginContainer
## Small on-screen drink button shown above the action row while holding a potion.
##
## Fires GameActions.DRINK_POTION so gameplay reacts only to actions, never raw touches.

var _button: TextureButton
var _available := false


func get_button() -> TextureButton:
	return _button


func set_available(available: bool) -> void:
	_available = available
	if _button != null:
		_button.visible = _available


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bottom_margin := (
		InputConfig.BUTTON_BOTTOM_MARGIN + InputConfig.BUTTON_SIZE + InputConfig.BUTTON_SPACING
	)
	add_theme_constant_override(&"margin_bottom", bottom_margin)
	add_theme_constant_override(&"margin_right", InputConfig.POTION_BUTTON_RIGHT_MARGIN)

	_button = TextureButton.new()
	_button.name = String(GameActions.DRINK_POTION)
	_button.texture_normal = load(WorldConfig.BUTTON_POTION_TEXTURE)
	_button.ignore_texture_size = true
	_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_button.custom_minimum_size = Vector2.ONE * InputConfig.POTION_BUTTON_SIZE
	_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_button.size_flags_vertical = Control.SIZE_SHRINK_END
	_button.focus_mode = Control.FOCUS_NONE
	_button.visible = _available
	_button.pressed.connect(GameActions.fire.bind(GameActions.DRINK_POTION))
	_button.button_down.connect(_button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	_button.button_up.connect(_button.set_modulate.bind(Color.WHITE))
	add_child(_button)
