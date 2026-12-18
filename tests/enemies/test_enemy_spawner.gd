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


func test_mixed_packs_use_connected_free_cells_and_distinct_rooms() -> void:
	var counts := [2, 2, 3, 3, 4, 4, 5, 5, 6, 6]
	var seen := {}
	for depth in range(1, 11):
		for run_seed in [1, 7, 42, 99, 1337, 777, 321, 88]:
			var data := FloorGenerator.generate(run_seed, depth)
			var plan := EnemySpawner.composition_plan(run_seed, depth)
			assert_eq(plan.packs.size(), counts[depth - 1])
			assert_eq(plan.ranged_count > 0, depth >= 2)
			assert_eq(plan.rush_packs > 0, depth >= 3)
			assert_eq(plan.grenadier_count > 0, depth >= 4)
			var roster := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new()
			)
			var used := {}
			var occupied := [data.start_cell, data.elevator_cell, data.altar_room.get_center(),
					data.upgrade_table_room.get_center()]
			var index := 0
			for kind in plan.packs:
				seen[kind] = true
				var anchor := roster[index].cell
				var room := data.rooms.filter(func(r: Rect2i): return r.has_point(anchor))
				assert_eq(room.size(), 1)
				assert_ne(room[0], data.rooms[0])
				assert_false(used.has(room[0]))
				used[room[0]] = true
				var group: Array[Vector2i] = []
				for i in range(2 if kind == EnemySpawner.Pack.BASIC else 3):
					var enemy := roster[index]
					index += 1
					if i < 2:
						if kind in [EnemySpawner.Pack.RUSH_RANGED, EnemySpawner.Pack.RUSH_GRENADE]:
							assert_true(enemy is RushCrawler)
						else:
							assert_true(enemy is BasicDemon)
					elif kind in [EnemySpawner.Pack.RANGED, EnemySpawner.Pack.RUSH_RANGED]:
						assert_true(enemy is RangedUnit)
					else:
						assert_true(enemy is Grenadier)
					assert_true(room[0].has_point(enemy.cell))
					assert_true(data.grid.is_walkable(enemy.cell))
					assert_false(enemy.cell in occupied)
					if i > 0:
						assert_true(group.any(func(c: Vector2i): return c in data.grid.get_neighbors(enemy.cell)))
					group.append(enemy.cell)
					occupied.append(enemy.cell)
	assert_eq(seen.size(), 5)


func test_streak_can_add_one_pack() -> void:
	var extra := false
	for run_seed in range(1, 41):
		var plan := EnemySpawner.composition_plan(run_seed, 5, 7)
		assert_true(plan.packs.size() in [4, 5])
		extra = extra or plan.packs.size() == 5
	assert_true(extra)


func test_packs_share_the_only_room_without_crossing_a_blocked_cell() -> void:
	var data := FloorData.new()
	data.grid = GridMapData.new(Vector2i(10, 5), GridMapData.Cell.FLOOR)
	data.rooms = [Rect2i(0, 0, 2, 2), Rect2i(3, 1, 5, 1)]
	data.elevator_cell = Vector2i(5, 1)
	var groups := EnemySpawner._spawn_packs(data, 42, 1, PlayerState.new(Vector2i.ZERO),
			TelegraphBoard.new(), [EnemySpawner.Pack.BASIC, EnemySpawner.Pack.BASIC])
	assert_eq(groups.size(), 4)
	var cells := groups.map(func(e): return e.cell)
	cells.sort()
	assert_eq(cells, [Vector2i(3, 1), Vector2i(4, 1), Vector2i(6, 1), Vector2i(7, 1)])
	assert_eq(groups[0].cell.distance_to(groups[1].cell), 1.0)
	assert_eq(groups[2].cell.distance_to(groups[3].cell), 1.0)
