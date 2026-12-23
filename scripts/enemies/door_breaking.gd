class_name DoorBreaking
extends RefCounted
## Chase only. Callers check wake state and attack priority before choosing a step.

static func can_enter(grid: GridMapData, cell: Vector2i) -> bool:
	return grid.is_walkable(cell) or (
		grid.get_cell(cell) == GridMapData.Cell.DOOR_CLOSED
		and not grid.is_door_sealed(cell)
		and cell != grid.movement_blocker
	)


static func try_break(grid: GridMapData, target: Vector2i) -> bool:
	if grid.get_cell(target) != GridMapData.Cell.DOOR_CLOSED or grid.is_door_sealed(target):
		return false
	grid.set_cell(target, GridMapData.Cell.DOOR_BROKEN)
	grid.door_broken.emit(target)
	return true


## BFS in turns. A closed door spends one extra queue round waiting to break.
## Entry cost depends only on the destination, so first discovery is cheapest.
## For a single noise goal, fall back to the closest reachable cell. Equal
## distances keep the first cell reached in turn order.
static func path(
	grid: GridMapData, start: Vector2i, goals: Dictionary, blocked: Callable,
	nearest_if_blocked := false
) -> Array[Vector2i]:
	nearest_if_blocked = nearest_if_blocked and goals.size() == 1
	var destination := start
	var source: Vector2i = goals.keys()[0] if nearest_if_blocked else start
	var best_distance := NoiseBus.manhattan_distance(start, source)
	var queue: Array[Vector2i] = [start]
	var parent: Dictionary[Vector2i, Vector2i] = {start: start}
	var pending: Dictionary[Vector2i, bool] = {}
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		if pending.erase(current):
			queue.append(current)
			continue
		if goals.has(current):
			destination = current
			break
		if nearest_if_blocked:
			var distance := NoiseBus.manhattan_distance(current, source)
			if distance < best_distance:
				best_distance = distance
				destination = current
		for neighbor in grid.get_neighbors(current):
			if parent.has(neighbor) or not can_enter(grid, neighbor) or blocked.call(neighbor):
				continue
			parent[neighbor] = current
			if grid.get_cell(neighbor) == GridMapData.Cell.DOOR_CLOSED:
				pending[neighbor] = true
			queue.append(neighbor)
	var route: Array[Vector2i] = []
	while destination != start:
		route.append(destination)
		destination = parent[destination]
	route.reverse()
	return route
