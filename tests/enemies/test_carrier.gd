extends GutTest

var board: TelegraphBoard
var knight: PlayerState
var unit: Carrier


func before_each() -> void:
	var grid := GridMapData.new(Vector2i(9, 9), GridMapData.Cell.FLOOR)
	board = TelegraphBoard.new()
	knight = PlayerState.new(Vector2i(4, 5))
	unit = Carrier.new(Vector2i(4, 2), grid, knight, board)
	watch_signals(unit.attack)


func test_slow_pursuit_then_locked_burst() -> void:
	assert_eq(unit.hp, 4)
	unit.take_turn(1)
	assert_eq(unit.cell, Vector2i(4, 3))
	unit.take_turn(2)
	assert_eq(unit.cell, Vector2i(4, 3))
	# Move, then act (#240): the cadence step lands next to the knight and warns this turn.
	unit.take_turn(3)
	assert_eq(unit.cell, Vector2i(4, 4))
	assert_eq(board.active_cells().size(), 5)
	for offset in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		assert_has(board.active_cells(), unit.cell + offset)
	assert_signal_not_emitted(unit.attack, "hit_player")
	unit.take_turn(4)
	assert_signal_emitted_with_parameters(unit.attack, "hit_player", [2, unit.cell])
	assert_false(unit.is_alive())
	assert_true(board.active_cells().is_empty())


func test_dodge_still_kills_carrier() -> void:
	knight.cell = unit.cell + Vector2i.DOWN
	unit.take_turn(1)
	knight.cell += Vector2i.DOWN
	unit.take_turn(2)
	assert_signal_not_emitted(unit.attack, "hit_player")
	assert_false(unit.is_alive())


func test_shove_interrupts_and_kill_cancels() -> void:
	knight.cell = unit.cell + Vector2i.DOWN
	unit.take_turn(1)
	assert_true(unit.attack.is_active())
	unit.cell += Vector2i.UP
	unit.on_shoved()
	unit.take_turn(2)
	assert_true(board.active_cells().is_empty())
	assert_true(unit.is_alive())
	knight.cell = unit.cell + Vector2i.DOWN
	unit.take_turn(3)
	assert_true(unit.attack.is_active())
	unit.take_damage(unit.hp)
	unit.take_turn(4)
	assert_signal_not_emitted(unit.attack, "hit_player")
	assert_true(board.active_cells().is_empty())


func test_acid_hits_only_knight_for_three_ticks() -> void:
	var field := HazardField.new()
	field.add(AcidPool.new(unit.cell))
	var hits := []
	var hit := func(amount: int, _cell: Vector2i): hits.append(amount)
	for tick in 3:
		assert_true(field.is_dangerous(unit.cell))
		field.advance(PlayerState.new(unit.cell), [unit], hit)
	assert_false(field.is_dangerous(unit.cell))
	field.advance(PlayerState.new(unit.cell), [unit], hit)
	assert_eq(hits, [1, 1, 1])
	assert_eq(unit.hp, 4)


func test_carrier_added_last_outside_special_rooms() -> void:
	for depth in range(4, 11):
		for seed_value in range(10):
			var floor_data := FloorGenerator.generate(seed_value, depth)
			var roster := EnemySpawner.initial_roster(floor_data, seed_value, depth, knight, board)
			var again := EnemySpawner.initial_roster(floor_data, seed_value, depth, knight, board)
			var occupied := {}
			var count := 0
			for i in roster.size():
				var enemy := roster[i]
				assert_eq(enemy.cell, again[i].cell)
				assert_false(occupied.has(enemy.cell))
				occupied[enemy.cell] = true
				if enemy is Carrier:
					count += 1
					assert_eq(i, roster.size() - 1)
					assert_false(floor_data.rooms[0].has_point(enemy.cell))
					assert_false(floor_data.altar_room.has_point(enemy.cell))
					assert_false(floor_data.upgrade_table_room.has_point(enemy.cell))
					assert_false(BossSpawner.beacon_room(floor_data).has_point(enemy.cell))
			assert_eq(count, int(depth >= 5))
