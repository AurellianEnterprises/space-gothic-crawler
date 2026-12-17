class_name PauseMenu
extends ColorRect

signal resume_requested
signal restart_requested
signal tune_requested
signal setting_toggled(setting: StringName, enabled: bool)

const PAUSE_ICON := "res://assets/placeholder/button_pause_placeholder.svg"
const RESUME_ICON := "res://assets/placeholder/button_wait_interact_placeholder.svg"
const _SEED_FONT_SIZE := 40
const _SEED_COLOR := Color(0.85, 0.78, 0.64, 0.9)
const _TUNE_BUTTON_SIZE := Vector2(360, 140)
const _TUNE_FONT_SIZE := 48

var tune_enabled := false:
	set(value):
		tune_enabled = value
		if _tune_button != null:
			_tune_button.visible = value

var _buttons := VBoxContainer.new()
var _details := VBoxContainer.new()
var _tree := SkillTreeView.new()
var _seed_label := Label.new()
var _tune_button: Button
var _sound_button: TextureButton
var _music_button: TextureButton
var _vibration_button: TextureButton
var _shake_button: TextureButton
var _sound_on := true
var _music_on := true
var _vibration_on := true
var _shake_on := true
var _restart: TextureButton
## Dimmed popup over the menu holding the confirm check and the close X side by side.
var _restart_popup := ConfirmPopup.new("Restart")
@onready var _corner: MarginContainer = $"../PauseCorner"


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.05, 0.02, 0.04, 0.88)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ConfirmPopup.add_icon(_corner, "Pause", PAUSE_ICON, GameActions.fire.bind(GameActions.PAUSE))
	hidden.connect(_corner.show)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_buttons.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	center.add_child(_buttons)
	ConfirmPopup.add_icon(_buttons, "Resume", RESUME_ICON, resume_requested.emit)
	ConfirmPopup.add_icon(_buttons, "Tree", WorldConfig.BUTTON_TREE_TEXTURE, _show_tree.bind(true))

	var settings_row := HBoxContainer.new()
	settings_row.name = "SettingsRow"
	settings_row.alignment = BoxContainer.ALIGNMENT_CENTER
	settings_row.add_theme_constant_override(&"separation", InputConfig.BUTTON_SPACING)
	_buttons.add_child(settings_row)
	_sound_button = ConfirmPopup.add_icon(
		settings_row, "SoundToggle", WorldConfig.BUTTON_SOUND_ON_TEXTURE,
		_toggle_setting.bind(&"sound_on")
	)
	_music_button = ConfirmPopup.add_icon(
		settings_row, "MusicToggle", WorldConfig.BUTTON_MUSIC_ON_TEXTURE,
		_toggle_setting.bind(&"music_on")
	)
	_vibration_button = ConfirmPopup.add_icon(
		settings_row, "VibrationToggle", WorldConfig.BUTTON_VIBRATION_ON_TEXTURE,
		_toggle_setting.bind(&"vibration_on")
	)
	_shake_button = ConfirmPopup.add_icon(
		settings_row, "ShakeToggle", WorldConfig.BUTTON_SHAKE_ON_TEXTURE,
		_toggle_setting.bind(&"shake_on")
	)

	_restart = ConfirmPopup.add_icon(_buttons, "Restart", WorldConfig.RESTART_TEXTURE, _request_restart)

	_tune_button = Button.new()
	_tune_button.name = "Tune"
	_tune_button.text = "Tune"
	_tune_button.custom_minimum_size = _TUNE_BUTTON_SIZE
	_tune_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tune_button.focus_mode = Control.FOCUS_NONE
	_tune_button.add_theme_font_size_override(&"font_size", _TUNE_FONT_SIZE)
	_tune_button.pressed.connect(_request_tune)
	_tune_button.button_down.connect(_tune_button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	_tune_button.button_up.connect(_tune_button.set_modulate.bind(Color.WHITE))
	_tune_button.visible = tune_enabled
	_buttons.add_child(_tune_button)

	_seed_label.name = "SeedLabel"
	_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed_label.add_theme_font_size_override(&"font_size", _SEED_FONT_SIZE)
	_seed_label.add_theme_color_override(&"font_color", _SEED_COLOR)
	_seed_label.add_theme_constant_override(&"outline_size", 8)
	_seed_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_buttons.add_child(_seed_label)

	_details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_details)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_child(scroll)
	_tree.name = "SkillTreeView"
	_tree.read_only = true
	scroll.add_child(_tree)
	ConfirmPopup.add_icon(_details, "Close", WorldConfig.BUTTON_CLOSE_TEXTURE, _show_tree.bind(false))
	add_child(_restart_popup)
	_restart_popup.confirmed.connect(restart_requested.emit)
	hidden.connect(_close_restart_popup)
	_refresh_toggle_icons()


func open(upgrades: RunUpgrades, discovered: Array = [], run_seed: int = 0) -> void:
	_seed_label.text = "Seed %d" % run_seed
	_tree.discovered = discovered
	_tree.show_upgrades(upgrades)
	_show_tree(false)
	show()


func sync_settings(settings: Settings) -> void:
	if settings == null:
		return
	_sound_on = settings.sound_on
	_music_on = settings.music_on
	_vibration_on = settings.vibration_on
	_shake_on = settings.shake_on
	_refresh_toggle_icons()


func _toggle_setting(key: StringName) -> void:
	var enabled := true
	match key:
		&"sound_on":
			_sound_on = not _sound_on
			enabled = _sound_on
		&"music_on":
			_music_on = not _music_on
			enabled = _music_on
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
	if _music_button != null:
		_music_button.texture_normal = load(
			WorldConfig.BUTTON_MUSIC_ON_TEXTURE if _music_on else WorldConfig.BUTTON_MUSIC_OFF_TEXTURE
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


func _request_tune() -> void:
	_close_restart_popup()
	tune_requested.emit()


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
