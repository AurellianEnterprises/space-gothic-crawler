class_name PauseMenu
extends ColorRect

signal resume_requested
signal restart_requested
signal setting_toggled(setting: StringName, enabled: bool)

const PAUSE_ICON := "res://assets/placeholder/button_pause_placeholder.svg"
const RESUME_ICON := "res://assets/placeholder/button_wait_interact_placeholder.svg"

var _buttons := VBoxContainer.new()
var _details := VBoxContainer.new()
var _tree := SkillTreeView.new()
var _sound_button: TextureButton
var _vibration_button: TextureButton
var _shake_button: TextureButton
var _sound_on := true
var _vibration_on := true
var _shake_on := true
var _restart: TextureButton
## Dimmed popup over the menu holding the confirm check and the close X side by side.
var _restart_popup := ColorRect.new()
@onready var _corner: MarginContainer = $"../PauseCorner"


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.05, 0.02, 0.04, 0.88)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_button(_corner, "Pause", PAUSE_ICON, GameActions.fire.bind(GameActions.PAUSE))
	hidden.connect(_corner.show)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_buttons.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	center.add_child(_buttons)
	_button(_buttons, "Resume", RESUME_ICON, resume_requested.emit)
	_button(_buttons, "Tree", WorldConfig.BUTTON_TREE_TEXTURE, _show_tree.bind(true))

	var settings_row := HBoxContainer.new()
	settings_row.name = "SettingsRow"
	settings_row.alignment = BoxContainer.ALIGNMENT_CENTER
	settings_row.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	_buttons.add_child(settings_row)
	_sound_button = _button(
		settings_row, "SoundToggle", WorldConfig.BUTTON_SOUND_ON_TEXTURE,
		_toggle_setting.bind(&"sound_on")
	)
	_vibration_button = _button(
		settings_row, "VibrationToggle", WorldConfig.BUTTON_VIBRATION_ON_TEXTURE,
		_toggle_setting.bind(&"vibration_on")
	)
	_shake_button = _button(
		settings_row, "ShakeToggle", WorldConfig.BUTTON_SHAKE_ON_TEXTURE,
		_toggle_setting.bind(&"shake_on")
	)

	_restart = _button(_buttons, "Restart", WorldConfig.RESTART_TEXTURE, _request_restart)

	_details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_details)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_child(scroll)
	_tree.name = "SkillTreeView"
	_tree.read_only = true
	scroll.add_child(_tree)
	_button(_details, "Close", WorldConfig.BUTTON_CLOSE_TEXTURE, _show_tree.bind(false))
	_build_restart_popup()
	hidden.connect(_close_restart_popup)
	_refresh_toggle_icons()


## Added last so it draws above the menu. Its backdrop stops taps from reaching the
## buttons underneath; a tap outside the two buttons does nothing.
func _build_restart_popup() -> void:
	_restart_popup.name = "RestartPopup"
	_restart_popup.color = Color(0.0, 0.0, 0.0, 0.6)
	_restart_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_restart_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_restart_popup.hide()
	add_child(_restart_popup)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_restart_popup.add_child(center)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	center.add_child(row)
	_button(row, "ConfirmRestart", WorldConfig.BUTTON_CONFIRM_TEXTURE, _confirm_restart)
	_button(row, "CancelRestart", WorldConfig.BUTTON_CLOSE_TEXTURE, _close_restart_popup)


func open(upgrades: RunUpgrades) -> void:
	_tree.show_upgrades(upgrades)
	_show_tree(false)
	show()


func sync_settings(settings: Settings) -> void:
	if settings == null:
		return
	_sound_on = settings.sound_on
	_vibration_on = settings.vibration_on
	_shake_on = settings.shake_on
	_refresh_toggle_icons()


func _toggle_setting(key: StringName) -> void:
	var enabled := true
	match key:
		&"sound_on":
			_sound_on = not _sound_on
			enabled = _sound_on
		&"vibration_on":
			_vibration_on = not _vibration_on
			enabled = _vibration_on
		&"shake_on":
			_shake_on = not _shake_on
			enabled = _shake_on
		_:
			return
	_refresh_toggle_icons()
	setting_toggled.emit(key, enabled)


func _refresh_toggle_icons() -> void:
	if _sound_button != null:
		_sound_button.texture_normal = load(
			WorldConfig.BUTTON_SOUND_ON_TEXTURE if _sound_on else WorldConfig.BUTTON_SOUND_OFF_TEXTURE
		)
	if _vibration_button != null:
		_vibration_button.texture_normal = load(
			WorldConfig.BUTTON_VIBRATION_ON_TEXTURE
			if _vibration_on
			else WorldConfig.BUTTON_VIBRATION_OFF_TEXTURE
		)
	if _shake_button != null:
		_shake_button.texture_normal = load(
			WorldConfig.BUTTON_SHAKE_ON_TEXTURE if _shake_on else WorldConfig.BUTTON_SHAKE_OFF_TEXTURE
		)


func _show_tree(enabled: bool) -> void:
	_close_restart_popup()
	_buttons.visible = not enabled
	_corner.visible = not enabled
	_details.visible = enabled


## The Restart button keeps its icon; the first tap only opens the popup.
func _request_restart() -> void:
	_restart_popup.show()


func _confirm_restart() -> void:
	_close_restart_popup()
	restart_requested.emit()


func _close_restart_popup() -> void:
	_restart_popup.hide()


func is_restart_popup_open() -> bool:
	return _restart_popup.visible


# PlayerInput is disabled while the overlay is open.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(GameActions.PAUSE):
		get_viewport().set_input_as_handled()
		_show_tree(false)
		resume_requested.emit()


func _button(parent: Control, id: String, icon: String, callback: Callable) -> TextureButton:
	var button := TextureButton.new()
	button.name = id
	button.texture_normal = load(icon)
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2.ONE * InputConfig.BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	button.button_down.connect(button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	button.button_up.connect(button.set_modulate.bind(Color.WHITE))
	parent.add_child(button)
	return button
