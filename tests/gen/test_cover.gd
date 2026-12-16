extends GutTest

const MAIN := preload("res://scenes/main.tscn")


func test_cover_repeats_inside_rooms_from_floor_three() -> void:
	for depth in range(1, 11):
		var count := 0
		for run_seed in 20:
			var data := FloorGenerator.generate(run_seed, depth)
			var original := FloorGenerator.generate(run_seed, depth, false)
			assert_eq(data.grid.cover, FloorGenerator.generate(run_seed, depth).grid.cover)
			for cell in data.grid.cover:
				count += 1
				assert_eq(original.grid.get_cell(cell), GridMapData.Cell.FLOOR)
				assert_true(data.rooms.any(func(room: Rect2i) -> bool: return room.has_point(cell)))
				assert_false(cell in [data.start_cell, data.elevator_cell, data.altar_room.get_center()])
				assert_eq(data.grid.get_cell(cell), GridMapData.Cell.WALL)
		assert_eq(count > 0, depth >= 3, "floor %d" % depth)


func test_generated_cover_blocks_movement_sight_and_both_shots() -> void:
	for run_seed in 20:
		var grid := FloorGenerator.generate(run_seed, 8).grid
		if grid.cover.is_empty():
			continue
		var cell: Vector2i = grid.cover.keys()[0]
		var player := PlayerState.new(cell + Vector2i.LEFT, Facing.Dir.EAST)
		var unit := RangedUnit.new(cell + Vector2i.RIGHT, grid, player, TelegraphBoard.new())
		unit.awake = true
		assert_false(grid.is_walkable(cell))
		assert_false(BasicDemon.has_line_of_sight(grid, unit.cell, player.cell))
		var attacks := PlayerAttacks.new(grid, player, TurnManager.new())
		attacks.add_target(unit)
		var hp := unit.hp
		assert_true(attacks.try_ranged())
		assert_eq(unit.hp, hp)
		unit.take_turn(1)
		assert_false(unit.attack.is_active())
		assert_eq(grid.get_cell(cell), GridMapData.Cell.WALL)
		return
	fail_test("No generated cover")


func test_cover_survives_reload_and_excludes_chests_and_hazards() -> void:
	var seen := 0
	for depth in range(3, 11):
		var scene := MAIN.instantiate()
		scene.run_seed = 42
		scene.floor_index = depth
		add_child(scene)
		var cover: Dictionary = scene.floor_data.grid.cover.duplicate()
		seen += cover.size()
		for chest in scene.chests:
			assert_false(cover.has(chest.cell))
		for hazard in scene.hazard_field.hazards:
			for cell in hazard.cells:
				assert_false(cover.has(cell))
		var saved := RunSnapshot.capture(scene)
		assert_eq(RunSnapshot.restore(scene, JSON.parse_string(JSON.stringify(saved))), OK)
		assert_eq(scene.floor_data.grid.cover, cover)
		scene.free()
	assert_gt(seen, 0)
