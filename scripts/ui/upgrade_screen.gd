class_name UpgradeScreen
extends ColorRect
## Full-screen confirm UI for spending kill currency at an open upgrade table.
##
## While visible it catches every touch, so nothing behind it can be pressed.
## Reads buyable rows only from UpgradeTable, never from UpgradeConfig directly.

signal closed

const _BACKGROUND := Color(0.05, 0.02, 0.04, 0.90)
const _PANEL_COLOR := Color(0.114, 0.122, 0.161, 1.0)
const _PIP_OWNED := Color(0.725, 0.627, 0.416, 1.0)
const _PIP_PENDING := Color(0.373, 0.878, 0.541, 1.0)
const _PIP_EMPTY := Color(0.227, 0.239, 0.294, 1.0)
const _NUMBER_COLOR := Color(0.85, 0.81, 0.76, 1.0)
const _UNAFFORDABLE_COLOR := Color(1.0, 0.231, 0.306, 1.0)
const _DISABLED_ALPHA := 0.35

const _SIDE_MARGIN := 40
const _VERTICAL_MARGIN := 140
const _SECTION_SPACING := 48
const _ROW_SPACING := 28
const _ROW_ITEM_SPACING := 20
const _ICON_SIZE := WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE
const _PRICE_ICON_SIZE := 48
const _PIP_SIZE := 32
const _PIP_SPACING := 12
const _FONT_SIZE := 56
const _OUTLINE_SIZE := 10
const _FOOTER_BUTTON_SPACING := 120

var _table: UpgradeTable
var _currency: RunCurrency
var _scroll: ScrollContainer
var _rows_box: VBoxContainer
var _tree_scroll: ScrollContainer
var _tree_view: SkillTreeView
var _basket_total_label: Label
var _currency_total_label: Label
var _toggle_button: TextureButton
var _confirm_button: TextureButton
var _respec_button: TextureButton
var _close_button: TextureButton
var _row_widgets: Dictionary[StringName, Dictionary] = {}
var _showing_tree := false

var _plus_texture: Texture2D
var _minus_texture: Texture2D
var _confirm_texture: Texture2D
var _close_texture: Texture2D
var _tree_texture: Texture2D
var _list_texture: Texture2D
var _currency_texture: Texture2D


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	color = _BACKGROUND

	_plus_texture = load(WorldConfig.BUTTON_PLUS_TEXTURE)
	_minus_texture = load(WorldConfig.BUTTON_MINUS_TEXTURE)
	_confirm_texture = load(WorldConfig.BUTTON_CONFIRM_TEXTURE)
	_close_texture = load(WorldConfig.BUTTON_CLOSE_TEXTURE)
	_tree_texture = load(WorldConfig.BUTTON_TREE_TEXTURE)
	_list_texture = load(WorldConfig.BUTTON_LIST_TEXTURE)
	_currency_texture = load(WorldConfig.CURRENCY_ICON_TEXTURE)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", _SIDE_MARGIN)
	margin.add_theme_constant_override(&"margin_right", _SIDE_MARGIN)
	margin.add_theme_constant_override(&"margin_top", _VERTICAL_MARGIN)
	margin.add_theme_constant_override(&"margin_bottom", _VERTICAL_MARGIN)
	add_child(margin)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", _SECTION_SPACING)
	margin.add_child(column)

	# Rows scroll so any number fits above the footer. They start at the top, so a pick
	# appearing or disappearing never moves the button being tapped.
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_scroll.size_flags_vertical =Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)

	_rows_box = VBoxContainer.new()
	_rows_box.name = "Rows"
	_rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override(&"separation", _ROW_SPACING)
	_scroll.add_child(_rows_box)

	_tree_scroll = ScrollContainer.new()
	_tree_scroll.name = "TreeScroll"
	_tree_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tree_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_tree_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree_scroll.hide()
	column.add_child(_tree_scroll)

	_tree_view = SkillTreeView.new()
	_tree_view.name = "SkillTreeView"
	_tree_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree_view.basket_changed.connect(_refresh)
	_tree_scroll.add_child(_tree_view)

	var footer := VBoxContainer.new()
	footer.name = "Footer"
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_theme_constant_override(&"separation", _SECTION_SPACING)
	column.add_child(footer)

	var totals_bar := HBoxContainer.new()
	totals_bar.name = "TotalsBar"
	totals_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	totals_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	totals_bar.add_theme_constant_override(&"separation", _ROW_ITEM_SPACING)
	footer.add_child(totals_bar)

	var left_spacer := Control.new()
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	totals_bar.add_child(left_spacer)

	var totals := HBoxContainer.new()
	totals.name = "Totals"
	totals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	totals.alignment = BoxContainer.ALIGNMENT_CENTER
	totals.add_theme_constant_override(&"separation", _ROW_ITEM_SPACING)
	totals_bar.add_child(totals)

	var currency_icon := _make_icon(_currency_texture, _ICON_SIZE)
	currency_icon.name = "CurrencyIcon"
	totals.add_child(currency_icon)

	_basket_total_label = _make_number_label("0")
	_basket_total_label.name = "BasketTotal"
	totals.add_child(_basket_total_label)

	var slash := _make_number_label("/")
	slash.name = "Separator"
	totals.add_child(slash)

	_currency_total_label = _make_number_label("0")
	_currency_total_label.name = "CurrencyTotal"
	totals.add_child(_currency_total_label)

	var right_spacer := Control.new()
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	totals_bar.add_child(right_spacer)

	_toggle_button = _make_touch_button("TreeToggleButton", _tree_texture)
	_toggle_button.pressed.connect(_on_toggle_view_pressed)
	totals_bar.add_child(_toggle_button)

	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override(&"separation", _FOOTER_BUTTON_SPACING)
	footer.add_child(buttons)

	_close_button = _make_touch_button("CloseButton", _close_texture)
	_close_button.pressed.connect(_on_close_pressed)
	buttons.add_child(_close_button)

	_confirm_button = _make_touch_button("ConfirmButton", _confirm_texture)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	buttons.add_child(_confirm_button)

	_respec_button = _make_touch_button("RespecButton", load(WorldConfig.RESTART_TEXTURE))
	_respec_button.pressed.connect(_on_respec_pressed)
	buttons.add_child(_respec_button)


func is_showing_tree() -> bool:
	return _showing_tree


func get_tree_view() -> SkillTreeView:
	return _tree_view


func open(table: UpgradeTable, currency: RunCurrency, discovered: Array = []) -> void:
	_tree_view.discovered = discovered
	_table = table
	_currency = currency
	_showing_tree = false
	_scroll.scroll_vertical = 0
	_tree_scroll.scroll_vertical = 0
	_tree_view.show_table(_table, false)
	_apply_view_mode()
	_refresh()
	show()


## Adds and removes rows to match the table. Rows that stay keep their nodes, because this
## runs while one of their buttons is still being pressed.
func _sync_rows(rows: Array[Dictionary]) -> void:
	var ids := rows.map(func(row: Dictionary) -> StringName: return row["id"])
	for id: StringName in _row_widgets.keys():
		if not ids.has(id):
			var panel: Control = _row_widgets[id]["panel"]
			_rows_box.remove_child(panel)
			panel.queue_free()
			_row_widgets.erase(id)
	for i in rows.size():
		if not _row_widgets.has(ids[i]):
			_add_row(rows[i])
		_rows_box.move_child(_row_widgets[ids[i]]["panel"], i)


func _add_row(row: Dictionary) -> void:
	var id: StringName = row["id"]
	var panel := PanelContainer.new()
	panel.name = String(id)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = _PANEL_COLOR
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override(&"panel", style)
	_rows_box.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override(&"separation", _ROW_ITEM_SPACING)
	panel.add_child(hbox)

	var icon_path: String = row["icon_path"]
	var icon_tex: Texture2D = load(icon_path) if not icon_path.is_empty() else null
	var icon := _make_icon(icon_tex, _ICON_SIZE)
	icon.name = "Icon"
	hbox.add_child(icon)

	var info := VBoxContainer.new()
	info.name = "Info"
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override(&"separation", 16)
	hbox.add_child(info)

	var pips_box := HBoxContainer.new()
	pips_box.name = "Pips"
	pips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips_box.add_theme_constant_override(&"separation", _PIP_SPACING)
	info.add_child(pips_box)
	var pips: Array[ColorRect] = []
	for _i in int(row["max_level"]):
		var pip := ColorRect.new()
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.custom_minimum_size = Vector2.ONE * _PIP_SIZE
		pips_box.add_child(pip)
		pips.append(pip)

	var price_row := HBoxContainer.new()
	price_row.name = "PriceRow"
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_theme_constant_override(&"separation", 8)
	info.add_child(price_row)
	price_row.add_child(_make_icon(_currency_texture, _PRICE_ICON_SIZE))
	var price_label := _make_number_label("")
	price_label.name = "PriceLabel"
	price_row.add_child(price_label)

	var minus_btn := _make_touch_button("MinusButton", _minus_texture)
	minus_btn.pressed.connect(_on_minus_pressed.bind(id))
	hbox.add_child(minus_btn)

	var plus_btn := _make_touch_button("PlusButton", _plus_texture)
	plus_btn.pressed.connect(_on_plus_pressed.bind(id))
	hbox.add_child(plus_btn)

	_row_widgets[id] = {
		"panel": panel,
		"pips": pips,
		"price_label": price_label,
		"minus_button": minus_btn,
		"plus_button": plus_btn,
	}


func _refresh() -> void:
	if _table == null or _currency == null:
		return
	var rows := _table.rows()
	_sync_rows(rows)
	for row in rows:
		var widgets: Dictionary = _row_widgets[row["id"]]
		var pips: Array[ColorRect] = widgets["pips"]
		var owned: int = row["owned"]
		var panel: PanelContainer = widgets["panel"]
		var style := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
		var unknown := owned == 0 and not _tree_view.discovered.has(String(row["id"]))
		style.bg_color = _PANEL_COLOR
		if unknown:
			SkillTreeView.apply_inset(style)
		else:
			style.border_width_top = 0
		var pending: int = row["pending"]
		for i in pips.size():
			if i < owned:
				pips[i].color = _PIP_OWNED
			elif i < owned + pending:
				pips[i].color = _PIP_PENDING
			else:
				pips[i].color = _PIP_EMPTY
		var next_cost: int = row["next_cost"]
		var price_label: Label = widgets["price_label"]
		price_label.text = str(next_cost) if next_cost >= 0 else "-"
		_set_button_enabled(widgets["minus_button"], row["can_remove"])
		_set_button_enabled(widgets["plus_button"], row["can_add"])

	var respec := _table.offers_respec()
	_respec_button.visible = respec
	_confirm_button.visible = not respec
	var basket_total := _table.respec_cost() if respec else _table.total_cost()
	var available := _currency.total
	_basket_total_label.text = str(maxi(basket_total, 0))
	_currency_total_label.text = str(available)
	var affordable := basket_total <= available
	_basket_total_label.add_theme_color_override(
		&"font_color", _NUMBER_COLOR if affordable else _UNAFFORDABLE_COLOR
	)
	_set_button_enabled(_confirm_button, _table.can_confirm(available))
	_set_button_enabled(_respec_button, respec and affordable)
	_tree_view.refresh()


func _apply_view_mode() -> void:
	_scroll.visible = not _showing_tree
	_tree_scroll.visible = _showing_tree
	_toggle_button.texture_normal = _list_texture if _showing_tree else _tree_texture


func _on_toggle_view_pressed() -> void:
	_showing_tree = not _showing_tree
	_apply_view_mode()
	_refresh()


func _on_plus_pressed(id: StringName) -> void:
	if _table != null and _table.add(id):
		_refresh()


func _on_minus_pressed(id: StringName) -> void:
	if _table != null and _table.remove(id):
		_refresh()


func _on_close_pressed() -> void:
	if _table != null:
		_table.cancel()
		_tree_view.refresh()
	hide()
	closed.emit()


func _on_respec_pressed() -> void:
	if _table.respec(_currency):
		_refresh()


func _on_confirm_pressed() -> void:
	if _table == null or _currency == null:
		return
	if _table.confirm(_currency):
		_tree_view.refresh()
		hide()
		closed.emit()
	else:
		_refresh()


func _make_icon(tex: Texture2D, size: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2.ONE * size
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect


func _make_number_label(initial_text: String) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override(&"font_size", _FONT_SIZE)
	label.add_theme_constant_override(&"outline_size", _OUTLINE_SIZE)
	label.add_theme_color_override(&"font_color", _NUMBER_COLOR)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.text = initial_text
	return label


func _make_touch_button(button_name: String, tex: Texture2D) -> TextureButton:
	var button := TextureButton.new()
	button.name = button_name
	button.texture_normal = tex
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size = Vector2.ONE * InputConfig.BUTTON_SIZE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.button_down.connect(_on_button_down.bind(button))
	button.button_up.connect(_on_button_up.bind(button))
	return button


func _on_button_down(button: TextureButton) -> void:
	if not button.disabled:
		button.modulate = InputConfig.BUTTON_PRESSED_TINT


func _on_button_up(button: TextureButton) -> void:
	button.modulate = Color.WHITE


func _set_button_enabled(button: TextureButton, enabled: bool) -> void:
	button.disabled = not enabled
	button.self_modulate.a = 1.0 if enabled else _DISABLED_ALPHA
	if not enabled:
		button.modulate = Color.WHITE
