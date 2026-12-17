class_name TunedBadge
extends MarginContainer
## Small HUD badge shown only while session-only balance tuning is active.

const _TOP_MARGIN := 320
const _FONT_SIZE := 24
const _BG_COLOR := Color(0.14, 0.10, 0.04, 0.9)
const _BORDER_COLOR := Color(0.95, 0.78, 0.38, 0.95)
const _TEXT_COLOR := Color(1.0, 0.88, 0.56, 1.0)

var _label := Label.new()


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override(&"margin_top", _TOP_MARGIN)

	var panel := PanelContainer.new()
	panel.name = "Badge"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var style := StyleBoxFlat.new()
	style.bg_color = _BG_COLOR
	style.border_color = _BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override(&"panel", style)
	add_child(panel)

	_label.name = "Label"
	_label.text = "TUNED"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override(&"font_size", _FONT_SIZE)
	_label.add_theme_color_override(&"font_color", _TEXT_COLOR)
	panel.add_child(_label)


func set_tuned(active: bool) -> void:
	visible = active
