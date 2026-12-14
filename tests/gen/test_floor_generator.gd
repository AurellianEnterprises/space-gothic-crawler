extends GutTest


func test_replay_is_independent_of_generation_order() -> void:
	var first := FloorGenerator.generate(42, 1)
	var other := FloorGenerator.generate(43, 1)
	var second := FloorGenerator.generate(42, 2)
	var replay := FloorGenerator.generate(42, 1)
	assert_eq(first.rooms, replay.rooms)
	assert_eq(first.start_cell, replay.start_cell)
	assert_eq(first.elevator_cell, replay.elevator_cell)
	assert_eq(first.altar_room, replay.altar_room)
	assert_eq(first.upgrade_table_room, replay.upgrade_table_room)
	assert_eq(first.grid.size, replay.grid.size)
	for y in first.grid.size.y:
		for x in first.grid.size.x:
			var cell := Vector2i(x, y)
			assert_eq(first.grid.get_cell(cell), replay.grid.get_cell(cell))
	assert_eq(first.to_ascii(), replay.to_ascii())
	assert_ne(first.to_ascii(), other.to_ascii())
	assert_ne(first.to_ascii(), second.to_ascii())
	assert_eq(first.to_ascii().split("\n").size(), first.grid.size.y)


func _reachable(grid: GridMapData, start: Vector2i) -> int:
	var seen := {start: true}
	var pending: Array[Vector2i] = [start]
	while not pending.is_empty():
		for neighbor in grid.get_walkable_neighbors(pending.pop_back()):
			if not seen.has(neighbor):
				seen[neighbor] = true
				pending.append(neighbor)
	return seen.size()


func test_all_cells_and_landmarks_reachable_across_200_seeds() -> void:
	for run_seed in 200:
		var index := 1 + run_seed % 10
		var data := FloorGenerator.generate(run_seed, index)
		var context := "seed %d floor %d" % [run_seed, index]
		var count := 0
		var doors := 0
		for y in data.grid.size.y:
			for x in data.grid.size.x:
				var cell := Vector2i(x, y)
				if data.grid.get_cell(cell) != GridMapData.Cell.WALL:
					count += 1
				if data.grid.get_cell(cell) == GridMapData.Cell.DOOR_OPEN:
					doors += 1
		assert_gt(doors, 0, context)
		assert_eq(_reachable(data.grid, data.start_cell), count, context)
		assert_has(data.rooms, data.altar_room, context)
		assert_has(data.rooms, data.upgrade_table_room, context)
		var landmarks := [
			data.start_cell, data.elevator_cell,
			data.altar_room.get_center(), data.upgrade_table_room.get_center()
		]
		for point in landmarks:
			assert_eq(landmarks.count(point), 1, context)
			assert_eq(data.grid.get_cell(point), GridMapData.Cell.FLOOR, context)


func test_last_floor_has_more_walkable_space_on_average() -> void:
	var first := 0
	var last := 0
	for run_seed in 20:
		var a := FloorGenerator.generate(run_seed, 1)
		var b := FloorGenerator.generate(run_seed, 10)
		first += _reachable(a.grid, a.start_cell)
		last += _reachable(b.grid, b.start_cell)
	assert_gt(last, first)
