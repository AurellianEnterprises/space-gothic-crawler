extends GutTest

const SEEDS := [1, 7, 42, 99, 321, 555, 1234, 98765]


func _occupied(data: FloorData, seed_value: int, floor_index: int) -> Array[Vector2i]:
	var roster := EnemySpawner.initial_roster(data, seed_value, floor_index,
			PlayerState.new(data.start_cell), TelegraphBoard.new())
	var demo := DemonstrationDemon.place(data, seed_value, floor_index, roster)
	return HazardPlacer.floor_start_occupied(roster, demo)


func _room_of(data: FloorData, cell: Vector2i) -> Rect2i:
	for room in data.rooms:
		if room.has_point(cell):
			return room
	return Rect2i()


func test_config_counts_per_floor() -> void:
	var expected := [0, 1, 1, 1, 2, 2, 2, 3, 3, 3]
	for floor_index in range(1, 11):
		assert_eq(HazardConfig.hazards_for_floor(floor_index), expected[floor_index - 1])


func test_strips_follow_placement_rules_across_seeds() -> void:
	for seed_value: int in SEEDS:
		for floor_index in range(1, 11):
			var data := FloorGenerator.generate(seed_value, floor_index)
			var occupied := _occupied(data, seed_value, floor_index)
			var strips := HazardPlacer.place(data, seed_value, floor_index, occupied)
			var label := "seed %d floor %d" % [seed_value, floor_index]
			assert_eq(strips.size(), HazardConfig.hazards_for_floor(floor_index), label)
			var allowed := HazardPlacer.eligible_rooms(data, floor_index)
			var used: Dictionary[Vector2i, bool] = {}
			var ticks: Array[int] = []
			for strip in strips:
				ticks.append(strip.tick())
				var cells := strip.cells
				assert_between(cells.size(), 2, 3, label)
				var step := cells[1] - cells[0]
				assert_true(step == Vector2i.RIGHT or step == Vector2i.DOWN, label)
				var room := _room_of(data, cells[0])
				assert_true(allowed.has(room), label + " allowed room")
				assert_ne(room, data.rooms.front(), label + " not start room")
				assert_ne(room, data.altar_room, label + " not altar room")
				assert_ne(room, data.upgrade_table_room, label + " not table room")
				if floor_index == CombatConfig.BOSS_FLOOR:
					assert_ne(room, data.rooms.back(), label + " not beacon room")
				for index in cells.size():
					var cell := cells[index]
					assert_eq(cell, cells[0] + step * index, label + " straight")
					assert_true(room.has_point(cell), label + " inside one room")
					assert_eq(data.grid.get_cell(cell), GridMapData.Cell.FLOOR, label + " not a doorway")
					assert_ne(cell, data.elevator_cell, label + " not elevator")
					assert_false(occupied.has(cell), label + " not on an enemy")
					assert_false(used.has(cell), label + " strips do not overlap")
					used[cell] = true
			# Staggered: no two strips on a floor share a phase.
			for i in ticks.size():
				for j in range(i + 1, ticks.size()):
					assert_ne(ticks[i], ticks[j], label + " staggered phases")


func test_same_seed_gives_same_strips_and_other_placements_are_unchanged() -> void:
	for seed_value: int in SEEDS:
		for floor_index: int in [2, 5, 8, 10]:
			var data := FloorGenerator.generate(seed_value, floor_index)
			var before := data.to_ascii()
			var occupied := _occupied(data, seed_value, floor_index)
			var first := HazardPlacer.place(data, seed_value, floor_index, occupied)
			var second := HazardPlacer.place(data, seed_value, floor_index, occupied)
			assert_eq(first.size(), second.size())
			for i in first.size():
				assert_eq(first[i].cells, second[i].cells)
				assert_eq(first[i].tick(), second[i].tick())
			# Placing draws from its own stream: terrain, doors and spawns stay the same.
			assert_eq(data.to_ascii(), before)
			var fresh := FloorGenerator.generate(seed_value, floor_index)
			assert_eq(fresh.to_ascii(), before)
			assert_eq(_occupied(fresh, seed_value, floor_index), occupied)


func test_floor_one_has_none() -> void:
	for seed_value: int in SEEDS:
		var data := FloorGenerator.generate(seed_value, 1)
		assert_true(HazardPlacer.place(data, seed_value, 1).is_empty())
