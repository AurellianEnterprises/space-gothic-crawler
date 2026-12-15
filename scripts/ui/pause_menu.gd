class_name PauseMenu
extends ColorRect

signal resume_requested
signal restart_requested

const PAUSE_ICON := "res://assets/placeholder/button_pause_placeholder.svg"
const RESUME_ICON := "res://assets/placeholder/button_wait_interact_placeholder.svg"

var _buttons := VBoxContainer.new()
var _details := VBoxContainer.new()
var _tree := SkillTreeView.new()
var _restart: TextureButton
var _confirming := false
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


func open(upgrades: RunUpgrades) -> void:
	_tree.show_upgrades(upgrades)
	_show_tree(false)
	show()


func _show_tree(enabled: bool) -> void:
	_confirming = false
	_restart.texture_normal = load(WorldConfig.RESTART_TEXTURE)
	_buttons.visible = not enabled
	_corner.visible = not enabled
	_details.visible = enabled


func _request_restart() -> void:
	if _confirming:
		restart_requested.emit()
	else:
		_confirming = true
		_restart.texture_normal = load(WorldConfig.BUTTON_CONFIRM_TEXTURE)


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
