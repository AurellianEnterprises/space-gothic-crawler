class_name TunablesPanel
extends ColorRect
## Developer table of every balance number and where to edit it. Not part of the game UI.
##
## The toggle_tunables action shows or hides it in debug builds and does nothing in release.
## It catches touches while open, so dragging scrolls the table instead of moving the knight.

const _BACKGROUND := Color(0.05, 0.05, 0.08, 0.95)
const _GROUP_COLOR := Color(1.0, 0.84, 0.54)
const _SOURCE_COLOR := Color(0.65, 0.68, 0.75)
const _VERTICAL_MARGIN := 120
const _SIDE_MARGIN := 40
const _FONT_SIZE := 28
const _GROUP_FONT_SIZE := 40
const _COLUMN_SPACING := 20

## Share of the width for the name, value and source columns.
const _COLUMN_RATIOS: Array[float] = [3.0, 2.0, 4.0]

## A variable so a test can act as a release build.
var enabled := OS.is_debug_build()

var _rows := VBoxContainer.new()


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = _BACKGROUND

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, _SIDE_MARGIN)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, _VERTICAL_MARGIN)
	add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	_rows.name = "Rows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)


func _unhandled_input(event: InputEvent) -> void:
	if enabled and event.is_action_pressed(GameActions.TOGGLE_TUNABLES):
		get_viewport().set_input_as_handled()
		if _rows.get_child_count() == 0:
			_build_rows()
		visible = not visible


func _build_rows() -> void:
	var group := ""
	for entry in Tunables.entries():
		if entry["group"] != group:
			group = entry["group"]
			_rows.add_child(_make_label(group, _GROUP_COLOR, _GROUP_FONT_SIZE))
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", _COLUMN_SPACING)
		_rows.add_child(row)
		var value: Variant = entry["value"]
		var value_text := ", ".join(value.map(str)) if value is Array else str(value)
		var texts: Array[String] = [entry["name"], value_text, entry["source"]]
		for i in texts.size():
			var label := _make_label(texts[i], _SOURCE_COLOR if i == 2 else Color.WHITE, _FONT_SIZE)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.size_flags_stretch_ratio = _COLUMN_RATIOS[i]
			row.add_child(label)


func _make_label(text: String, font_color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", font_color)
	return label
