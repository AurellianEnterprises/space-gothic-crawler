class_name DoorBreaking
extends RefCounted
## Chase only. Callers check wake state and attack priority before choosing a step.

static func can_enter(grid: GridMapData, cell: Vector2i) -> bool:
	return grid.is_walkable(cell) or (
		grid.get_cell(cell) == GridMapData.Cell.DOOR_CLOSED and cell != grid.movement_blocker
	)


static func try_break(grid: GridMapData, target: Vector2i) -> bool:
	if grid.get_cell(target) != GridMapData.Cell.DOOR_CLOSED:
		return false
	grid.set_cell(target, GridMapData.Cell.DOOR_BROKEN)
	grid.door_broken.emit(target)
	return true


## BFS in turns. A closed door spends one extra queue round waiting to break.
## Entry cost depends only on the destination, so first discovery is cheapest.
static func path(
	grid: GridMapData, start: Vector2i, goals: Dictionary, blocked: Callable
) -> Array[Vector2i]:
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
			var route: Array[Vector2i] = []
			while current != start:
				route.append(current)
				current = parent[current]
			route.reverse()
			return route
		for neighbor in grid.get_neighbors(current):
			if parent.has(neighbor) or not can_enter(grid, neighbor) or blocked.call(neighbor):
				continue
			parent[neighbor] = current
			if grid.get_cell(neighbor) == GridMapData.Cell.DOOR_CLOSED:
				pending[neighbor] = true
			queue.append(neighbor)
	return []
