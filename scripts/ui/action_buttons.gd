class_name ActionButtons
extends MarginContainer
## The row of on-screen action buttons in the bottom thumb zone.
##
## Fires the same InputMap actions as the keyboard. Layout, sizes and icons are in
## InputConfig. Covers the whole screen but only the buttons themselves catch touches.


## Smaller back button rendered behind a front slot button (ranged mode swap, utility cycle).
## Rejects points that overlap the front button's rect so the front button always wins in the
## shared strip.
class _BackButton extends TextureButton:
	func _has_point(point: Vector2) -> bool:
		if not Rect2(Vector2.ZERO, size).has_point(point):
			return false
		var front := get_parent() as Control
		if front != null and Rect2(Vector2.ZERO, front.size).has_point(position + point):
			return false
		return true


var _utility: PlayerUtility
var _ranged_button: TextureButton
var _ranged_back_button: TextureButton
var _ranged_aiming := false
var _charged_shot_owned := false
var _charged_mode := false
var _ranged_normal_icon: Texture2D
var _ranged_charged_icon: Texture2D
var _ranged_cancel_icon: Texture2D
var _utility_button: TextureButton
var _utility_back_button: TextureButton
var _utility_next_icon_path := ""
var _interact_button: TextureButton
var _interact_available := false
var _buttons := {}


## The on-screen button for a GameActions action, or null.
func get_button(action: StringName) -> TextureButton:
	return _buttons.get(action)


## The smaller back button in the ranged slot (only visible once Charged Shot is owned).
func get_ranged_back_button() -> TextureButton:
	return _ranged_back_button


## The smaller back button in the utility slot (only visible once two utilities are owned).
func get_utility_back_button() -> TextureButton:
	return _utility_back_button


## Shows the utility back button with the next utility's icon; an empty path hides it.
func set_utility_next(icon_path: String) -> void:
	_utility_next_icon_path = icon_path
	_refresh_utility_back()


func _refresh_utility_back() -> void:
	if _utility_back_button == null:
		return
	_utility_back_button.visible = not _utility_next_icon_path.is_empty()
	_utility_back_button.texture_normal = (
		load(_utility_next_icon_path) if _utility_back_button.visible else null
	)


func set_ranged_aiming(active: bool) -> void:
	_ranged_aiming = active
	_refresh_ranged()


func set_charged_shot_owned(owned: bool) -> void:
	_charged_shot_owned = owned
	if not _charged_shot_owned:
		_charged_mode = false
	_refresh_ranged()


func set_charged_mode(active: bool) -> void:
	_charged_mode = active and _charged_shot_owned
	_refresh_ranged()


func _refresh_ranged() -> void:
	if _ranged_button != null:
		if _ranged_aiming:
			_ranged_button.texture_normal = _ranged_cancel_icon
		elif _charged_mode and _charged_shot_owned:
			_ranged_button.texture_normal = _ranged_charged_icon
		else:
			_ranged_button.texture_normal = _ranged_normal_icon
		_ranged_button.self_modulate = Color.WHITE
	if _ranged_back_button != null:
		_ranged_back_button.visible = _charged_shot_owned
		_ranged_back_button.texture_normal = (
			_ranged_normal_icon if _charged_mode else _ranged_charged_icon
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

	_ranged_normal_icon = load(InputConfig.RANGED_NORMAL_ICON)
	_ranged_charged_icon = load(InputConfig.RANGED_CHARGED_ICON)
	_ranged_cancel_icon = load(InputConfig.RANGED_CANCEL_ICON)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	add_child(row)
	for entry: Dictionary in InputConfig.BUTTONS:
		row.add_child(_make_button(entry["action"], load(entry["icon"])))
	_ranged_back_button = _add_back_button(_ranged_button, GameActions.RANGED_MODE)
	_utility_back_button = _add_back_button(_utility_button, GameActions.UTILITY_CYCLE)
	_refresh_ranged()
	_refresh_utility_back()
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


## Adds a smaller back button peeking out from the top-right of `front`, firing `action`.
## Both dual-button slots share this layout so they always match.
func _add_back_button(front: TextureButton, action: StringName) -> TextureButton:
	if front == null:
		return null
	var back := _BackButton.new()
	back.name = String(action)
	back.ignore_texture_size = true
	back.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	back.focus_mode = Control.FOCUS_NONE
	back.show_behind_parent = true
	back.anchor_left = 1.0
	back.anchor_right = 1.0
	back.anchor_top = 0.0
	back.anchor_bottom = 0.0
	back.offset_left = -InputConfig.RANGED_BACK_BUTTON_SIZE
	back.offset_right = 0.0
	back.offset_top = -InputConfig.RANGED_BACK_BUTTON_PEEK
	back.offset_bottom = InputConfig.RANGED_BACK_BUTTON_SIZE - InputConfig.RANGED_BACK_BUTTON_PEEK
	back.visible = false
	back.pressed.connect(GameActions.fire.bind(action))
	back.button_down.connect(back.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	back.button_up.connect(back.set_modulate.bind(Color.WHITE))
	front.add_child(back)
	_buttons[action] = back
	return back
