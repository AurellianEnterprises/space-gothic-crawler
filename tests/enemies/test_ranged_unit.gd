extends GutTest

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var board: TelegraphBoard
var unit: RangedUnit


func before_each() -> void:
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(5, 5))
	turns = TurnManager.new()
	board = TelegraphBoard.new()
	unit = RangedUnit.new(Vector2i(5, 2), grid, player, board)
	unit.register_with(turns)
	watch_signals(unit.attack)


func test_locked_lane_extends_past_knight_and_resolves_once() -> void:
	unit.take_turn(1)
	assert_eq(unit.cell, Vector2i(5, 2))
	assert_eq(unit.facing, Facing.Dir.SOUTH)
	assert_eq(board.active_cells(), [
		Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 6), Vector2i(5, 7)
	] as Array[Vector2i])
	assert_signal_not_emitted(unit.attack, "hit_player")
	player.cell.y += 1
	unit.take_turn(2)
	assert_signal_emit_count(unit.attack, "hit_player", 1)
	assert_eq(get_signal_parameters(unit.attack, "hit_player"), [1, Vector2i(5, 5)])
	assert_true(board.active_cells().is_empty())
	assert_eq(unit.cell, Vector2i(5, 2))
	unit.take_turn(3)
	player.cell.x += 1
	unit.take_turn(4)
	assert_signal_emit_count(unit.attack, "hit_player", 1)
	assert_eq(unit.cell, Vector2i(5, 2))
	assert_false(unit.attack.is_active())


func test_cover_prevents_wake_and_aim_and_truncates_lane() -> void:
	for obstacle in [GridMapData.Cell.WALL, GridMapData.Cell.DOOR_CLOSED]:
		grid.set_cell(Vector2i(5, 4), obstacle)
		unit.take_turn(1)
		assert_false(unit.awake)
		assert_eq(unit.cell, Vector2i(5, 2))
		assert_false(unit.attack.is_active())
		unit.awake = true
		unit.take_turn(2)
		assert_false(unit.attack.is_active())
		unit.cell = Vector2i(5, 2)
		unit.awake = false
	grid.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_OPEN)
	grid.set_cell(Vector2i(5, 6), GridMapData.Cell.WALL)
	unit.take_turn(3)
	assert_true(unit.awake)
	assert_eq(board.active_cells().back(), player.cell)


func test_approach_retreat_and_hold_at_minimum_distance() -> void:
	unit.cell = Vector2i(5, 1)
	player.cell = Vector2i(5, 7)
	unit.take_turn(1)
	assert_eq(unit.cell, Vector2i(5, 2))
	assert_true(unit.attack.is_active(), "a step into a clear lane warns in the same turn (#240)")
	assert_eq(board.active_cells().back(), Vector2i(5, 7))
	player.cell = Vector2i(6, 4)
	unit.take_turn(2)
	assert_eq(unit.cell, Vector2i(5, 2))
	player.cell = Vector2i(6, 3)
	unit.take_turn(3)
	assert_eq(unit.cell, Vector2i(5, 1), "north wins retreat tie")
	assert_false(unit.attack.is_active())
	unit.cell = Vector2i(5, 2)
	grid.set_cell(Vector2i(5, 1), GridMapData.Cell.DOOR_CLOSED)
	var blocker := BasicDemon.new(Vector2i(4, 2), grid, player, turns)
	blocker.register_with(turns)
	unit.take_turn(4)
	assert_eq(unit.cell, Vector2i(5, 2), "cornered")
	blocker.take_damage(99)
	unit.take_turn(5)
	assert_eq(unit.cell, Vector2i(4, 2))


func test_shortest_path_avoids_actors_and_walls() -> void:
	unit.awake = true
	unit.cell = Vector2i(2, 2)
	var blocker := BasicDemon.new(Vector2i(3, 2), grid, player, turns)
	blocker.register_with(turns)
	grid.set_cell(Vector2i(2, 4), GridMapData.Cell.WALL)
	unit.take_turn(1)
	assert_eq(unit.cell, Vector2i(2, 3))
	unit.take_turn(2)
	assert_eq(unit.cell, Vector2i(3, 3))
	assert_false(unit.attack.is_active())


func test_melee_kill_cancels_adjacent_warning() -> void:
	unit.cell = Vector2i(5, 4)
	assert_eq(unit.hp, 2)
	turns.submit_action(TurnAction.wait())
	assert_true(unit.attack.is_active())
	var attacks := PlayerAttacks.new(grid, player, turns, [unit])
	assert_true(attacks.try_melee())
	assert_false(unit.is_alive())
	assert_false(turns.get_actors().has(unit))
	assert_false(unit.blocks_cell(unit.cell))
	assert_true(board.active_cells().is_empty())
	assert_signal_not_emitted(unit.attack, "hit_player")


func test_seeded_spawn_replays_approach_and_warning() -> void:
	var data := FloorGenerator.generate(42, 3)
	var traces := []
	for replay in 2:
		var taken := _earlier_spawns(data, 42, 3)
		var start := RangedUnitSpawner.choose_spawn_cells(data, 42, 3, taken)[0]
		# Use an open lane around the seeded spawn to guarantee an active encounter.
		var arena := GridMapData.new(start + Vector2i(8, 2), GridMapData.Cell.FLOOR)
		var knight := PlayerState.new(start + Vector2i.RIGHT * 6)
		var warnings := TelegraphBoard.new()
		var enemy := RangedUnit.new(start, arena, knight, warnings)
		var trace := []
		# Turn 1 steps into range and warns in the same turn (#240); turn 2 fires.
		for turn in range(1, 3):
			enemy.take_turn(turn)
			trace.append([enemy.cell, warnings.active_cells()])
		assert_eq(enemy.cell, start + Vector2i.RIGHT)
		assert_eq(trace[0][1].size(), 5)
		assert_true(warnings.active_cells().is_empty())
		traces.append(trace)
	assert_eq(traces[0], traces[1])


func _earlier_spawns(data: FloorData, seed_value: int, depth: int) -> Array[Vector2i]:
	var cells := EnemySpawner.choose_spawn_cells(data, seed_value, depth)
	for group in SwarmSpawner.choose_spawn_groups(data, seed_value, depth, cells):
		cells.append_array(group)
	return cells


func test_floor_ramp_replay_and_spawn_exclusions() -> void:
	var counts := [0, 1, 1, 1, 2, 2, 2, 3, 3, 3]
	for seed_value in [1, 42, 1337]:
		for depth in range(1, 11):
			var data := FloorGenerator.generate(seed_value, depth)
			var taken := _earlier_spawns(data, seed_value, depth)
			var cells := RangedUnitSpawner.choose_spawn_cells(data, seed_value, depth, taken)
			assert_eq(cells.size(), counts[depth - 1])
			assert_eq(cells, RangedUnitSpawner.choose_spawn_cells(data, seed_value, depth, taken))
			assert_eq(taken, _earlier_spawns(data, seed_value, depth))
			for cell in cells:
				assert_false(taken.has(cell))
				taken.append(cell)
				assert_true(data.grid.is_walkable(cell))
				assert_false(data.rooms[0].has_point(cell))
				assert_true(data.rooms.any(func(room: Rect2i): return room.has_point(cell)))
				assert_false(cell in [data.start_cell, data.elevator_cell,
					data.altar_room.get_center(), data.upgrade_table_room.get_center()])


# Walls on all eight neighbours hide the knight from every line of sight.
func _hide_knight() -> void:
	for x in range(-1, 2):
		for y in range(-1, 2):
			if x != 0 or y != 0:
				grid.set_cell(player.cell + Vector2i(x, y), GridMapData.Cell.WALL)


func test_heard_noise_wakes_and_walks_to_source_then_patrols() -> void:
	_hide_knight()
	var bus := NoiseBus.new()
	bus.grid = grid
	bus.register_listener(unit)
	var source := Vector2i(1, 2)
	assert_eq(bus.emit_noise(source, 2), [unit])
	assert_true(unit.awake)
	assert_true(unit.investigating)
	for turn in range(1, 5):
		unit.take_turn(turn)
		assert_eq(unit.cell, Vector2i(5 - turn, 2))
		assert_eq(unit.facing, Facing.Dir.WEST)
	assert_false(unit.investigating)
	assert_true(unit.awake)
	assert_true(unit.patrolling)
	unit.take_turn(5)
	assert_ne(unit.cell, source)
	assert_lte(NoiseBus.manhattan_distance(unit.cell, source), Elite.PATROL_RADIUS)
	assert_true(unit.patrolling)


func test_hears_two_cells_beyond_loudness_after_door_reduction() -> void:
	_hide_knight()
	var bus := NoiseBus.new()
	bus.grid = grid
	bus.register_listener(unit)
	var swarm := SwarmUnit.new(Vector2i(5, 1), grid, player)
	swarm.awake = false # Isolate the wake hook.
	bus.register_listener(swarm)
	# Both listeners are 4 cells from the source in open space.
	var source := Vector2i(1, 2)
	var swarm_source := Vector2i(1, 1)
	assert_eq(bus.emit_noise(source, 1), [])
	assert_eq(bus.emit_noise(swarm_source, 2), [])
	assert_false(swarm.awake)
	assert_eq(bus.emit_noise(source, 2), [unit])
	unit.investigating = false
	unit.awake = false
	grid.set_cell(Vector2i(3, 2), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(bus.emit_noise(source, 3), [])
	assert_eq(bus.emit_noise(source, 4), [unit])
	assert_eq(unit.investigate_cell, source)


func test_seeing_knight_cancels_investigation_and_aims() -> void:
	unit.on_noise(Vector2i(0, 0), 5)
	assert_true(unit.investigating)
	unit.take_turn(1)
	assert_false(unit.investigating)
	assert_true(unit.awake)
	assert_eq(unit.cell, Vector2i(5, 2))
	assert_true(unit.attack.is_active())


func test_investigation_round_trips_through_dict() -> void:
	_hide_knight()
	unit.on_noise(Vector2i(1, 2), 2)
	unit.take_turn(1)
	var copy := RangedUnit.new(unit.cell, grid, player, TelegraphBoard.new())
	copy.restore_state(unit.to_dict(), 1)
	assert_true(copy.investigating)
	assert_eq(copy.investigate_cell, Vector2i(1, 2))
	assert_eq(copy.to_dict(), unit.to_dict())
	unit.take_turn(2)
	copy.take_turn(2)
	assert_eq(copy.cell, unit.cell)
	# Rows saved before investigation or patrol existed restore cleanly.
	var pre_patrol := unit.to_dict()
	pre_patrol.erase("patrolling")
	copy.restore_state(pre_patrol, 2)
	assert_true(copy.investigating)
	assert_false(copy.patrolling)
	var old_row := unit.to_dict()
	old_row.erase("investigate")
	old_row.erase("patrolling")
	copy.restore_state(old_row, 2)
	assert_false(copy.investigating)
	assert_false(copy.patrolling)


func test_noise_heard_mid_telegraph_with_knight_visible_is_cancelled() -> void:
	unit.take_turn(1)
	assert_true(unit.attack.is_active())
	unit.on_noise(Vector2i(0, 0), 5)
	assert_true(unit.investigating)
	unit.take_turn(2)
	assert_signal_emit_count(unit.attack, "hit_player", 1)
	assert_false(unit.attack.is_active())
	assert_false(unit.investigating)
	# Hidden next turn, it must not walk off toward the stale noise.
	_hide_knight()
	unit.take_turn(3)
	assert_false(unit.investigating)
	assert_ne(unit.cell, Vector2i(4, 2))


func test_own_door_break_noise_does_not_replace_investigation() -> void:
	_hide_knight()
	for y in range(grid.size.y):
		grid.set_cell(Vector2i(4, y), GridMapData.Cell.WALL)
	var door := Vector2i(4, 2)
	grid.set_cell(door, GridMapData.Cell.DOOR_CLOSED)
	var bus := NoiseBus.new()
	bus.grid = grid
	bus.register_listener(unit)
	var other := RangedUnit.new(Vector2i(6, 2), grid, player, TelegraphBoard.new())
	bus.register_listener(other)
	grid.door_broken.connect(func(c: Vector2i) -> void:
		bus.emit_noise(c, CombatConfig.DOOR_BREAK_NOISE))
	var source := Vector2i(1, 2)
	unit.on_noise(source, 2)
	unit.take_turn(1)
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_BROKEN)
	assert_eq(unit.cell, Vector2i(5, 2))
	assert_true(unit.investigating)
	assert_eq(unit.investigate_cell, source)
	# Other listeners still hear the break.
	assert_true(other.investigating)
	assert_eq(other.investigate_cell, door)
	for turn in range(2, 6):
		unit.take_turn(turn)
	assert_eq(unit.cell, source)
	assert_false(unit.investigating)


func test_own_door_break_while_chasing_keeps_pursuit() -> void:
	# Knight is out of sight behind a door; the awake unit breaks through.
	for x in range(grid.size.x):
		grid.set_cell(Vector2i(x, 3), GridMapData.Cell.WALL)
	var door := Vector2i(5, 3)
	grid.set_cell(door, GridMapData.Cell.DOOR_CLOSED)
	var bus := NoiseBus.new()
	bus.grid = grid
	bus.register_listener(unit)
	grid.door_broken.connect(func(c: Vector2i) -> void:
		bus.emit_noise(c, CombatConfig.DOOR_BREAK_NOISE))
	unit.awake = true
	unit.take_turn(1)
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_BROKEN)
	assert_false(unit.investigating)
	assert_true(unit.awake)


func test_patrol_replays_within_radius_and_redirects_to_noise() -> void:
	_hide_knight()
	var source := Vector2i(3, 2)
	var route: Array[Vector2i] = []
	for replay in 2:
		var enemy := RangedUnit.new(source, grid, player, TelegraphBoard.new())
		enemy.on_noise(source, 10)
		enemy.take_turn(1)
		assert_true(enemy.awake)
		assert_false(enemy.investigating)
		assert_true(enemy.patrolling)
		for i in 16:
			var previous := enemy.cell
			enemy.take_turn(i + 2)
			assert_true(enemy.awake)
			assert_true(enemy.patrolling)
			assert_eq((enemy.cell - previous).length_squared(), 1)
			assert_lte(NoiseBus.manhattan_distance(enemy.cell, source), Elite.PATROL_RADIUS)
			if replay == 0:
				route.append(enemy.cell)
			else:
				assert_eq(enemy.cell, route[i])
		enemy.on_noise(Vector2i(9, enemy.cell.y), 10)
		assert_false(enemy.patrolling)
		assert_true(enemy.investigating)
		var before := enemy.cell
		enemy.take_turn(18)
		assert_eq(enemy.cell, before + Vector2i.RIGHT)


func test_seeing_knight_ends_patrol_and_starts_ranged_attack() -> void:
	_hide_knight()
	unit.on_noise(unit.cell, 10)
	unit.take_turn(1)
	assert_true(unit.patrolling)
	unit.take_turn(2)
	assert_true(unit.patrolling)
	assert_ne(unit.cell, Vector2i(5, 2))
	# Reveal the knight in an open cardinal lane from the patrolling unit.
	for x in range(grid.size.x):
		for y in range(grid.size.y):
			grid.set_cell(Vector2i(x, y), GridMapData.Cell.FLOOR)
	player.cell = unit.cell + Vector2i.RIGHT * 3
	unit.take_turn(3)
	assert_false(unit.patrolling)
	assert_true(unit.awake)
	assert_true(unit.attack.is_active())
	assert_has(board.active_cells(), player.cell)


func test_patrol_avoids_occupied_cell_and_ignores_own_door_break_noise() -> void:
	_hide_knight()
	var source := Vector2i(2, 2)
	unit.cell = source
	unit.facing = Facing.Dir.EAST
	var blocker := BasicDemon.new(Vector2i(3, 2), grid, player, turns)
	blocker.register_with(turns)
	grid.set_cell(Vector2i(2, 3), GridMapData.Cell.DOOR_CLOSED)
	var bus := NoiseBus.new()
	bus.grid = grid
	bus.register_listener(unit)
	grid.door_broken.connect(func(c: Vector2i) -> void:
		bus.emit_noise(c, CombatConfig.DOOR_BREAK_NOISE))
	unit.on_noise(source, 10)
	unit.take_turn(1)
	assert_true(unit.patrolling)
	# Front (east) is occupied, so right (south) breaks the closed door without exiting patrol.
	unit.take_turn(2)
	assert_eq(grid.get_cell(Vector2i(2, 3)), GridMapData.Cell.DOOR_BROKEN)
	assert_eq(unit.cell, source)
	assert_true(unit.patrolling)
	assert_eq(unit.investigate_cell, source)
	unit.take_turn(3)
	assert_eq(unit.cell, Vector2i(2, 3))
	assert_true(unit.patrolling)
