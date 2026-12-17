class_name TunablesPanel
extends ColorRect
## Developer and playtest balance table. Not part of the normal game UI.
##
## In debug builds, toggle_tunables (F4) opens or hides it. With `?tune=1` on the web
## build, the pause menu opens it via open() with touch-sized controls. All edits stay
## in memory for the current session only.

signal tuned_changed(is_tuned: bool)
signal closed

const _BACKGROUND := Color(0.05, 0.05, 0.08, 0.96)
const _GROUP_COLOR := Color(1.0, 0.84, 0.54)
const _TUNED_COLOR := Color(1.0, 0.88, 0.45)
const _SOURCE_COLOR := Color(0.65, 0.68, 0.75)
const _VERTICAL_MARGIN := 120
const _SIDE_MARGIN := 40
const _FONT_SIZE := 28
const _SOURCE_FONT_SIZE := 22
const _GROUP_FONT_SIZE := 40
const _BUTTON_FONT_SIZE := 44
const _HEADER_BUTTON_FONT_SIZE := 34
const _ROW_SEPARATION := 18
const _COLUMN_SPACING := 16
const _CONTROL_SPACING := 12
const _TOUCH_BUTTON_SIDE := 120
const _HEADER_BUTTON_WIDTH := 200
const _TOGGLE_BUTTON_WIDTH := 160
const _VALUE_LABEL_WIDTH := 120
const _READONLY_VALUE_WIDTH := 360

## A variable so a test can act as a release build for the F4 shortcut.
var enabled := OS.is_debug_build()

var _rows := VBoxContainer.new()
var _tuned_tag: Label
var _reset_button: Button
var _close_button: Button
## source -> {value_label, name_label}
var _row_widgets: Dictionary[String, Dictionary] = {}
## source -> row Control
var _row_nodes: Dictionary[String, Control] = {}


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = _BACKGROUND
	mouse_filter = Control.MOUSE_FILTER_STOP

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, _SIDE_MARGIN)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, _VERTICAL_MARGIN)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override(&"separation", 20)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override(&"separation", _CONTROL_SPACING)
	layout.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title_box)

	var title := _make_label("Tunables", _GROUP_COLOR, _GROUP_FONT_SIZE)
	title.name = "Title"
	title_box.add_child(title)

	_tuned_tag = _make_label("TUNED", _TUNED_COLOR, _FONT_SIZE)
	_tuned_tag.name = "TunedTag"
	_tuned_tag.hide()
	title_box.add_child(_tuned_tag)

	_reset_button = _make_button("Reset", "Reset", Vector2(_HEADER_BUTTON_WIDTH, _TOUCH_BUTTON_SIDE), _HEADER_BUTTON_FONT_SIZE)
	_reset_button.pressed.connect(_on_reset_pressed)
	header.add_child(_reset_button)

	_close_button = _make_button("Close", "Close", Vector2(_HEADER_BUTTON_WIDTH, _TOUCH_BUTTON_SIDE), _HEADER_BUTTON_FONT_SIZE)
	_close_button.pressed.connect(close)
	header.add_child(_close_button)

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)

	_rows.name = "Rows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", _ROW_SEPARATION)
	scroll.add_child(_rows)


func open() -> void:
	if _rows.get_child_count() == 0:
		_build_rows()
	refresh()
	show()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func refresh() -> void:
	if _rows.get_child_count() == 0:
		_build_rows()
	for entry in Tunables.entries():
		var source: String = entry["source"]
		if not _row_widgets.has(source):
			continue
		var widgets: Dictionary = _row_widgets[source]
		var value_label: Label = widgets["value_label"]
		var name_label: Label = widgets["name_label"]
		value_label.text = _format_value(entry["value"])
		var entry_tuned := bool(entry["tuned"])
		var color_to_use := _TUNED_COLOR if entry_tuned else Color.WHITE
		value_label.add_theme_color_override(&"font_color", color_to_use)
		name_label.add_theme_color_override(&"font_color", color_to_use)
	var any_tuned := Tunables.is_tuned()
	_tuned_tag.visible = any_tuned
	_reset_button.disabled = not any_tuned


## Returns the row container for a given Tunables source string (for tests).
func find_row(source: String) -> Control:
	if _rows.get_child_count() == 0:
		_build_rows()
	return _row_nodes.get(source, null)


func _unhandled_input(event: InputEvent) -> void:
	if enabled and event.is_action_pressed(GameActions.TOGGLE_TUNABLES):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()
		return
	if visible and event.is_action_pressed(GameActions.PAUSE):
		get_viewport().set_input_as_handled()
		close()


func _build_rows() -> void:
	var group := ""
	for entry in Tunables.entries():
		if entry["group"] != group:
			group = entry["group"]
			var header := _make_label(group, _GROUP_COLOR, _GROUP_FONT_SIZE)
			_rows.add_child(header)

		var source: String = entry["source"]
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override(&"separation", _COLUMN_SPACING)
		row.set_meta(&"source", source)
		_rows.add_child(row)
		_row_nodes[source] = row

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(text_col)

		var name_label := _make_label(entry["name"], Color.WHITE, _FONT_SIZE)
		name_label.name = "Name"
		text_col.add_child(name_label)

		var source_label := _make_label(source, _SOURCE_COLOR, _SOURCE_FONT_SIZE)
		source_label.name = "Source"
		text_col.add_child(source_label)

		var value_label := _make_label(_format_value(entry["value"]), Color.WHITE, _FONT_SIZE)
		value_label.name = "Value"
		value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		var editable := bool(entry["editable"])
		var kind: String = entry["kind"]
		if editable and kind == "bool":
			var controls := HBoxContainer.new()
			controls.add_theme_constant_override(&"separation", _CONTROL_SPACING)
			controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(controls)
			value_label.custom_minimum_size.x = _VALUE_LABEL_WIDTH
			value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			controls.add_child(value_label)
			var toggle := _make_button("Toggle", "Flip", Vector2(_TOGGLE_BUTTON_WIDTH, _TOUCH_BUTTON_SIDE), _HEADER_BUTTON_FONT_SIZE)
			toggle.pressed.connect(_on_step_pressed.bind(source, 1))
			controls.add_child(toggle)
		elif editable:
			var controls := HBoxContainer.new()
			controls.add_theme_constant_override(&"separation", _CONTROL_SPACING)
			controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(controls)
			var minus := _make_button("Minus", "-", Vector2(_TOUCH_BUTTON_SIDE, _TOUCH_BUTTON_SIDE), _BUTTON_FONT_SIZE)
			minus.pressed.connect(_on_step_pressed.bind(source, -1))
			controls.add_child(minus)
			value_label.custom_minimum_size.x = _VALUE_LABEL_WIDTH
			value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			controls.add_child(value_label)
			var plus := _make_button("Plus", "+", Vector2(_TOUCH_BUTTON_SIDE, _TOUCH_BUTTON_SIDE), _BUTTON_FONT_SIZE)
			plus.pressed.connect(_on_step_pressed.bind(source, 1))
			controls.add_child(plus)
		else:
			value_label.custom_minimum_size.x = _READONLY_VALUE_WIDTH
			value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(value_label)

		_row_widgets[source] = {"value_label": value_label, "name_label": name_label}


func _on_step_pressed(source: String, direction: int) -> void:
	if Tunables.step_value(source, direction):
		refresh()
		tuned_changed.emit(Tunables.is_tuned())


func _on_reset_pressed() -> void:
	Tunables.reset_all()
	refresh()
	tuned_changed.emit(Tunables.is_tuned())


func _format_value(value: Variant) -> String:
	if value is Array:
		return ", ".join(value.map(str))
	return str(value)


func _make_label(text: String, font_color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", font_color)
	return label


func _make_button(button_name: String, text: String, min_size: Vector2, font_size: int) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", font_size)
	button.button_down.connect(button.set_modulate.bind(InputConfig.BUTTON_PRESSED_TINT))
	button.button_up.connect(button.set_modulate.bind(Color.WHITE))
	return button
