class_name RushCrawlerSpawner
extends RefCounted
## Deterministically chooses one pack of rush crawler cells on a private "rush" stream
## so adding rush crawlers never alters existing enemy placements.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")


## Returns up to pack_count * RUSH_PACK_SIZE distinct walkable cells inside eligible rooms.
## By default never spawns before RUSH_FIRST_FLOOR, never in the start, altar, upgrade-table
## or elevator/beacon rooms, and never on already-occupied cells. When streak difficulty spawns
## a pack on a 4-room early floor (floors 1..3), falls back to the elevator room while keeping
## elevator_cell free.
static func choose_spawn_cells(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int,
	occupied_cells: Array[Vector2i] = [],
	pack_count: int = -1
) -> Array[Vector2i]:
	var packs := CombatConfig.rush_pack_count_for_floor(floor_index) if pack_count < 0 else pack_count
	if packs <= 0:
		return []
	if floor_data == null or floor_data.grid == null or floor_data.rooms.is_empty():
		return []

	var forbidden: Dictionary[Vector2i, bool] = {}
	for cell in occupied_cells:
		forbidden[cell] = true

	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"rush")
	service.free()

	var chosen: Array[Vector2i] = []
	for _i in packs:
		var allow_elevator_room := false
		var eligible := _eligible_rooms(floor_data, forbidden, false)
		if eligible.is_empty() and chosen.is_empty() and floor_index != CombatConfig.BOSS_FLOOR:
			allow_elevator_room = true
			forbidden[floor_data.elevator_cell] = true
			eligible = _eligible_rooms(floor_data, forbidden, true)
		if eligible.is_empty():
			break
		var room := eligible[rng.randi_range(0, eligible.size() - 1)]
		var free := _free_cells_in_room(floor_data, room, forbidden)
		if free.is_empty():
			break
		var anchor := free[rng.randi_range(0, free.size() - 1)]
		var pack := _expand_pack_bfs(
			floor_data.grid, room, anchor, forbidden, CombatConfig.RUSH_PACK_SIZE
		)
		for cell in pack:
			forbidden[cell] = true
			chosen.append(cell)
		if allow_elevator_room:
			break
	return chosen


static func spawn_pack(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int,
	player: PlayerState,
	board: TelegraphBoard,
	turns: TurnManager = null,
	occupied_cells: Array[Vector2i] = [],
	pack_count: int = -1
) -> Array[RushCrawler]:
	var pack: Array[RushCrawler] = []
	for spawn_cell in choose_spawn_cells(floor_data, run_seed, floor_index, occupied_cells, pack_count):
		pack.append(RushCrawler.new(spawn_cell, floor_data.grid, player, board, turns))
	return pack


static func _eligible_rooms(
	floor_data: FloorData,
	forbidden: Dictionary[Vector2i, bool],
	allow_elevator_room: bool
) -> Array[Rect2i]:
	var full_rooms: Array[Rect2i] = []
	var partial_rooms: Array[Rect2i] = []
	for room in floor_data.rooms:
		if _is_excluded_room(floor_data, room, allow_elevator_room):
			continue
		var free_cells := _free_cells_in_room(floor_data, room, forbidden)
		if free_cells.size() >= CombatConfig.RUSH_PACK_SIZE:
			full_rooms.append(room)
		elif not free_cells.is_empty():
			partial_rooms.append(room)
	return full_rooms if not full_rooms.is_empty() else partial_rooms


static func _is_excluded_room(
	floor_data: FloorData, room: Rect2i, allow_elevator_room: bool = false
) -> bool:
	if room.has_point(floor_data.start_cell):
		return true
	if not allow_elevator_room and room.has_point(floor_data.elevator_cell):
		return true
	if floor_data.altar_room.has_area() and room == floor_data.altar_room:
		return true
	if floor_data.upgrade_table_room.has_area() and room == floor_data.upgrade_table_room:
		return true
	return false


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


static func _expand_pack_bfs(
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
