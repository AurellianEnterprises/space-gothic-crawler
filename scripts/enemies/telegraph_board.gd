class_name TelegraphBoard
extends RefCounted
## Store cells by attack instance ID so the board doesn't retain the attacks.

signal changed
signal warning_added(id: int, cells: Array[Vector2i])

var _zones: Dictionary[int, Array] = {}


func add(id: int, cells: Array[Vector2i]) -> void:
	var is_new := not _zones.has(id)
	_zones[id] = cells.duplicate()
	if is_new:
		warning_added.emit(id, cells.duplicate())
	changed.emit()


func remove(id: int) -> void:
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


func clear() -> void:
	if not _zones.is_empty():
		_zones.clear()
		changed.emit()


func warning_cells(id: int) -> Array[Vector2i]:
	return _zones[id].duplicate()
