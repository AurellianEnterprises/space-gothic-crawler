extends GutTest
## Move, then act (#240): enemies may step 1 tile and then attack or start their
## warning in the same turn, without ever moving more than 1 tile.

var grid: GridMapData
var board: TelegraphBoard
var knight: PlayerState


func before_each() -> void:
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	board = TelegraphBoard.new()
	knight = PlayerState.new(Vector2i(4, 4))


func test_elite_chases_next_to_knight_and_warns_same_turn_then_hits() -> void:
	var elite := Elite.new(Vector2i(4, 2), grid, knight, board)
	elite.awake = true
	watch_signals(elite.attack)
	elite.take_turn(1)
	assert_eq(elite.cell, Vector2i(4, 3))
	assert_true(elite.attack.is_active())
	assert_eq(board.active_cells().size(), 1)
	assert_has(board.active_cells(), knight.cell)
	assert_signal_not_emitted(elite.attack, "hit_player")
	elite.take_turn(2)
	assert_eq(elite.cell, Vector2i(4, 3), "never moves on a resolve turn")
	assert_signal_emit_count(elite.attack, "hit_player", 1)


func test_diagonal_shooter_steps_onto_a_diagonal_and_warns_then_fires_next_turn() -> void:
	knight.cell = Vector2i(6, 6)
	var shooter := DiagonalShooter.new(Vector2i(2, 3), grid, knight, board)
	shooter.awake = true
	watch_signals(shooter.attack)
	shooter.take_turn(1)
	assert_eq(NoiseBus.manhattan_distance(shooter.cell, Vector2i(2, 3)), 1)
	assert_true(shooter.attack.is_active())
	assert_has(board.active_cells(), knight.cell)
	assert_signal_not_emitted(shooter.attack, "hit_player")
	var cell_after_step := shooter.cell
	shooter.take_turn(2)
	assert_eq(shooter.cell, cell_after_step)
	assert_signal_emit_count(shooter.attack, "hit_player", 1)


func test_diagonal_shooter_retreat_step_waits_a_turn_before_warning() -> void:
	# Only (4,4), (3,4) and (3,3) are open, so there are no firing cells and the
	# shooter falls back to backing off from the too-close knight onto a diagonal.
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.WALL)
	for open_cell: Vector2i in [Vector2i(4, 4), Vector2i(3, 4), Vector2i(3, 3)]:
		grid.set_cell(open_cell, GridMapData.Cell.FLOOR)
	var shooter := DiagonalShooter.new(Vector2i(3, 4), grid, knight, board)
	shooter.awake = true
	shooter.take_turn(1)
	assert_eq(shooter.cell, Vector2i(3, 3), "backs off onto the diagonal")
	assert_false(shooter.attack.is_active(), "a retreat step gets no follow-up warning")
	shooter.take_turn(2)
	assert_eq(shooter.cell, Vector2i(3, 3))
	assert_true(shooter.attack.is_active(), "warns on its next turn")
	assert_has(board.active_cells(), knight.cell)


func test_grenadier_on_cooldown_or_retreating_never_throws_after_moving() -> void:
	knight.cell = Vector2i(5, 8)
	var cooling := Grenadier.new(Vector2i(5, 2), grid, knight, board, Grenadier.Type.FIRE)
	cooling.awake = true
	cooling.cooldown = 2
	cooling.take_turn(1)
	assert_false(cooling.attack.is_active())
	assert_eq(cooling.cooldown, 1)

	var adjacent := Grenadier.new(Vector2i(5, 7), grid, knight, board, Grenadier.Type.FIRE)
	adjacent.awake = true
	adjacent.take_turn(1)
	assert_ne(adjacent.cell, Vector2i(5, 7), "retreats")
	assert_gt(NoiseBus.manhattan_distance(adjacent.cell, knight.cell), 1)
	assert_false(adjacent.attack.is_active(), "a retreat step never throws")


func test_slow_swipe_keeps_its_cadence_but_swings_after_a_move() -> void:
	knight.cell = Vector2i(4, 5)
	var swipe := SlowSwipe.new(Vector2i(4, 2), grid, knight)
	swipe.awake = true
	watch_signals(swipe)
	swipe.take_turn(1)
	assert_eq(swipe.cell, Vector2i(4, 3))
	assert_signal_emit_count(swipe, "attacked_player", 1)

	# Out of the swing on an off-cadence turn: it neither moves nor swings.
	knight.cell = Vector2i(4, 7)
	swipe.take_turn(2)
	assert_eq(swipe.cell, Vector2i(4, 3))
	assert_signal_emit_count(swipe, "attacked_player", 1)

	# Next allowed move brings the knight (out of reach from (4, 3)) into the swing again.
	knight.cell = Vector2i(4, 6)
	assert_eq(swipe.swing_for(knight.cell), SlowSwipe.Swing.NONE)
	swipe.take_turn(3)
	assert_eq(swipe.cell, Vector2i(4, 4))
	assert_signal_emit_count(swipe, "attacked_player", 2)


func test_miniboss_moves_every_other_turn_and_warns_after_a_move() -> void:
	knight.cell = Vector2i(2, 4)
	var warden := Miniboss.new(Vector2i(2, 2), grid, knight, board, Rect2i(0, 0, 9, 9))
	warden.take_turn(1)
	assert_eq(warden.cell, Vector2i(2, 3))
	assert_true(warden.attack.is_active(), "steps into reach and warns the same turn")
	warden.take_turn(2)
	assert_false(warden.attack.is_active())
	assert_eq(warden.cell, Vector2i(2, 3), "never moves on a resolve turn")

	# A flanking knight still costs it a turn to face, with no warning.
	knight.cell = Vector2i(3, 3)
	warden.take_turn(3)
	assert_eq(warden.facing, Facing.Dir.EAST)
	assert_false(warden.attack.is_active())
	assert_eq(warden.cell, Vector2i(2, 3))

	# Cadence: after a move on turn 4, it may not move again on turn 5.
	board = TelegraphBoard.new()
	knight.cell = Vector2i(7, 3)
	var slow := Miniboss.new(Vector2i(2, 6), grid, knight, board, Rect2i(0, 0, 9, 9))
	slow.awake = true
	slow.facing = Facing.Dir.NORTH
	slow.take_turn(4)
	var after_first := slow.cell
	assert_ne(after_first, Vector2i(2, 6))
	slow.take_turn(5)
	assert_eq(slow.cell, after_first)
