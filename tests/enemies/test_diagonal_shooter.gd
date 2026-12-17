extends GutTest

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var board: TelegraphBoard
var unit: DiagonalShooter


func before_each() -> void:
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(5, 5))
	turns = TurnManager.new()
	board = TelegraphBoard.new()
	unit = DiagonalShooter.new(Vector2i(2, 2), grid, player, board)
	unit.register_with(turns)
	watch_signals(unit.attack)


func _diagonal_lane() -> Array[Vector2i]:
	var cells := board.cells_with_style(TelegraphBoard.Style.DIAGONAL)
	cells.sort()
	return cells


func test_fires_along_diagonal_up_to_five_steps() -> void:
	unit.take_turn(1)
	assert_eq(unit.cell, Vector2i(2, 2), "firing spends the turn without moving")
	assert_true(unit.attack.is_active())
	assert_eq(_diagonal_lane(), [
		Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 5), Vector2i(6, 6), Vector2i(7, 7)
	] as Array[Vector2i])
	assert_true(board.cells_with_style(TelegraphBoard.Style.DEFAULT).is_empty())


func test_out_of_range_diagonal_does_not_fire() -> void:
	unit.cell = Vector2i(0, 0)
	player.cell = Vector2i(6, 6)
	unit.awake = true
	unit.take_turn(1)
	assert_false(unit.attack.is_active())
	assert_ne(unit.cell, Vector2i(0, 0), "it moves instead")


func test_never_fires_along_rows_or_columns() -> void:
	for start in [Vector2i(5, 2), Vector2i(2, 5), Vector2i(5, 8), Vector2i(8, 5)]:
		unit.attack.cancel()
		unit.cell = start
		unit.awake = true
		unit.take_turn(1)
		assert_false(unit.attack.is_active(), "no straight shot from %s" % start)
		assert_ne(unit.cell, start, "it moves instead of firing from %s" % start)


func test_lane_telegraphs_one_turn_then_hits_once() -> void:
	unit.take_turn(1)
	assert_signal_not_emitted(unit.attack, "hit_player")
	unit.take_turn(2)
	assert_signal_emit_count(unit.attack, "hit_player", 1)
	assert_eq(get_signal_parameters(unit.attack, "hit_player")[0], 1)
	assert_true(board.active_cells().is_empty())
	assert_eq(unit.cell, Vector2i(2, 2))


func test_dodged_lane_misses() -> void:
	unit.take_turn(1)
	player.cell = Vector2i(5, 6)
	unit.take_turn(2)
	assert_signal_not_emitted(unit.attack, "hit_player")
	assert_false(unit.attack.is_active())


func test_wall_door_and_cover_stop_the_shot() -> void:
	for obstacle in ["wall", "door", "cover"]:
		var block := Vector2i(4, 4)
		grid.set_cell(block, GridMapData.Cell.DOOR_CLOSED if obstacle == "door" else GridMapData.Cell.WALL)
		if obstacle == "cover":
			grid.cover[block] = GridMapData.Cover.PILLAR
		assert_eq(unit.lane_from(Vector2i(2, 2), Vector2i(1, 1), []), [Vector2i(3, 3)] as Array[Vector2i])
		unit.cell = Vector2i(2, 2)
		unit.awake = true
		unit.take_turn(1)
		assert_false(unit.attack.is_active(), "%s blocks the shot" % obstacle)
		grid.set_cell(block, GridMapData.Cell.FLOOR)
		grid.cover.clear()


func test_first_enemy_stops_the_shot() -> void:
	var blocker := BasicDemon.new(Vector2i(4, 4), grid, player, turns)
	blocker.register_with(turns)
	unit.awake = true
	unit.take_turn(1)
	assert_false(unit.attack.is_active(), "an enemy between blocks the shot")
	blocker.cell = Vector2i(7, 7)
	unit.cell = Vector2i(2, 2)
	unit.take_turn(2)
	assert_true(unit.attack.is_active())
	assert_eq(_diagonal_lane(), [
		Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 5), Vector2i(6, 6)
	] as Array[Vector2i], "the lane ends before the enemy past the knight")


func test_enemy_stepping_into_the_lane_before_impact_blocks_the_shot() -> void:
	var blocker := BasicDemon.new(Vector2i(3, 4), grid, player, turns)
	blocker.register_with(turns)
	unit.take_turn(1)
	assert_true(unit.attack.is_active())
	blocker.cell = Vector2i(4, 4)
	unit.take_turn(2)
	assert_signal_not_emitted(unit.attack, "hit_player")
	assert_signal_emit_count(unit.attack, "resolved", 1)
	assert_false(unit.attack.is_active(), "the blocked shot still resolves and clears")


func test_door_closing_in_the_lane_before_impact_blocks_the_shot() -> void:
	unit.take_turn(1)
	grid.set_cell(Vector2i(4, 4), GridMapData.Cell.DOOR_CLOSED)
	unit.take_turn(2)
	assert_signal_not_emitted(unit.attack, "hit_player")
	assert_false(unit.attack.is_active())


func test_enemy_entering_the_lane_past_the_knight_does_not_save_it() -> void:
	var blocker := BasicDemon.new(Vector2i(9, 9), grid, player, turns)
	blocker.register_with(turns)
	unit.take_turn(1)
	blocker.cell = Vector2i(6, 6)
	unit.take_turn(2)
	assert_signal_emit_count(unit.attack, "hit_player", 1)


func test_regular_shot_still_hits_through_an_enemy_entering_its_lane() -> void:
	var ranged := RangedUnit.new(Vector2i(5, 2), grid, player, board)
	ranged.register_with(turns)
	ranged.awake = true
	watch_signals(ranged.attack)
	var blocker := BasicDemon.new(Vector2i(4, 3), grid, player, turns)
	blocker.register_with(turns)
	ranged.take_turn(1)
	assert_true(ranged.attack.is_active())
	blocker.cell = Vector2i(5, 3)
	ranged.take_turn(2)
	assert_signal_emit_count(ranged.attack, "hit_player", 1, "regular shots keep their old rules")


func test_shot_does_not_squeeze_between_two_solid_corners() -> void:
	grid.set_cell(Vector2i(3, 2), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(2, 3), GridMapData.Cell.WALL)
	assert_true(unit.lane_from(Vector2i(2, 2), Vector2i(1, 1), []).is_empty())
	grid.set_cell(Vector2i(3, 2), GridMapData.Cell.FLOOR)
	assert_eq(unit.lane_from(Vector2i(2, 2), Vector2i(1, 1), []).size(), 5, "one open side lets it pass")


func test_moves_onto_a_diagonal_off_the_knights_row_and_column() -> void:
	unit.cell = Vector2i(5, 1)
	unit.awake = true
	var fired := false
	for t in range(1, 8):
		unit.take_turn(t)
		if unit.attack.is_active():
			fired = true
			break
		assert_true(unit.cell.x != player.cell.x and unit.cell.y != player.cell.y,
				"turn %d: stays off the knight's row and column, at %s" % [t, unit.cell])
	assert_true(fired)
	var delta := player.cell - unit.cell
	assert_eq(absi(delta.x), absi(delta.y))
	assert_true(absi(delta.x) >= DiagonalShooter.PREFERRED_MIN_STEPS)


func test_same_start_replays_the_same_moves() -> void:
	var traces := []
	for replay in 2:
		var arena := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
		arena.set_cell(Vector2i(4, 3), GridMapData.Cell.WALL)
		var knight := PlayerState.new(Vector2i(5, 5))
		var shooter := DiagonalShooter.new(Vector2i(5, 0), arena, knight, TelegraphBoard.new())
		shooter.awake = true
		var trace := []
		for t in range(1, 6):
			shooter.take_turn(t)
			trace.append([shooter.cell, shooter.attack.is_active()])
		traces.append(trace)
	assert_eq(traces[0], traces[1])


func test_seeded_spawn_is_deterministic_and_starts_on_floor_six() -> void:
	var data := FloorGenerator.generate(42, 6)
	var knight := PlayerState.new(data.start_cell)
	var first := DiagonalShooter.spawn(data, 42, 6, knight, board, [])
	var second := DiagonalShooter.spawn(data, 42, 6, knight, board, [])
	assert_not_null(first)
	assert_eq(first.cell, second.cell)
	assert_true(data.grid.is_walkable(first.cell))
	var taken: Array[Vector2i] = [first.cell]
	assert_ne(DiagonalShooter.spawn(data, 42, 6, knight, board, taken).cell, first.cell)
	var early := FloorGenerator.generate(42, 5)
	assert_null(DiagonalShooter.spawn(early, 42, 5, PlayerState.new(early.start_cell), board, []))


func test_mid_floor_save_restores_warning_and_patrol_state() -> void:
	unit.take_turn(1)
	var row := unit.to_dict()
	assert_eq(row.kind, "diagonal")
	var copy_board := TelegraphBoard.new()
	var copy := DiagonalShooter.new(unit.cell, grid, player, copy_board)
	copy.restore_state(row, 1)
	assert_eq(copy.to_dict(), row)
	assert_eq(copy_board.cells_with_style(TelegraphBoard.Style.DIAGONAL).size(), 5,
			"the restored lane is still violet")
	watch_signals(copy.attack)
	copy.take_turn(2)
	assert_signal_emit_count(copy.attack, "hit_player", 1)
	# Investigation and patrol survive a save too.
	var hidden := DiagonalShooter.new(Vector2i(1, 1), grid, player, TelegraphBoard.new())
	hidden.on_noise(Vector2i(1, 4), 2)
	var restored := DiagonalShooter.new(Vector2i(1, 1), grid, player, TelegraphBoard.new())
	restored.restore_state(hidden.to_dict(), 1)
	assert_true(restored.investigating)
	assert_eq(restored.investigate_cell, Vector2i(1, 4))


func test_snapshot_accepts_diagonal_rows_only_from_floor_six() -> void:
	var terrain := FloorGenerator.generate(42, 6)
	var shooter := DiagonalShooter.spawn(terrain, 42, 6, PlayerState.new(terrain.start_cell), board, [])
	var row := shooter.to_dict()
	row.tier = RewardConfig.Tier.NORMAL
	row.group = -1
	var data := {
		"enemies": [row], "floor_index": 6, "turn": 1,
		"boss_defeated": false, "miniboss_defeated": true,
	}
	assert_true(RunSnapshot._valid_roster(data, terrain, terrain.start_cell, false))
	data.floor_index = 5
	assert_false(RunSnapshot._valid_roster(data, terrain, terrain.start_cell, false))


func test_regular_ranged_unit_is_unchanged() -> void:
	var ranged := RangedUnit.new(Vector2i(2, 2), grid, player, board)
	ranged.register_with(turns)
	ranged.awake = true
	ranged.take_turn(1)
	assert_false(ranged.attack.is_active(), "the regular shooter never fires diagonally")
	ranged.cell = Vector2i(5, 2)
	ranged.take_turn(2)
	assert_true(ranged.attack.is_active())
	assert_eq(board.cells_with_style(TelegraphBoard.Style.DEFAULT).size(), 5)
	assert_true(board.cells_with_style(TelegraphBoard.Style.DIAGONAL).is_empty())
	assert_eq(ranged.to_dict().kind, "ranged")
	assert_eq(ranged.hp, CombatConfig.RANGED_UNIT_HP)
