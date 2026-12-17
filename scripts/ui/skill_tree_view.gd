class_name SkillTreeView
extends MarginContainer
## Reusable portrait skill-tree view drawing all implemented picks across the three branches.
##
## Works in two modes:
## - Interactive table mode (`show_table`): tapping a reachable pick adds it to the table's
##   basket, and tapping a pending pick removes it.
## - Read-only mode (`show_owned`, `show_upgrades`, or `read_only = true`): shows owned,
##   reachable and locked states with no purchases allowed.

signal pick_tapped(id: StringName)
signal basket_changed

enum NodeState {
	LOCKED,
	REACHABLE,
	OWNED,
}

const _BRANCH_BG := {
	UpgradeDef.Branch.BLADE: Color(0.13, 0.10, 0.12, 0.85),
	UpgradeDef.Branch.GUN: Color(0.10, 0.12, 0.15, 0.85),
	UpgradeDef.Branch.SPIRIT: Color(0.12, 0.11, 0.15, 0.85),
}
const _BRANCH_BORDER := {
	UpgradeDef.Branch.BLADE: Color(0.36, 0.24, 0.27, 0.9),
	UpgradeDef.Branch.GUN: Color(0.24, 0.32, 0.42, 0.9),
	UpgradeDef.Branch.SPIRIT: Color(0.38, 0.33, 0.25, 0.9),
}

const _NODE_BG_LOCKED := Color(0.08, 0.085, 0.11, 1.0)
const _NODE_BG_REACHABLE := Color(0.15, 0.18, 0.25, 1.0)
const _NODE_BG_PENDING := Color(0.12, 0.20, 0.16, 1.0)
const _NODE_BG_OWNED := Color(0.17, 0.15, 0.11, 1.0)
const _NODE_BG_OWNED_REACHABLE := Color(0.16, 0.18, 0.22, 1.0)

const _BORDER_LOCKED := Color(0.22, 0.23, 0.29, 1.0)
const _BORDER_REACHABLE := Color(0.56, 0.85, 1.0, 1.0)
const _BORDER_PENDING := Color(0.373, 0.878, 0.541, 1.0)
const _BORDER_OWNED := Color(0.85, 0.74, 0.48, 1.0)

const _LINE_LOCKED := Color(0.28, 0.30, 0.38, 0.45)
const _LINE_REACHABLE := Color(0.56, 0.85, 1.0, 0.95)
const _LINE_PENDING := Color(0.373, 0.878, 0.541, 0.95)
const _LINE_OWNED := Color(0.85, 0.74, 0.48, 0.95)

const _PIP_OWNED := Color(0.725, 0.627, 0.416, 1.0)
const _PIP_PENDING := Color(0.373, 0.878, 0.541, 1.0)
const _PIP_EMPTY := Color(0.227, 0.239, 0.294, 1.0)
const _NUMBER_COLOR := Color(0.85, 0.81, 0.76, 1.0)

const _LOCKED_ALPHA := 0.35
const _NODE_WIDTH := InputConfig.BUTTON_SIZE
const _NODE_HEIGHT := 236
const _ICON_SIZE := 96
const _PIP_SIZE := 28
const _PIP_SPACING := 10
const _PRICE_ICON_SIZE := 32
const _PRICE_FONT_SIZE := 36
const _PRICE_OUTLINE_SIZE := 6
const _BRANCH_SEPARATION := 20
const _BRANCH_PAD_X := 8
const _BRANCH_PAD_Y := 12
const _COL_SEPARATION := 16
const _ROW_SEPARATION := 96
const _LINE_WIDTH_LOCKED := 4.0
const _LINE_WIDTH_ACTIVE := 6.0

@export var read_only: bool = false:
	set(value):
		read_only = value
		if is_node_ready():
			refresh()

var discovered: Array = []
var _table: UpgradeTable
var _owned_override: Dictionary[StringName, int] = {}
var _branches_box: HBoxContainer
var _lines_layer: _EdgesOverlay
var _currency_texture: Texture2D
var _built_ids: Array[StringName] = []
var _branch_panels: Dictionary[UpgradeDef.Branch, PanelContainer] = {}
var _nodes: Dictionary[StringName, Dictionary] = {}
var _node_states: Dictionary[StringName, NodeState] = {}
var _node_reachable: Dictionary[StringName, bool] = {}
var _node_maxed: Dictionary[StringName, bool] = {}
var _edges: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_currency_texture = load(WorldConfig.CURRENCY_ICON_TEXTURE)

	_branches_box = HBoxContainer.new()
	_branches_box.name = "Branches"
	_branches_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_branches_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_branches_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_branches_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_branches_box.add_theme_constant_override(&"separation", _BRANCH_SEPARATION)
	add_child(_branches_box)

	_lines_layer = _EdgesOverlay.new()
	_lines_layer.name = "Edges"
	_lines_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lines_layer)

	sort_children.connect(_redraw_lines)
	resized.connect(_redraw_lines)
	visibility_changed.connect(_redraw_lines)
	refresh()


## Displays the tree bound to an UpgradeTable. Pass is_read_only = true to disable buying.
func show_table(table: UpgradeTable, is_read_only: bool = false) -> void:
	_table = table
	_owned_override = {}
	read_only = is_read_only
	if is_node_ready():
		refresh()


## Displays a read-only snapshot from an owned-levels dictionary, with no UpgradeTable.
func show_owned(owned: Dictionary[StringName, int]) -> void:
	_table = null
	_owned_override = owned.duplicate()
	read_only = true
	if is_node_ready():
		refresh()


## Displays a read-only snapshot directly from RunUpgrades (for pause menus, etc.).
func show_upgrades(upgrades: RunUpgrades) -> void:
	show_owned(upgrades.owned_levels() if upgrades != null else {})


func get_node_control(id: StringName) -> Button:
	var entry: Dictionary = _nodes.get(id, {})
	return entry.get("button") as Button


func get_node_state(id: StringName) -> NodeState:
	return _node_states.get(id, NodeState.LOCKED)


func is_node_reachable(id: StringName) -> bool:
	return _node_reachable.get(id, false)


func is_node_maxed(id: StringName) -> bool:
	return _node_maxed.get(id, false)


func get_branch_control(branch: UpgradeDef.Branch) -> PanelContainer:
	return _branch_panels.get(branch)


func get_edges() -> Array[Dictionary]:
	return _edges.duplicate(true)


func refresh() -> void:
	if not is_node_ready():
		return
	var visible_defs := _implemented_defs()
	var ids: Array[StringName] = []
	for def in visible_defs:
		ids.append(def.id)
	if ids != _built_ids:
		_rebuild_tree(visible_defs)
		_built_ids = ids

	var owned_map := _current_owned()
	var basket := _current_basket()
	var table_open := _table != null and _table.state == UpgradeTable.State.OPEN
	var show_prices := _table != null and not read_only

	_node_states.clear()
	_node_reachable.clear()
	_node_maxed.clear()

	for def in visible_defs:
		var id := def.id
		var owned: int = owned_map.get(id, 0)
		var pending: int = basket.count(id)
		var buyable := SkillTree.is_buyable(id, owned_map, basket)
		var maxed := owned >= def.max_level
		var state := NodeState.LOCKED
		if owned >= 1:
			state = NodeState.OWNED
		elif buyable or pending > 0:
			state = NodeState.REACHABLE

		_node_states[id] = state
		_node_reachable[id] = buyable
		_node_maxed[id] = maxed

		var entry: Dictionary = _nodes[id]
		var button: Button = entry["button"]
		var content: VBoxContainer = entry["content"]
		var pips: Array[ColorRect] = entry["pips"]
		var price_row: HBoxContainer = entry["price_row"]
		var price_label: Label = entry["price_label"]

		for i in pips.size():
			if i < owned:
				pips[i].color = _PIP_OWNED
			elif i < owned + pending:
				pips[i].color = _PIP_PENDING
			else:
				pips[i].color = _PIP_EMPTY

		price_row.visible = show_prices
		if show_prices:
			var next_cost := _table.cost_of_next(id)
			price_label.text = str(next_cost) if next_cost >= 0 else "-"

		var can_interact := not read_only and table_open and (buyable or pending > 0)
		button.disabled = not can_interact
		content.modulate.a = _LOCKED_ALPHA if state == NodeState.LOCKED else 1.0
		var unknown := owned == 0 and not discovered.has(String(id))
		_apply_node_style(button, state, buyable, pending > 0, unknown)

	_edges = _compute_edges(visible_defs, basket)
	_lines_layer.set_data(_nodes, _edges)
	_redraw_lines()
	call_deferred(&"_redraw_lines")


func _implemented_defs() -> Array[UpgradeDef]:
	var result: Array[UpgradeDef] = []
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		if def.implemented:
			result.append(def)
	return result


func _current_owned() -> Dictionary[StringName, int]:
	if _table != null:
		return _table.owned_levels()
	return _owned_override


func _current_basket() -> Array[StringName]:
	if _table != null:
		return _table.basket()
	return []


func _rebuild_tree(defs: Array[UpgradeDef]) -> void:
	for child in _branches_box.get_children():
		_branches_box.remove_child(child)
		child.queue_free()
	_branch_panels.clear()
	_nodes.clear()

	var rows := _sorted_unique_rows(defs)
	for branch: UpgradeDef.Branch in UpgradeDef.Branch.values():
		var branch_defs: Array[UpgradeDef] = []
		for def in defs:
			if def.branch == branch:
				branch_defs.append(def)
		if branch_defs.is_empty():
			continue
		var cols := _sorted_unique_cols(branch_defs)
		var by_pos: Dictionary[Vector2i, UpgradeDef] = {}
		for def in branch_defs:
			by_pos[SkillLayout.position_of(def.id)] = def

		var panel := PanelContainer.new()
		panel.name = "Branch_%s" % _branch_name(branch)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var panel_style := StyleBoxFlat.new()
		panel_style.bg_color = _BRANCH_BG[branch]
		panel_style.border_color = _BRANCH_BORDER[branch]
		panel_style.set_border_width_all(2)
		panel_style.set_corner_radius_all(8)
		panel_style.content_margin_left = _BRANCH_PAD_X
		panel_style.content_margin_right = _BRANCH_PAD_X
		panel_style.content_margin_top = _BRANCH_PAD_Y
		panel_style.content_margin_bottom = _BRANCH_PAD_Y
		panel.add_theme_stylebox_override(&"panel", panel_style)
		_branches_box.add_child(panel)
		_branch_panels[branch] = panel

		var grid := GridContainer.new()
		grid.name = "Grid"
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.columns = mini(2, cols.size())
		grid.add_theme_constant_override(&"h_separation", _COL_SEPARATION)
		grid.add_theme_constant_override(&"v_separation", _ROW_SEPARATION)
		panel.add_child(grid)

		# Wrap whole columns together so prerequisite pairs stay aligned in portrait.
		for start in range(0, cols.size(), grid.columns):
			for y in rows:
				if start > 0 and not by_pos.has(Vector2i(cols[start], y)):
					continue
				for offset in grid.columns:
					if start + offset >= cols.size():
						break
					var x: int = cols[start + offset]
					var pos := Vector2i(x, y)
					if by_pos.has(pos):
						grid.add_child(_build_node(by_pos[pos]))
					else:
						var spacer := Control.new()
						spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
						spacer.custom_minimum_size = Vector2(_NODE_WIDTH, _NODE_HEIGHT)
						grid.add_child(spacer)


func _build_node(def: UpgradeDef) -> Button:
	var id := def.id
	var button := Button.new()
	button.name = "TreeNode_%s" % String(id)
	button.custom_minimum_size = Vector2(_NODE_WIDTH, _NODE_HEIGHT)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_on_node_pressed.bind(id))
	button.button_down.connect(_on_button_down.bind(button))
	button.button_up.connect(_on_button_up.bind(button))

	var content := VBoxContainer.new()
	content.name = "Content"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 10
	content.offset_right = -10
	content.offset_top = 12
	content.offset_bottom = -12
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override(&"separation", 10)
	button.add_child(content)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = load(def.icon_path) if not def.icon_path.is_empty() else null
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * _ICON_SIZE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(icon)

	var pips_box := HBoxContainer.new()
	pips_box.name = "Pips"
	pips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	pips_box.add_theme_constant_override(&"separation", _PIP_SPACING)
	content.add_child(pips_box)
	var pips: Array[ColorRect] = []
	for _i in def.max_level:
		var pip := ColorRect.new()
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.custom_minimum_size = Vector2.ONE * _PIP_SIZE
		pips_box.add_child(pip)
		pips.append(pip)

	var price_row := HBoxContainer.new()
	price_row.name = "PriceRow"
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.alignment = BoxContainer.ALIGNMENT_CENTER
	price_row.add_theme_constant_override(&"separation", 6)
	content.add_child(price_row)

	var coin := TextureRect.new()
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.texture = _currency_texture
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.custom_minimum_size = Vector2.ONE * _PRICE_ICON_SIZE
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.add_child(coin)

	var price_label := Label.new()
	price_label.name = "PriceLabel"
	price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_label.add_theme_font_size_override(&"font_size", _PRICE_FONT_SIZE)
	price_label.add_theme_constant_override(&"outline_size", _PRICE_OUTLINE_SIZE)
	price_label.add_theme_color_override(&"font_color", _NUMBER_COLOR)
	price_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	price_row.add_child(price_label)

	_nodes[id] = {
		"button": button,
		"content": content,
		"pips": pips,
		"price_row": price_row,
		"price_label": price_label,
	}
	return button


static func apply_inset(box: StyleBoxFlat) -> void:
	box.bg_color = box.bg_color.darkened(0.18)
	box.border_width_top = box.border_width_left + 4
	if box.border_width_left == 0:
		box.border_color = box.bg_color.darkened(0.55)


func _apply_node_style(
	button: Button, state: NodeState, buyable: bool, has_pending: bool, unknown: bool
) -> void:
	var bg := _NODE_BG_LOCKED
	var border := _BORDER_LOCKED
	var border_width := 2
	if has_pending:
		bg = _NODE_BG_PENDING
		border = _BORDER_PENDING
		border_width = 4
	elif state == NodeState.OWNED:
		bg = _NODE_BG_OWNED_REACHABLE if buyable else _NODE_BG_OWNED
		border = _BORDER_REACHABLE if buyable else _BORDER_OWNED
		border_width = 4
	elif state == NodeState.REACHABLE:
		bg = _NODE_BG_REACHABLE
		border = _BORDER_REACHABLE
		border_width = 4

	var normal := _make_box(bg, border, border_width)
	var pressed := _make_box(bg.darkened(0.2), border, border_width)
	if unknown:
		apply_inset(normal)
		apply_inset(pressed)
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", normal)
	button.add_theme_stylebox_override(&"pressed", pressed)
	button.add_theme_stylebox_override(&"disabled", normal)
	button.modulate = Color.WHITE


func _compute_edges(defs: Array[UpgradeDef], basket: Array[StringName]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for def in defs:
		var dep_id := def.id
		var dep_state: NodeState = _node_states.get(dep_id, NodeState.LOCKED)
		var dep_pending := basket.count(dep_id) > 0
		var active := dep_state != NodeState.LOCKED
		var color := _LINE_LOCKED
		if dep_pending:
			color = _LINE_PENDING
		elif dep_state == NodeState.OWNED:
			color = _LINE_OWNED
		elif dep_state == NodeState.REACHABLE:
			color = _LINE_REACHABLE
		for req_id in SkillLayout.requires_of(def.id):
			if not _nodes.has(req_id):
				continue
			result.append({
				"from": req_id,
				"to": dep_id,
				"active": active,
				"dimmed": not active,
				"color": color,
				"width": _LINE_WIDTH_ACTIVE if active else _LINE_WIDTH_LOCKED,
			})
	return result


func _on_node_pressed(id: StringName) -> void:
	if read_only or _table == null or _table.state != UpgradeTable.State.OPEN:
		return
	var changed := false
	if _table.pending_count(id) > 0:
		changed = _table.remove(id)
	else:
		changed = _table.add(id)
	if changed:
		refresh()
		pick_tapped.emit(id)
		basket_changed.emit()


func _on_button_down(button: Button) -> void:
	if not button.disabled:
		button.modulate = InputConfig.BUTTON_PRESSED_TINT


func _on_button_up(button: Button) -> void:
	button.modulate = Color.WHITE


func _redraw_lines() -> void:
	if _lines_layer != null:
		_lines_layer.queue_redraw()


static func _make_box(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(6)
	return box


static func _sorted_unique_cols(defs: Array[UpgradeDef]) -> Array[int]:
	var seen: Dictionary[int, bool] = {}
	for def in defs:
		seen[SkillLayout.position_of(def.id).x] = true
	var cols: Array[int] = []
	for x in seen:
		cols.append(x)
	cols.sort()
	return cols


static func _sorted_unique_rows(defs: Array[UpgradeDef]) -> Array[int]:
	var seen: Dictionary[int, bool] = {}
	for def in defs:
		seen[SkillLayout.position_of(def.id).y] = true
	var rows: Array[int] = []
	for y in seen:
		rows.append(y)
	rows.sort()
	return rows


static func _branch_name(branch: UpgradeDef.Branch) -> String:
	match branch:
		UpgradeDef.Branch.BLADE:
			return "Blade"
		UpgradeDef.Branch.GUN:
			return "Gun"
		UpgradeDef.Branch.SPIRIT:
			return "Spirit"
	return "Branch"


class _EdgesOverlay extends Control:
	var _nodes: Dictionary[StringName, Dictionary] = {}
	var _edges: Array[Dictionary] = []


	func set_data(nodes: Dictionary[StringName, Dictionary], edges: Array[Dictionary]) -> void:
		_nodes = nodes
		_edges = edges


	func _draw() -> void:
		var inv := get_global_transform().affine_inverse()
		for edge in _edges:
			var from_entry: Dictionary = _nodes.get(edge["from"], {})
			var to_entry: Dictionary = _nodes.get(edge["to"], {})
			var from_btn: Control = from_entry.get("button")
			var to_btn: Control = to_entry.get("button")
			if from_btn == null or to_btn == null:
				continue
			if not from_btn.is_visible_in_tree() or not to_btn.is_visible_in_tree():
				continue
			var from_rect := from_btn.get_global_rect()
			var to_rect := to_btn.get_global_rect()
			var start := from_rect.get_center()
			var finish := to_rect.get_center()
			if to_rect.position.y >= from_rect.end.y:
				start = Vector2(from_rect.get_center().x, from_rect.end.y)
				finish = Vector2(to_rect.get_center().x, to_rect.position.y)
			draw_line(inv * start, inv * finish, edge["color"], edge["width"], true)
