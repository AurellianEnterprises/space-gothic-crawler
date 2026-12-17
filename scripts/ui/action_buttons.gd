class_name ActionButtons
extends MarginContainer
## The row of on-screen action buttons in the bottom thumb zone.
##
## Fires the same InputMap actions as the keyboard. Layout, sizes and icons are in
## InputConfig. Covers the whole screen but only the buttons themselves catch touches.


var _utility: PlayerUtility
var _ranged_button: TextureButton
var _ranged_aiming := false
var _utility_button: TextureButton
var _interact_button: TextureButton
var _interact_available := false
var _buttons := {}


## The on-screen button for a GameActions action, or null.
func get_button(action: StringName) -> TextureButton:
	return _buttons.get(action)


func set_ranged_aiming(active: bool) -> void:
	_ranged_aiming = active
	_refresh_ranged()


func _refresh_ranged() -> void:
	if _ranged_button != null:
		_ranged_button.self_modulate = (
			InputConfig.RANGED_AIM_TINT if _ranged_aiming else Color.WHITE
		)


func set_interact_available(available: bool) -> void:
	_interact_available = available
	_refresh_interact()


func _refresh_interact() -> void:
	if _interact_button != null:
		_interact_button.self_modulate = (
			InputConfig.INTERACT_ACTIVE_TINT if _interact_available else Color.WHITE
		)


func set_utility(utility: PlayerUtility) -> void:
	if _utility != null:
		_utility.changed.disconnect(_refresh_utility)
	_utility = utility
	_utility.changed.connect(_refresh_utility)
	_refresh_utility()


func _refresh_utility() -> void:
	var ability := _utility.ability
	_utility_button.texture_normal = load(ability.icon_path) if ability and not ability.icon_path.is_empty() else null
	_utility_button.self_modulate.a = 0.4 if _utility.cooldown_remaining > 0 else 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"margin_bottom", InputConfig.BUTTON_BOTTOM_MARGIN)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	add_child(row)
	for entry: Dictionary in InputConfig.BUTTONS:
		row.add_child(_make_button(entry["action"], load(entry["icon"])))
	_refresh_ranged()
	_refresh_interact()


func _make_button(action: StringName, icon: Texture2D) -> TextureButton:
	var button := TextureButton.new()
	if action == GameActions.RANGED:
		_ranged_button = button
	elif action == GameActions.UTILITY:
		_utility_button = button
	elif action == GameActions.WAIT_INTERACT:
		_interact_button = button
	_buttons[action] = button
	button.name = action
	button.texture_normal = icon
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2.ONE * InputConfig.BUTTON_SIZE
	# Without this, Space and the arrow keys would also operate the buttons.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(GameActions.fire.bind(action))
	button.button_down.connect(button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	button.button_up.connect(button.set_modulate.bind(Color.WHITE))
	return button
