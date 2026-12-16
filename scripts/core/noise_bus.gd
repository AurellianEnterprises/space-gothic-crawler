class_name NoiseBus
extends RefCounted
## Event bus that routes noise events to registered listeners within Manhattan range.
##
## Plain RefCounted class (no _process). Listeners implement `on_noise(cell, loudness)`
## and expose a `cell: Vector2i` property. Dead or freed listeners are skipped.
## A listener may also implement `noise_hearing_bonus() -> int` to hear that many
## cells farther; closed doors still reduce the boosted loudness.

## Emitted whenever a positive-loudness noise occurs, for visuals and future audio.
signal noise(cell: Vector2i, loudness: int)

var grid: GridMapData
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
	var volumes: Array[int] = []
	for listener in _listeners.duplicate():
		if not is_instance_valid(listener):
			continue
		if listener.has_method(&"is_alive") and not listener.call(&"is_alive"):
			continue
		var listener_cell: Vector2i = listener.get(&"cell")
		var distance := manhattan_distance(cell, listener_cell)
		var heard := loudness
		if listener.has_method(&"noise_hearing_bonus"):
			heard += int(listener.call(&"noise_hearing_bonus"))
		if distance > heard:
			continue
		var received := heard - _closed_doors(cell, listener_cell) * CombatConfig.CLOSED_DOOR_NOISE_REDUCTION
		if received > 0 and distance <= received:
			reached.append(listener)
			volumes.append(received)
	noise.emit(cell, loudness)
	for i in reached.size():
		if is_instance_valid(reached[i]):
			reached[i].call(&"on_noise", cell, volumes[i])
	return reached


## Every shortest path steps toward the listener on one axis at a time.
## Keep the minimum door count from the previous row or the previous column.
## Walls transmit sound, and a closing door doesn't damp its own source cell.
func _closed_doors(source: Vector2i, target: Vector2i) -> int:
	if grid == null:
		return 0
	var delta := target - source
	var counts := PackedInt32Array()
	counts.resize(absi(delta.x) + 1)
	for y in range(absi(delta.y) + 1):
		for x in counts.size():
			if x == 0 and y == 0:
				continue
			if x > 0:
				counts[x] = counts[x - 1] if y == 0 else mini(counts[x - 1], counts[x])
			var cell := source + Vector2i(x * signi(delta.x), y * signi(delta.y))
			if grid.get_cell(cell) == GridMapData.Cell.DOOR_CLOSED:
				counts[x] += 1
	return counts[-1]


func _prune_invalid() -> void:
	for i in range(_listeners.size() - 1, -1, -1):
		if not is_instance_valid(_listeners[i]):
			_listeners.remove_at(i)
