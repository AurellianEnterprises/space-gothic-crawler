extends GutTest


func test_seeded_spawn_across_floors() -> void:
	for depth in range(1, 11):
		var data := FloorGenerator.generate(42, depth)
		var knight := PlayerState.new(data.start_cell)
		var cells: Array[Vector2i] = []
		for replay in 2:
			var roster := EnemySpawner.initial_roster(data, 42, depth, knight, TelegraphBoard.new())
			var elites := roster.filter(func(enemy): return enemy is Elite)
			assert_eq(elites.size(), int(depth >= 4))
			for elite in elites:
				cells.append(elite.cell)
				assert_false(data.rooms[0].has_point(elite.cell))
				assert_false(data.altar_room.has_point(elite.cell))
				assert_false(data.upgrade_table_room.has_point(elite.cell))
				assert_ne(elite.cell, data.elevator_cell)
				for other in roster:
					if other != elite:
						assert_ne(elite.cell, other.cell)
				var occupied := HazardPlacer.floor_start_occupied(roster, null)
				for strip in HazardPlacer.place(data, 42, depth, occupied):
					assert_false(strip.cells.has(elite.cell))
		if cells.size() == 2:
			assert_eq(cells[0], cells[1])


func test_noise_walk_wait_and_melee() -> void:
	var grid := GridMapData.new(Vector2i(9, 9), GridMapData.Cell.FLOOR)
	for y in 9:
		grid.set_cell(Vector2i(5, y), GridMapData.Cell.WALL)
	var knight := PlayerState.new(Vector2i(7, 2))
	var board := TelegraphBoard.new()
	var elite := Elite.new(Vector2i(4, 2), grid, knight, board)
	assert_eq(elite.hp, 8)
	var bus := NoiseBus.new()
	bus.grid = grid
	bus.register_listener(elite)
	var source := Vector2i(2, 2)
	bus.emit_noise(source, 1)
	elite.take_turn(1)
	assert_false(elite.awake)
	bus.emit_noise(source, 2)
	assert_true(elite.awake)
	elite.take_turn(2)
	assert_eq(elite.cell, Vector2i(3, 2))
	elite.take_turn(3)
	assert_eq(elite.cell, source)
	assert_false(elite.investigating)
	elite.take_turn(4)
	assert_eq(elite.cell, source)
	knight.cell = source + Vector2i.DOWN
	watch_signals(elite.attack)
	elite.take_turn(5)
	assert_has(board.active_cells(), knight.cell)
	assert_signal_not_emitted(elite.attack, "hit_player")
	elite.on_noise(Vector2i.ZERO, 8)
	elite.take_turn(6)
	assert_false(elite.investigating)
	assert_signal_emitted_with_parameters(elite.attack, "hit_player", [2, source])
	assert_true(board.active_cells().is_empty())
