class_name TelegraphBoard
extends RefCounted
## Store cells by attack instance ID so the board doesn't retain the attacks.

signal changed
signal warning_added(id: int, cells: Array[Vector2i])

## Warning lane colors. Each shooter type marks its lane in its own color.
enum Style { DEFAULT, DIAGONAL }

var _zones: Dictionary[int, Array] = {}
var _styles: Dictionary[int, Style] = {}


func add(id: int, cells: Array[Vector2i], style: Style = Style.DEFAULT) -> void:
	var is_new := not _zones.has(id)
	_zones[id] = cells.duplicate()
	_styles[id] = style
	if is_new:
		warning_added.emit(id, cells.duplicate())
	changed.emit()


func remove(id: int) -> void:
	_styles.erase(id)
	if _zones.erase(id):
		changed.emit()


func has_warning(id: int) -> bool:
	return _zones.has(id)


func covers(id: int, cell: Vector2i) -> bool:
	return _zones.has(id) and _zones[id].has(cell)


## Draw overlapping warnings only once so their opacity stays consistent.
func active_cells() -> Array[Vector2i]:
	var unique: Dictionary[Vector2i, bool] = {}
	for cells: Array in _zones.values():
		for cell: Vector2i in cells:
			unique[cell] = true
	return unique.keys()


## Cells marked only by warnings of this style, drawn once each.
func cells_with_style(style: Style) -> Array[Vector2i]:
	var unique: Dictionary[Vector2i, bool] = {}
	for id: int in _zones:
		if _styles[id] == style:
			for cell: Vector2i in _zones[id]:
				unique[cell] = true
	return unique.keys()


func clear() -> void:
	_styles.clear()
	if not _zones.is_empty():
		_zones.clear()
		changed.emit()


func warning_cells(id: int) -> Array[Vector2i]:
	return _zones[id].duplicate()
