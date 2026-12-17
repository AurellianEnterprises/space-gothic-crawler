extends GutTest

const CENTER := Vector2i(5, 5)
var grid: GridMapData
var knight: PlayerState
var enemy: SlowSwipe


func before_each() -> void:
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	knight = PlayerState.new(CENTER + Vector2i.DOWN)
	enemy = SlowSwipe.new(CENTER, grid, knight)
	watch_signals(enemy)


func test_both_rows_hit_immediately() -> void:
	var hits := 0
	for depth in [1, 2]:
		for x in range(-1, 2):
			knight.cell = CENTER + Vector2i(x, depth)
			assert_eq(enemy.swing_for(knight.cell), SlowSwipe.Swing.CLOSE if depth == 1 else SlowSwipe.Swing.LONG)
			hits += 1
			enemy.take_turn(hits)
			assert_signal_emit_count(enemy, "attacked_player", hits)
			assert_signal_emitted_with_parameters(enemy, "attacked_player", [enemy, 1, CENTER, Facing.Dir.NORTH])


func test_turn_instead_of_hit_or_step() -> void:
	for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		enemy.facing = Facing.Dir.SOUTH
		knight.cell = CENTER + offset
		enemy.take_turn(1)
		assert_eq(Facing.offset(enemy.facing), offset)
		assert_eq(enemy.cell, CENTER)
	assert_signal_not_emitted(enemy, "attacked_player")


func test_shove_follow_up() -> void:
	assert_true(ShoveAbility.new().use(grid, knight, [enemy]))
	assert_eq(enemy.cell, knight.cell + Vector2i.UP * 2)
	enemy.take_turn(1)
	assert_signal_emit_count(enemy, "attacked_player", 1)


func test_ally_in_front_does_not_block_far_hit() -> void:
	var turns := TurnManager.new()
	var ally := BasicDemon.new(knight.cell, grid, knight)
	ally.register_with(turns)
	enemy.register_with(turns)
	knight.cell += Vector2i.DOWN
	enemy.take_turn(1)
	assert_signal_emit_count(enemy, "attacked_player", 1)


func test_terrain_blocks_far_row() -> void:
	knight.cell += Vector2i.DOWN
	enemy.awake = true
	for obstacle in [GridMapData.Cell.DOOR_CLOSED, GridMapData.Cell.WALL]:
		grid.set_cell(CENTER + Vector2i.DOWN, obstacle)
		enemy.take_turn(1)
		assert_signal_not_emitted(enemy, "attacked_player")


func test_move_cadence() -> void:
	knight.cell = CENTER + Vector2i.DOWN * 5
	for turn in [1, 2, 3]:
		enemy.take_turn(turn)
		assert_eq(enemy.cell, CENTER + Vector2i.DOWN * (2 if turn == 3 else 1))


func test_resistance_is_local() -> void:
	assert_eq(enemy.hp, 8)
	assert_eq(enemy.take_damage(4), 3)
	assert_eq(enemy.take_damage(1), 1)
	assert_eq(enemy.take_damage(0), 0)
	assert_eq(BasicDemon.new(CENTER, grid, knight, null, 8).take_damage(4), 4)


func test_seeded_roster() -> void:
	for depth in [5, 6, 10]:
		var data := FloorGenerator.generate(42, depth)
		var cells := []
		for replay in 2:
			for actor in EnemySpawner.initial_roster(data, 42, depth, knight, TelegraphBoard.new()):
				if actor is SlowSwipe:
					cells.append(actor.cell)
		assert_eq(cells.size(), 0 if depth == 5 else 2)
		if cells.size() == 2:
			assert_eq(cells[0], cells[1])
