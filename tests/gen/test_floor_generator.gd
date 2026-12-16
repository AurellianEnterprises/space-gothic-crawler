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


func test_larger_rooms_counts_spacing_and_two_room_width() -> void:
	const EXPECTED_ROOMS := {
		1: 6, 2: 6, 3: 6,
		4: 8, 5: 8, 6: 8,
		7: 10, 8: 10, 9: 10,
		10: 12,
	}
	assert_eq(FloorGenerator.PITCH, 12)
	var min_seen := 99
	var max_seen := 0
	for floor_index in range(1, 11):
		var expected_count: int = EXPECTED_ROOMS[floor_index]
		var expected_rows := expected_count / 2
		for run_seed in 20:
			var data := FloorGenerator.generate(run_seed, floor_index)
			var replay := FloorGenerator.generate(run_seed, floor_index)
			var context := "seed %d floor %d" % [run_seed, floor_index]
			assert_eq(data.rooms.size(), expected_count, context)
			assert_eq(data.grid.size, Vector2i(2 * FloorGenerator.PITCH, expected_rows * FloorGenerator.PITCH), context)
			assert_eq(data.rooms, replay.rooms, context)
			assert_eq(data.to_ascii(), replay.to_ascii(), context)
			assert_eq(data.currency_room, replay.currency_room, context)
			assert_eq(data.grid.cover, replay.grid.cover, context)

			for r in expected_rows:
				var left := data.rooms[r * 2]
				var right := data.rooms[r * 2 + 1]
				assert_eq(right.get_center() - left.get_center(), Vector2i(FloorGenerator.PITCH, 0), context)
				if r > 0:
					for c in 2:
						var above := data.rooms[(r - 1) * 2 + c]
						var below := data.rooms[r * 2 + c]
						assert_eq(below.get_center() - above.get_center(), Vector2i(0, FloorGenerator.PITCH), context)

			for i in data.rooms.size():
				var room := data.rooms[i]
				assert_between(room.size.x, 5, 9, context)
				assert_between(room.size.y, 5, 9, context)
				min_seen = mini(min_seen, mini(room.size.x, room.size.y))
				max_seen = maxi(max_seen, maxi(room.size.x, room.size.y))
				assert_gte(room.position.x, 1, context)
				assert_gte(room.position.y, 1, context)
				assert_lte(room.end.x, data.grid.size.x - 1, context)
				assert_lte(room.end.y, data.grid.size.y - 1, context)
				for j in range(i + 1, data.rooms.size()):
					assert_false(room.intersects(data.rooms[j]), context)
					assert_false(room.grow(1).intersects(data.rooms[j]), context)
	assert_eq(min_seen, 5)
	assert_eq(max_seen, 9)


func test_hazards_chests_and_landmarks_place_legally_on_larger_floors() -> void:
	var saw_chest := false
	var saw_currency := false
	var saw_hazard := false
	for floor_index in range(1, 11):
		for run_seed in 8:
			var data := FloorGenerator.generate(run_seed, floor_index)
			var context := "seed %d floor %d" % [run_seed, floor_index]
			var initial := EnemySpawner.initial_roster(
				data, run_seed, floor_index, PlayerState.new(data.start_cell), TelegraphBoard.new()
			)
			var demo := DemonstrationDemon.place(data, run_seed, floor_index, initial)
			var occupied := HazardPlacer.floor_start_occupied(initial, demo)
			var electric := HazardPlacer.place(data, run_seed, floor_index, occupied)
			var vents := HazardPlacer.place_fire_vents(data, run_seed, floor_index, occupied, electric)
			var breaches := HazardPlacer.place_breaches(data, run_seed, floor_index, occupied, electric, vents)
			var spikes := HazardPlacer.place_spikes(data, run_seed, floor_index, occupied, electric, vents, breaches)
			var all_hazards: Array[Hazard] = []
			all_hazards.append_array(electric)
			all_hazards.append_array(vents)
			all_hazards.append_array(breaches)
			all_hazards.append_array(spikes)
			var chests := ChestPlacer.place(data, run_seed, floor_index, initial, demo, all_hazards)

			var landmarks := [
				data.start_cell, data.elevator_cell,
				data.altar_room.get_center(), data.upgrade_table_room.get_center(),
			]
			var hazard_cells: Dictionary[Vector2i, bool] = {}
			for hazard in all_hazards:
				saw_hazard = true
				for cell in hazard.cells:
					assert_eq(data.grid.get_cell(cell), GridMapData.Cell.FLOOR, context)
					assert_false(cell in landmarks, context)
					assert_false(hazard_cells.has(cell), context)
					hazard_cells[cell] = true
			for chest in chests:
				saw_chest = true
				assert_eq(data.grid.get_cell(chest.cell), GridMapData.Cell.FLOOR, context)
				assert_false(chest.cell in landmarks, context)
				assert_false(hazard_cells.has(chest.cell), context)
			if data.currency_room.has_area():
				saw_currency = true
				assert_true(
					data.grid.get_cell(data.currency_door)
						in [GridMapData.Cell.DOOR_OPEN, GridMapData.Cell.DOOR_CLOSED],
					context
				)
	assert_true(saw_hazard)
	assert_true(saw_chest)
	assert_true(saw_currency)


func test_new_layout_save_reloads_and_older_layout_save_is_rejected_cleanly() -> void:
	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var source: Node2D = main_scene.instantiate()
	source.run_seed = 42
	source.floor_index = 5
	add_child_autofree(source)

	var snap := RunSnapshot.capture(source)
	var round_tripped: Variant = JSON.parse_string(JSON.stringify(snap))
	var target: Node2D = main_scene.instantiate()
	target.run_seed = 99
	target.floor_index = 1
	add_child_autofree(target)

	assert_eq(RunSnapshot.restore(target, round_tripped), OK)
	assert_eq(RunSnapshot.capture(target), snap)
	assert_eq(target.floor_data.to_ascii(), source.floor_data.to_ascii())

	# Case 1: an older 9-pitch layout save with old door coordinates is rejected cleanly.
	var old_with_doors := snap.duplicate(true)
	old_with_doors["doors"] = [
		{"cell": [7, 4], "open": true},
		{"cell": [10, 4], "open": true},
		{"cell": [4, 7], "open": true},
		{"cell": [4, 10], "open": true},
	]
	assert_eq(RunSnapshot.validate(old_with_doors), ERR_INVALID_DATA)
	assert_eq(RunSnapshot.restore(target, old_with_doors), ERR_INVALID_DATA)

	# Case 2: a pre-doors older layout save whose stored player cell sits on a wall in the
	# new 12-pitch layout is rejected cleanly without mutating the live scene.
	var wall_cell := Vector2i(-1, -1)
	for y in target.floor_data.grid.size.y:
		for x in target.floor_data.grid.size.x:
			var candidate := Vector2i(x, y)
			if target.floor_data.grid.get_cell(candidate) == GridMapData.Cell.WALL:
				wall_cell = candidate
				break
		if wall_cell != Vector2i(-1, -1):
			break
	assert_ne(wall_cell, Vector2i(-1, -1))
	var old_without_doors := snap.duplicate(true)
	old_without_doors.erase("doors")
	old_without_doors["cell"] = [wall_cell.x, wall_cell.y]
	assert_eq(RunSnapshot.validate(old_without_doors), ERR_INVALID_DATA)
	assert_eq(RunSnapshot.restore(target, old_without_doors), ERR_INVALID_DATA)
	assert_eq(RunSnapshot.capture(target), snap)
