class_name NoiseBus
extends RefCounted
## Event bus that routes noise events to registered listeners within Manhattan range.
##
## Plain RefCounted class (no _process). Listeners implement `on_noise(cell, loudness)`
## and expose a `cell: Vector2i` property. Dead or freed listeners are skipped.

## Emitted whenever a positive-loudness noise occurs, for visuals and future audio.
signal noise(cell: Vector2i, loudness: int)

var _listeners: Array[Object] = []


## Manhattan distance between two grid cells.
static func manhattan_distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


## Registers a listener implementing on_noise(cell, loudness) with a cell property.
## Returns false if invalid, missing on_noise/cell, or already registered.
func register_listener(listener: Object) -> bool:
	if listener == null or not is_instance_valid(listener):
		return false
	if not listener.has_method(&"on_noise") or not ("cell" in listener):
		return false
	if _listeners.has(listener):
		return false
	_listeners.append(listener)
	return true


## Unregisters a previously registered listener.
func unregister_listener(listener: Object) -> bool:
	var idx := _listeners.find(listener)
	if idx == -1:
		return false
	_listeners.remove_at(idx)
	return true


## Returns a shallow copy of valid registered listeners in registration order.
func get_listeners() -> Array[Object]:
	_prune_invalid()
	return _listeners.duplicate()


## Removes all registered listeners (called on floor change or restart).
func clear() -> void:
	_listeners.clear()


## Broadcasts a noise event at `cell` with `loudness` (Manhattan cell radius).
## Emits `noise(cell, loudness)`, notifies every living listener within range in
## registration order, and returns the listeners reached.
func emit_noise(cell: Vector2i, loudness: int) -> Array[Object]:
	if loudness <= 0:
		return []
	_prune_invalid()
	var reached: Array[Object] = []
	for listener in _listeners.duplicate():
		if not is_instance_valid(listener):
			continue
		if listener.has_method(&"is_alive") and not listener.call(&"is_alive"):
			continue
		var listener_cell: Vector2i = listener.get(&"cell")
		if manhattan_distance(cell, listener_cell) <= loudness:
			reached.append(listener)
	noise.emit(cell, loudness)
	for listener in reached:
		if is_instance_valid(listener):
			listener.call(&"on_noise", cell, loudness)
	return reached


func _prune_invalid() -> void:
	for i in range(_listeners.size() - 1, -1, -1):
		if not is_instance_valid(_listeners[i]):
			_listeners.remove_at(i)
