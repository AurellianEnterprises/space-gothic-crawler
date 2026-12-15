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
		for neighbor in grid.get_neighbors(pending.pop_back()):
			if grid.get_cell(neighbor) == GridMapData.Cell.WALL or neighbor == grid.movement_blocker:
				continue
			if not seen.has(neighbor):
				seen[neighbor] = true
				pending.append(neighbor)
	return seen.size()


func _touches_room(cell: Vector2i, room: Rect2i) -> bool:
	for dir: Facing.Dir in Facing.Dir.values():
		if room.has_point(cell + Facing.offset(dir)):
			return true
	return false


func test_all_cells_and_landmarks_reachable_across_200_seeds() -> void:
	var total_eligible := 0
	var total_closed := 0
	for run_seed in 200:
		var index := 1 + run_seed % 10
		var data := FloorGenerator.generate(run_seed, index)
		var context := "seed %d floor %d" % [run_seed, index]
		var count := 0
		var doors := 0
		var special_rooms: Array[Rect2i] = [
			data.rooms.front(), data.altar_room, data.upgrade_table_room,
		]
		if index == CombatConfig.BOSS_FLOOR:
			special_rooms.append(data.rooms.back())
		for y in data.grid.size.y:
			for x in data.grid.size.x:
				var cell := Vector2i(x, y)
				var type := data.grid.get_cell(cell)
				if type != GridMapData.Cell.WALL:
					count += 1
				if type == GridMapData.Cell.DOOR_OPEN or type == GridMapData.Cell.DOOR_CLOSED:
					doors += 1
					var touches_special := false
					for room in special_rooms:
						if _touches_room(cell, room):
							touches_special = true
							break
					if touches_special:
						assert_eq(type, GridMapData.Cell.DOOR_OPEN, "%s special room door stays open" % context)
					else:
						total_eligible += 1
						if type == GridMapData.Cell.DOOR_CLOSED:
							total_closed += 1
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
	assert_gt(total_closed, 0, "some eligible doors must start closed")
	assert_lt(total_closed, total_eligible, "some eligible doors must stay open")
	var ratio := float(total_closed) / float(total_eligible)
	assert_between(ratio, 0.25, 0.42, "closed door share should stay near DOOR_CLOSED_CHANCE")


func test_last_floor_has_more_walkable_space_on_average() -> void:
	var first := 0
	var last := 0
	for run_seed in 20:
		var a := FloorGenerator.generate(run_seed, 1)
		var b := FloorGenerator.generate(run_seed, 10)
		first += _reachable(a.grid, a.start_cell)
		last += _reachable(b.grid, b.start_cell)
	assert_gt(last, first)
