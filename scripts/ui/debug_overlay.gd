class_name DebugOverlay
extends MarginContainer
## Developer readout of the seed, turn number and facing. Not part of the game UI.
##
## The toggle_debug action shows or hides it. Starts hidden in release builds.

## Keep the readout below the pause button.
const _TOP_MARGIN := 120 + InputConfig.BUTTON_SIZE + InputConfig.BUTTON_SPACING
const _SIDE_MARGIN := 40
const _FONT_SIZE := 40

var _label := Label.new()


func _ready() -> void:
	visible = OS.is_debug_build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"margin_top", _TOP_MARGIN)
	add_theme_constant_override(&"margin_left", _SIDE_MARGIN)

	_label.name = "Label"
	_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_label.add_theme_font_size_override(&"font_size", _FONT_SIZE)
	_label.add_theme_constant_override(&"outline_size", 12)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameActions.TOGGLE_DEBUG):
		get_viewport().set_input_as_handled()
		visible = not visible


func show_state(run_seed: int, turn: int, facing: Facing.Dir, hazards: int = 0) -> void:
	_label.text = "seed %d\nturn %d\nfacing %s\nhazards %d" % [
		run_seed, turn, Facing.Dir.find_key(facing), hazards
	]
