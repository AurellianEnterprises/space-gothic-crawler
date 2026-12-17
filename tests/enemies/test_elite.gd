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


func test_elites_avoid_fire_vents() -> void:
	for run_seed in [45, 46, 55, 56, 63]:
		for depth in range(4, 11):
			var data := FloorGenerator.generate(run_seed, depth)
			var knight := PlayerState.new(data.start_cell)
			var roster := EnemySpawner.initial_roster(data, run_seed, depth, knight, TelegraphBoard.new())
			var occupied := HazardPlacer.floor_start_occupied(roster, null)
			var strips := HazardPlacer.place(data, run_seed, depth, occupied)
			var vents := HazardPlacer.place_fire_vents(data, run_seed, depth, occupied, strips)
			for enemy in roster:
				if enemy is Elite:
					for vent in vents:
						assert_false(vent.cells.has(enemy.cell), "seed %d floor %d" % [run_seed, depth])


func test_noise_walk_patrol_and_melee() -> void:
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
	assert_ne(elite.cell, source)
	assert_true(elite.patrolling)
	knight.cell = elite.cell + Vector2i.DOWN
	watch_signals(elite.attack)
	elite.take_turn(5)
	assert_false(elite.patrolling)
	assert_has(board.active_cells(), knight.cell)
	assert_signal_not_emitted(elite.attack, "hit_player")
	elite.on_noise(Vector2i.ZERO, 8)
	elite.take_turn(6)
	assert_false(elite.investigating)
	assert_signal_emitted_with_parameters(elite.attack, "hit_player", [2, elite.cell])
	assert_true(board.active_cells().is_empty())


func test_own_door_noise_preserves_investigation_and_chase() -> void:
	for investigate in [true, false]:
		var grid := GridMapData.new(Vector2i(7, 1), GridMapData.Cell.FLOOR)
		grid.set_cell(Vector2i.RIGHT, GridMapData.Cell.DOOR_CLOSED)
		grid.set_cell(Vector2i(5, 0), GridMapData.Cell.DOOR_CLOSED)
		var knight := PlayerState.new(Vector2i(6, 0))
		var elite := Elite.new(Vector2i.ZERO, grid, knight, TelegraphBoard.new())
		var other := Elite.new(Vector2i(2, 0), grid, knight, TelegraphBoard.new())
		var bus := NoiseBus.new()
		bus.grid = grid
		bus.register_listener(elite)
		bus.register_listener(other)
		grid.door_broken.connect(bus.emit_noise.bind(CombatConfig.DOOR_BREAK_NOISE))
		var source := Vector2i(3, 0)
		if investigate:
			elite.on_noise(source, 10)
		else:
			elite.awake = true
		elite.take_turn(1)
		assert_true(other.awake)
		assert_eq(other.investigate_cell, Vector2i.RIGHT)
		assert_eq(elite.investigating, investigate)
		if investigate:
			assert_eq(elite.investigate_cell, source)
		elite.take_turn(2)
		assert_eq(elite.cell, Vector2i.RIGHT)
		assert_true(elite.awake)
		bus.clear()
		bus.grid = null


func test_noise_patrol_uses_nearest_reachable_center_and_replays_after_save() -> void:
	for enemy_type in [Elite, RangedUnit]:
		for blocked in [true, false]:
			var route: Array[Vector2i] = []
			for replay in 2:
				RngService.start_run(208)
				var grid := GridMapData.new(Vector2i(12, 5), GridMapData.Cell.FLOOR)
				for y in 5:
					grid.set_cell(Vector2i(9, y), GridMapData.Cell.WALL)
					if blocked:
						grid.set_cell(Vector2i(4, y), GridMapData.Cell.WALL)
				var knight := PlayerState.new(Vector2i(11, 2))
				var unit = enemy_type.new(Vector2i(0, 2), grid, knight, TelegraphBoard.new())
				var source := Vector2i(7, 2)
				var center := Vector2i(3, 2) if blocked else source
				unit.on_noise(source, 10)
				for turn in range(1, center.x + 9):
					var previous: Vector2i = unit.cell
					unit.take_turn(turn)
					assert_eq(unit.investigate_cell, center)
					assert_eq(unit.patrolling, turn >= center.x)
					assert_eq(NoiseBus.manhattan_distance(previous, unit.cell), 1)
					if turn == center.x:
						assert_eq(unit.cell, center)
					if unit.patrolling:
						assert_lte(NoiseBus.manhattan_distance(unit.cell, center), Elite.PATROL_RADIUS)
					if replay == 0:
						route.append(unit.cell)
					else:
						assert_eq(unit.cell, route[turn - 1])
						if turn == 1 or turn == center.x:
							var saved: Dictionary = unit.to_dict()
							unit = enemy_type.new(unit.cell, grid, knight, TelegraphBoard.new())
							unit.restore_state(saved, turn)


func test_stops_at_unreachable_or_occupied_noise() -> void:
	for occupied in [true, false]:
		var grid := GridMapData.new(Vector2i(5, 1), GridMapData.Cell.FLOOR)
		grid.set_cell(Vector2i(3, 0), GridMapData.Cell.WALL)
		var knight := PlayerState.new(Vector2i(4, 0))
		var elite := Elite.new(Vector2i.ZERO, grid, knight, TelegraphBoard.new())
		var turns := TurnManager.new()
		elite.register_with(turns)
		var peer := BasicDemon.new(Vector2i.RIGHT, grid, knight)
		if occupied:
			peer.register_with(turns)
		else:
			grid.set_cell(Vector2i.RIGHT, GridMapData.Cell.WALL)
		elite.on_noise(Vector2i.RIGHT if occupied else Vector2i(2, 0), 5)
		elite.take_turn(1)
		assert_eq(elite.cell, Vector2i.ZERO)
		assert_false(elite.investigating)
		assert_true(elite.awake)
		assert_true(elite.patrolling)
		elite.take_turn(2)
		assert_eq(elite.cell, Vector2i.ZERO)


func test_patrol_replays_within_radius_and_redirects_to_noise() -> void:
	var grid := GridMapData.new(Vector2i(10, 7), GridMapData.Cell.FLOOR)
	for y in 7:
		grid.set_cell(Vector2i(7, y), GridMapData.Cell.WALL)
	var knight := PlayerState.new(Vector2i(9, 3))
	var source := Vector2i(3, 3)
	var route: Array[Vector2i] = []
	for replay in 2:
		var elite := Elite.new(source, grid, knight, TelegraphBoard.new())
		elite.on_noise(source, 10)
		elite.take_turn(1)
		for i in 16:
			var previous := elite.cell
			elite.take_turn(i + 2)
			assert_true(elite.awake)
			assert_eq((elite.cell - previous).length_squared(), 1)
			var delta := elite.cell - source
			assert_lte(absi(delta.x) + absi(delta.y), 2)
			if replay == 0:
				route.append(elite.cell)
			else:
				assert_eq(elite.cell, route[i])
		elite.on_noise(Vector2i(6, elite.cell.y), 10)
		assert_false(elite.patrolling)
		assert_true(elite.investigating)
		var before := elite.cell
		elite.take_turn(18)
		assert_eq(elite.cell, before + Vector2i.RIGHT)
