class_name EnemySpawner
extends RefCounted
## Deterministically chooses spawn cells and constructs a floor's basic demons.
##
## Uses a private RngService instance seeded from (run_seed, floor_index) on the
## "enemies" stream, matching FloorGenerator so spawning does not depend on call
## order or alter active run streams.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")


## Returns distinct walkable room cells outside the start room and away from
## landmarks. If fewer valid cells exist than the floor's target count, returns
## as many as fit.
static func choose_spawn_cells(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int
) -> Array[Vector2i]:
	var candidates := _collect_candidates(floor_data)
	var desired := CombatConfig.basic_demon_count_for_floor(floor_index)
	var count := mini(desired, candidates.size())
	if count <= 0:
		return []

	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"enemies")
	service.free()

	var chosen: Array[Vector2i] = []
	for i in count:
		var pick := rng.randi_range(i, candidates.size() - 1)
		var cell := candidates[pick]
		candidates[pick] = candidates[i]
		candidates[i] = cell
		chosen.append(cell)
	return chosen


## Spawns the floor's basic demons (not yet registered with TurnManager).
static func spawn_basic_demons(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int,
	player: PlayerState,
	turns: TurnManager = null
) -> Array[BasicDemon]:
	var demons: Array[BasicDemon] = []
	for spawn_cell in choose_spawn_cells(floor_data, run_seed, floor_index):
		demons.append(BasicDemon.new(spawn_cell, floor_data.grid, player, turns))
	return demons


static func _collect_candidates(floor_data: FloorData) -> Array[Vector2i]:
	if floor_data == null or floor_data.grid == null or floor_data.rooms.size() <= 1:
		return []

	var forbidden: Dictionary[Vector2i, bool] = {
		floor_data.start_cell: true,
		floor_data.elevator_cell: true,
	}
	if floor_data.altar_room.has_area():
		forbidden[floor_data.altar_room.get_center()] = true
	if floor_data.upgrade_table_room.has_area():
		forbidden[floor_data.upgrade_table_room.get_center()] = true

	var seen: Dictionary[Vector2i, bool] = {}
	var candidates: Array[Vector2i] = []
	# Skip rooms[0] (the start room).
	for room_idx in range(1, floor_data.rooms.size()):
		var room := floor_data.rooms[room_idx]
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var cell := Vector2i(x, y)
				if forbidden.has(cell) or seen.has(cell):
					continue
				if floor_data.grid.is_walkable(cell):
					seen[cell] = true
					candidates.append(cell)
	return candidates
