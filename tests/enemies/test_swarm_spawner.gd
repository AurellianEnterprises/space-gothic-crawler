extends GutTest


func test_depth_ramp_formula_across_floors_one_to_ten() -> void:
	var expected_groups: Array[int] = [0, 1, 1, 1, 2, 2, 2, 3, 3, 3]
	for floor_index in range(1, 11):
		assert_eq(
			CombatConfig.swarm_group_count_for_floor(floor_index),
			expected_groups[floor_index - 1],
			"floor %d" % floor_index
		)


func test_spawns_match_ramp_room_constraints_determinism_and_leave_demons_unchanged() -> void:
	var expected_groups: Array[int] = [0, 1, 1, 1, 2, 2, 2, 3, 3, 3]
	for run_seed in [1, 7, 42, 99, 1337]:
		for floor_index in range(1, 11):
			var floor_data := FloorGenerator.generate(run_seed, floor_index)
			var demon_cells_before := EnemySpawner.choose_spawn_cells(floor_data, run_seed, floor_index)
			var groups := SwarmSpawner.choose_spawn_groups(
				floor_data, run_seed, floor_index, demon_cells_before
			)
			var replay := SwarmSpawner.choose_spawn_groups(
				floor_data, run_seed, floor_index, demon_cells_before
			)
			var demon_cells_after := EnemySpawner.choose_spawn_cells(floor_data, run_seed, floor_index)
			var ctx := "seed %d floor %d" % [run_seed, floor_index]

			assert_eq(demon_cells_after, demon_cells_before, "swarm never changes demon spawns: " + ctx)
			assert_eq(groups, replay, ctx)
			assert_eq(groups.size(), expected_groups[floor_index - 1], ctx)

			var forbidden: Dictionary[Vector2i, bool] = {
				floor_data.start_cell: true,
				floor_data.elevator_cell: true,
				floor_data.altar_room.get_center(): true,
				floor_data.upgrade_table_room.get_center(): true,
			}
			for demon_cell in demon_cells_before:
				forbidden[demon_cell] = true

			var seen: Dictionary[Vector2i, bool] = {}
			var group_rooms: Dictionary[int, bool] = {}
			for group_cells in groups:
				assert_eq(group_cells.size(), CombatConfig.SWARM_GROUP_SIZE, ctx)
				var room_idx := _find_non_start_room(floor_data, group_cells[0])
				assert_ne(room_idx, -1, "group starts in a non-start room: " + ctx)
				assert_false(group_rooms.has(room_idx), "distinct room per group: " + ctx)
				group_rooms[room_idx] = true
				for cell: Vector2i in group_cells:
					assert_true(floor_data.grid.is_walkable(cell), ctx)
					assert_false(floor_data.rooms.front().has_point(cell), ctx)
					assert_true(floor_data.rooms[room_idx].has_point(cell), "whole group in one room: " + ctx)
					assert_false(forbidden.has(cell), ctx)
					assert_false(seen.has(cell), ctx)
					seen[cell] = true


func test_spawning_is_independent_of_call_order_and_shared_rng() -> void:
	RngService.start_run(42)
	var expected_enemy_roll := RngService.stream(&"enemies").randi()
	RngService.start_run(42)

	var floor_2 := FloorGenerator.generate(42, 2)
	var floor_9 := FloorGenerator.generate(42, 9)
	var first := SwarmSpawner.choose_spawn_groups(floor_2, 42, 2)
	var _other := SwarmSpawner.choose_spawn_groups(floor_9, 42, 9)
	var _different_seed := SwarmSpawner.choose_spawn_groups(floor_2, 43, 2)
	var replay := SwarmSpawner.choose_spawn_groups(floor_2, 42, 2)

	assert_eq(first, replay)
	assert_eq(RngService.stream(&"enemies").randi(), expected_enemy_roll)


func test_group_clamps_to_available_cells_and_expands_bfs_nesw() -> void:
	# Custom floor with start room and a tiny 2x2 room where 2 of 4 cells are occupied -> fits 2 units.
	var floor_data := FloorData.new()
	floor_data.grid = GridMapData.new(Vector2i(10, 10), GridMapData.Cell.WALL)
	var start_room := Rect2i(1, 1, 3, 3)
	var tiny_room := Rect2i(6, 1, 2, 2)
	floor_data.rooms = [start_room, tiny_room]
	for room in floor_data.rooms:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				floor_data.grid.set_cell(Vector2i(x, y), GridMapData.Cell.FLOOR)
	floor_data.start_cell = start_room.get_center()
	floor_data.elevator_cell = Vector2i(6, 1)

	var occupied: Array[Vector2i] = [Vector2i(7, 1)]
	var groups := SwarmSpawner.choose_spawn_groups(floor_data, 42, 2, occupied)
	assert_eq(groups.size(), 1)
	assert_eq(groups[0].size(), 2)
	for cell: Vector2i in groups[0]:
		assert_true(cell == Vector2i(6, 2) or cell == Vector2i(7, 2))

	# Verify BFS N, E, S, W expansion order from a 3x3 cross room with center anchor.
	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	var room := Rect2i(1, 1, 3, 3)
	var empty_forbidden: Dictionary[Vector2i, bool] = {}
	var expanded := SwarmSpawner._expand_group_bfs(
		grid, room, Vector2i(2, 2), empty_forbidden, 3
	)
	# Center (2, 2), then N (2, 1), then E (3, 2).
	assert_eq(expanded, [Vector2i(2, 2), Vector2i(2, 1), Vector2i(3, 2)] as Array[Vector2i])


func _find_non_start_room(floor_data: FloorData, cell: Vector2i) -> int:
	for room_idx in range(1, floor_data.rooms.size()):
		if floor_data.rooms[room_idx].has_point(cell):
			return room_idx
	return -1


func test_prefers_full_shooter_then_basic_then_empty_rooms() -> void:
	var data := FloorData.new()
	data.grid = GridMapData.new(Vector2i(16, 4), GridMapData.Cell.FLOOR)
	data.rooms = [Rect2i(0, 0, 2, 2), Rect2i(4, 0, 2, 2), Rect2i(8, 0, 2, 2), Rect2i(12, 0, 2, 2)]
	var player := PlayerState.new(Vector2i.ZERO)
	var basic := BasicDemon.new(Vector2i(8, 0), data.grid, player)
	var board := TelegraphBoard.new()
	var pos := Vector2i(12, 0)
	for shooter in [RangedUnit.new(pos, data.grid, player, board), Grenadier.new(pos, data.grid, player, board)]:
		var groups := SwarmSpawner.choose_spawn_groups(data, 42, 8, [], [basic, shooter])
		assert_eq(groups.size(), 3)
		for i in 3:
			assert_eq(groups[i].size(), 3)
			for tile in groups[i]:
				assert_ne(tile, pos)
				assert_ne(tile, basic.cell)
				assert_true(data.rooms[3 - i].has_point(tile))
	data.grid.set_cell(Vector2i(12, 1), GridMapData.Cell.DOOR_CLOSED)
	var placed := [basic, Grenadier.new(pos, data.grid, player, board)]
	var fallback := SwarmSpawner.choose_spawn_groups(data, 42, 2, [], placed)
	assert_true(data.rooms[2].has_point(fallback[0][0]))


func test_mixed_pack_cells_unchanged_and_swarm_placement_replays() -> void:
	for depth in [2, 5, 8]:
		var data := FloorGenerator.generate(42, depth)
		var player := PlayerState.new(data.start_cell)
		var board := TelegraphBoard.new()
		var plan := EnemySpawner.composition_plan(42, depth)
		var packs := EnemySpawner._spawn_packs(data, 42, depth, player, board, plan.packs)
		var roster := EnemySpawner.initial_roster(data, 42, depth, player, board)
		for i in packs.size():
			assert_eq(roster[i].cell, packs[i].cell)
			assert_eq(roster[i].get_script(), packs[i].get_script())
		var index := packs.size()
		for group in SwarmSpawner.choose_spawn_groups(data, 42, depth, [], packs):
			assert_eq(group.size(), 3)
			for tile in group:
				assert_true(roster[index] is SwarmUnit)
				assert_true(roster[index].awake)
				assert_eq(roster[index].cell, tile)
				index += 1
