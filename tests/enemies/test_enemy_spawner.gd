extends GutTest


func test_depth_ramp_formula_across_floors_one_to_ten() -> void:
	var expected: Array[int] = [2, 2, 3, 3, 4, 4, 5, 5, 6, 6]
	for floor_index in range(1, 11):
		assert_eq(
			CombatConfig.basic_demon_count_for_floor(floor_index),
			expected[floor_index - 1],
			"floor %d" % floor_index
		)


func test_spawns_match_depth_ramp_constraints_and_determinism_across_seeds() -> void:
	var expected_counts: Array[int] = [2, 2, 3, 3, 4, 4, 5, 5, 6, 6]
	for run_seed in [1, 7, 42, 99, 1337]:
		for floor_index in range(1, 11):
			var floor_data := FloorGenerator.generate(run_seed, floor_index)
			var cells := EnemySpawner.choose_spawn_cells(floor_data, run_seed, floor_index)
			var replay := EnemySpawner.choose_spawn_cells(floor_data, run_seed, floor_index)
			var ctx := "seed %d floor %d" % [run_seed, floor_index]

			assert_eq(cells, replay, ctx)
			assert_eq(cells.size(), expected_counts[floor_index - 1], ctx)

			var forbidden := [
				floor_data.start_cell,
				floor_data.elevator_cell,
				floor_data.altar_room.get_center(),
				floor_data.upgrade_table_room.get_center(),
			]
			var seen: Dictionary[Vector2i, bool] = {}
			for cell in cells:
				assert_true(floor_data.grid.is_walkable(cell), ctx)
				assert_false(floor_data.rooms.front().has_point(cell), ctx)
				assert_false(forbidden.has(cell), ctx)
				assert_false(seen.has(cell), ctx)
				seen[cell] = true
				var in_non_start_room := false
				for room_idx in range(1, floor_data.rooms.size()):
					if floor_data.rooms[room_idx].has_point(cell):
						in_non_start_room = true
						break
				assert_true(in_non_start_room, ctx)


func test_spawning_is_independent_of_call_order() -> void:
	var floor_1 := FloorGenerator.generate(42, 1)
	var floor_10 := FloorGenerator.generate(42, 10)
	var first := EnemySpawner.choose_spawn_cells(floor_1, 42, 1)
	var _other := EnemySpawner.choose_spawn_cells(floor_10, 42, 10)
	var _different_seed := EnemySpawner.choose_spawn_cells(floor_1, 43, 1)
	var replay := EnemySpawner.choose_spawn_cells(floor_1, 42, 1)
	assert_eq(first, replay)


func test_clamps_to_available_cells_when_floor_has_too_few_valid_spots() -> void:
	var floor_data := FloorData.new()
	floor_data.grid = GridMapData.new(Vector2i(10, 10), GridMapData.Cell.WALL)
	var start_room := Rect2i(1, 1, 3, 3)
	var tiny_room := Rect2i(6, 1, 2, 1)
	floor_data.rooms = [start_room, tiny_room]
	for room in floor_data.rooms:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				floor_data.grid.set_cell(Vector2i(x, y), GridMapData.Cell.FLOOR)
	floor_data.start_cell = start_room.get_center()
	floor_data.elevator_cell = Vector2i(6, 1)

	# Only one valid cell remains in tiny_room: (7, 1).
	var cells := EnemySpawner.choose_spawn_cells(floor_data, 42, 10)
	assert_eq(cells, [Vector2i(7, 1)] as Array[Vector2i])
