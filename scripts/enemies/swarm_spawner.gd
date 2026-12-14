class_name SwarmSpawner
extends RefCounted
## Deterministically chooses grouped spawn cells and constructs a floor's swarm units.
##
## Uses a private RngService instance seeded from (run_seed, floor_index) on the
## "swarm" stream so adding swarm groups never alters dungeon generation or basic
## demon placements.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")


## Returns an array of groups (each an Array[Vector2i] of up to SWARM_GROUP_SIZE
## distinct walkable cells inside one non-start room). Uses a different room per
## group whenever one with free cells exists. Never uses the start room,
## landmarks, or any cell in occupied_cells.
static func choose_spawn_groups(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int,
	occupied_cells: Array[Vector2i] = []
) -> Array[Array]:
	var desired_groups := CombatConfig.swarm_group_count_for_floor(floor_index)
	if desired_groups <= 0 or floor_data == null or floor_data.grid == null or floor_data.rooms.size() <= 1:
		return []

	var forbidden := _build_forbidden(floor_data, occupied_cells)

	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"swarm")
	service.free()

	var unused_rooms: Array[int] = []
	for room_idx in range(1, floor_data.rooms.size()):
		if not _free_cells_in_room(floor_data, floor_data.rooms[room_idx], forbidden).is_empty():
			unused_rooms.append(room_idx)
	var used_rooms: Array[int] = []

	var groups: Array[Array] = []
	for _g in desired_groups:
		unused_rooms = _filter_available_rooms(floor_data, unused_rooms, forbidden)
		var room_idx := -1
		if not unused_rooms.is_empty():
			var pick := rng.randi_range(0, unused_rooms.size() - 1)
			room_idx = unused_rooms[pick]
			unused_rooms.remove_at(pick)
			used_rooms.append(room_idx)
		else:
			var fallback_rooms := _filter_available_rooms(floor_data, used_rooms, forbidden)
			if fallback_rooms.is_empty():
				break
			room_idx = fallback_rooms[rng.randi_range(0, fallback_rooms.size() - 1)]

		var room := floor_data.rooms[room_idx]
		var free_cells := _free_cells_in_room(floor_data, room, forbidden)
		if free_cells.is_empty():
			continue

		var anchor := free_cells[rng.randi_range(0, free_cells.size() - 1)]
		var group_cells := _expand_group_bfs(
			floor_data.grid, room, anchor, forbidden, CombatConfig.SWARM_GROUP_SIZE
		)
		for cell in group_cells:
			forbidden[cell] = true
		if not group_cells.is_empty():
			groups.append(group_cells)

	return groups


## Spawns the floor's swarm groups (linked by group, not yet registered with TurnManager).
static func spawn_swarm_groups(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int,
	player: PlayerState,
	turns: TurnManager = null,
	occupied_cells: Array[Vector2i] = []
) -> Array[SwarmUnit]:
	var units: Array[SwarmUnit] = []
	for group_cells in choose_spawn_groups(floor_data, run_seed, floor_index, occupied_cells):
		var group: Array[SwarmUnit] = []
		for spawn_cell: Vector2i in group_cells:
			group.append(SwarmUnit.new(spawn_cell, floor_data.grid, player, turns))
		for member in group:
			member.set_group(group)
			units.append(member)
	return units


static func _build_forbidden(
	floor_data: FloorData,
	occupied_cells: Array[Vector2i]
) -> Dictionary[Vector2i, bool]:
	var forbidden: Dictionary[Vector2i, bool] = {
		floor_data.start_cell: true,
		floor_data.elevator_cell: true,
	}
	if floor_data.altar_room.has_area():
		forbidden[floor_data.altar_room.get_center()] = true
	if floor_data.upgrade_table_room.has_area():
		forbidden[floor_data.upgrade_table_room.get_center()] = true
	for cell in occupied_cells:
		forbidden[cell] = true
	return forbidden


static func _filter_available_rooms(
	floor_data: FloorData,
	room_indices: Array[int],
	forbidden: Dictionary[Vector2i, bool]
) -> Array[int]:
	var available: Array[int] = []
	for room_idx in room_indices:
		if not _free_cells_in_room(floor_data, floor_data.rooms[room_idx], forbidden).is_empty():
			available.append(room_idx)
	return available


static func _free_cells_in_room(
	floor_data: FloorData,
	room: Rect2i,
	forbidden: Dictionary[Vector2i, bool]
) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var cell := Vector2i(x, y)
			if not forbidden.has(cell) and floor_data.grid.is_walkable(cell):
				cells.append(cell)
	return cells


## Collects up to target_size free walkable cells in room, starting at anchor and
## expanding breadth-first in GridMapData's N, E, S, W neighbor order.
static func _expand_group_bfs(
	grid: GridMapData,
	room: Rect2i,
	anchor: Vector2i,
	forbidden: Dictionary[Vector2i, bool],
	target_size: int
) -> Array[Vector2i]:
	var chosen: Array[Vector2i] = [anchor]
	if target_size <= 1:
		return chosen

	var queue: Array[Vector2i] = [anchor]
	var head := 0
	var visited: Dictionary[Vector2i, bool] = {anchor: true}

	while head < queue.size() and chosen.size() < target_size:
		var current := queue[head]
		head += 1
		for neighbor in grid.get_neighbors(current):
			if visited.has(neighbor) or not room.has_point(neighbor) or not grid.is_walkable(neighbor):
				continue
			visited[neighbor] = true
			queue.append(neighbor)
			if not forbidden.has(neighbor):
				chosen.append(neighbor)
				if chosen.size() >= target_size:
					break
	return chosen
