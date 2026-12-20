extends GutTest

const N := Facing.Dir.NORTH
const E := Facing.Dir.EAST
const S := Facing.Dir.SOUTH
const W := Facing.Dir.WEST

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var movement: PlayerMovement


func before_each() -> void:
	grid = GridMapData.new(Vector2i(9, 9), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(4, 4))
	turns = TurnManager.new()
	movement = PlayerMovement.new(grid, player, turns)


func _make_demon(start_cell: Vector2i, awake: bool = false) -> BasicDemon:
	var demon := BasicDemon.new(start_cell, grid, player, turns)
	demon.awake = awake
	demon.register_with(turns)
	return demon


func test_basic_demon_is_damageable_with_configured_hp_and_dies_at_zero() -> void:
	var demon := _make_demon(Vector2i(6, 4), true)
	assert_true(demon is DamageableEntity)
	assert_eq(demon.max_hp, CombatConfig.BASIC_DEMON_HP)
	assert_eq(demon.hp, 4)
	assert_true(demon.is_alive())
	assert_true(turns.get_actors().has(demon))

	watch_signals(demon)
	assert_eq(demon.take_damage(1), 1)
	assert_eq(demon.hp, 3)
	assert_true(demon.is_alive())
	assert_eq(demon.take_damage(3), 3)
	assert_eq(demon.hp, 0)
	assert_false(demon.is_alive())
	assert_signal_emitted(demon, "died")
	assert_false(turns.get_actors().has(demon))
	assert_false(demon.blocks_cell(Vector2i(6, 4)))

	# Dead demon does nothing even if take_turn is called directly.
	var prev_cell := demon.cell
	demon.take_turn(99)
	assert_eq(demon.cell, prev_cell)


func test_player_attacks_kills_basic_demon() -> void:
	var demon := _make_demon(Vector2i(4, 3), true)
	var attacks := PlayerAttacks.new(grid, player, turns, [demon])
	watch_signals(demon)

	# Melee deals 4 damage before TurnManager runs actors, so the killed demon never attacks.
	assert_true(attacks.try_melee())
	assert_false(demon.is_alive())
	assert_false(turns.get_actors().has(demon))
	assert_signal_not_emitted(demon, "attacked_player")


func test_sleeping_demon_stays_put_behind_wall_or_closed_door_and_wakes_on_los() -> void:
	# Wall between player (4, 4) and demon (7, 4).
	grid.set_cell(Vector2i(5, 4), GridMapData.Cell.WALL)
	var demon := _make_demon(Vector2i(7, 4), false)
	assert_false(demon.awake)

	for _i in 6:
		turns.submit_action(TurnAction.wait())
	assert_false(demon.awake)
	assert_eq(demon.cell, Vector2i(7, 4))

	# Closed door also blocks sight.
	grid.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_CLOSED)
	turns.submit_action(TurnAction.wait())
	assert_false(demon.awake)
	assert_eq(demon.cell, Vector2i(7, 4))

	# Opening the door restores line of sight: demon wakes and steps closer.
	grid.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_OPEN)
	turns.submit_action(TurnAction.wait())
	assert_true(demon.awake)
	assert_eq(demon.cell, Vector2i(6, 4))

	# Once awake, closing the door does not put it back to sleep.
	grid.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_CLOSED)
	turns.submit_action(TurnAction.wait())
	assert_true(demon.awake)


func test_bresenham_diagonal_line_of_sight() -> void:
	# Clear diagonal from (1, 1) to (4, 4).
	assert_true(BasicDemon.has_line_of_sight(grid, Vector2i(1, 1), Vector2i(4, 4)))
	grid.set_cell(Vector2i(2, 2), GridMapData.Cell.WALL)
	assert_false(BasicDemon.has_line_of_sight(grid, Vector2i(1, 1), Vector2i(4, 4)))
	grid.set_cell(Vector2i(2, 2), GridMapData.Cell.DOOR_CLOSED)
	assert_false(BasicDemon.has_line_of_sight(grid, Vector2i(1, 1), Vector2i(4, 4)))
	grid.set_cell(Vector2i(2, 2), GridMapData.Cell.DOOR_OPEN)
	assert_true(BasicDemon.has_line_of_sight(grid, Vector2i(1, 1), Vector2i(4, 4)))

	# Demon wakes via diagonal sight on its turn.
	var demon := _make_demon(Vector2i(1, 1), false)
	turns.submit_action(TurnAction.wait())
	assert_true(demon.awake)
	assert_ne(demon.cell, Vector2i(1, 1))


func test_awake_demon_moves_next_to_knight_and_attacks_in_same_turn() -> void:
	var demon := _make_demon(Vector2i(6, 4), true)
	watch_signals(demon)

	# Turn 1: 2 cells away -> steps to (5, 4) and hits in the same turn (#240).
	turns.submit_action(TurnAction.wait())
	assert_eq(demon.cell, Vector2i(5, 4))
	assert_eq(demon.facing, W)
	assert_signal_emit_count(demon, "moved", 1)
	assert_signal_emit_count(demon, "attacked_player", 1)
	assert_eq(
		get_signal_parameters(demon, "attacked_player"),
		[demon, CombatConfig.NORMAL_DEMON_DAMAGE_HALF_HEARTS, Vector2i(5, 4), E]
	)

	# Turn 2: adjacent at (5, 4) -> attacks without moving.
	turns.submit_action(TurnAction.wait())
	assert_eq(demon.cell, Vector2i(5, 4))
	assert_signal_emit_count(demon, "moved", 1)
	assert_signal_emit_count(demon, "attacked_player", 2)


func test_demon_never_moves_after_attacking_or_breaking_a_door() -> void:
	var demon := _make_demon(Vector2i(5, 4), true)
	watch_signals(demon)
	turns.submit_action(TurnAction.wait())
	assert_eq(demon.cell, Vector2i(5, 4))
	assert_signal_not_emitted(demon, "moved")
	assert_signal_emit_count(demon, "attacked_player", 1)

	# A door between the demon and the knight: breaking it uses the whole turn.
	var other := _make_demon(Vector2i(4, 2), true)
	watch_signals(other)
	grid.set_cell(Vector2i(4, 3), GridMapData.Cell.DOOR_CLOSED)
	demon.take_damage(demon.hp)
	turns.submit_action(TurnAction.wait())
	assert_eq(other.cell, Vector2i(4, 2))
	assert_signal_not_emitted(other, "moved")
	assert_signal_not_emitted(other, "attacked_player")


func test_attacks_report_half_heart_damage_and_direction_from_all_four_sides() -> void:
	var cases := [
		[Vector2i(4, 3), N, S],
		[Vector2i(5, 4), E, W],
		[Vector2i(4, 5), S, N],
		[Vector2i(3, 4), W, E],
	]
	for entry in cases:
		var start_cell: Vector2i = entry[0]
		var expected_from_dir: Facing.Dir = entry[1]
		var expected_facing: Facing.Dir = entry[2]
		turns.reset()
		var demon := _make_demon(start_cell, true)
		watch_signals(demon)
		turns.submit_action(TurnAction.wait())
		assert_signal_emit_count(demon, "attacked_player", 1)
		var params: Array = get_signal_parameters(demon, "attacked_player")
		assert_eq(params[0], demon)
		assert_eq(params[1], CombatConfig.NORMAL_DEMON_DAMAGE_HALF_HEARTS)
		assert_eq(params[2], start_cell)
		assert_eq(params[3], expected_from_dir)
		assert_eq(demon.facing, expected_facing)
		assert_eq(demon.cell, start_cell)


func test_demons_act_in_registration_order_and_ignore_free_actions() -> void:
	# Constrain to a 1-wide horizontal corridor so second can only advance into first's vacated cell.
	for x in range(4, 9):
		grid.set_cell(Vector2i(x, 3), GridMapData.Cell.WALL)
		grid.set_cell(Vector2i(x, 5), GridMapData.Cell.WALL)
	var first := _make_demon(Vector2i(6, 4), true)
	var second := _make_demon(Vector2i(7, 4), true)
	var order: Array[String] = []
	first.moved.connect(func(_d, _from, _to) -> void: order.append("first"))
	second.moved.connect(func(_d, _from, _to) -> void: order.append("second"))

	# Free action does not make demons act.
	turns.submit_action(TurnAction.interact())
	assert_eq(order.size(), 0)
	assert_eq(first.cell, Vector2i(6, 4))
	assert_eq(second.cell, Vector2i(7, 4))

	# Turn-consuming action runs them in registration order: first steps (6,4)->(5,4),
	# then second immediately steps into the vacated (6,4).
	turns.submit_action(TurnAction.wait())
	assert_eq(order, ["first", "second"] as Array[String])
	assert_eq(first.cell, Vector2i(5, 4))
	assert_eq(second.cell, Vector2i(6, 4))


func test_bfs_routes_around_walls_and_respects_nesw_tie_break() -> void:
	# Equal-length paths from (4, 4) to (2, 2) on open grid:
	# Demon at (2, 2) chasing player at (4, 4): E (3,2) comes before S (2,3) in N, E, S, W order.
	var demon := _make_demon(Vector2i(2, 2), true)
	turns.submit_action(TurnAction.wait())
	assert_eq(demon.cell, Vector2i(3, 2))

	# Build a vertical wall blocking direct path with a single gap at y = 1.
	turns.reset()
	for y in range(2, 9):
		grid.set_cell(Vector2i(5, y), GridMapData.Cell.WALL)
	var runner := _make_demon(Vector2i(6, 4), true)
	turns.submit_action(TurnAction.wait())
	assert_eq(runner.cell, Vector2i(6, 3))


func test_demon_never_enters_wall_player_or_other_demon() -> void:
	# Seal the room with walls. Awake enemies can now break doors.
	for x in range(3, 6):
		grid.set_cell(Vector2i(x, 3), GridMapData.Cell.WALL)
		grid.set_cell(Vector2i(x, 5), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(3, 4), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(5, 4), GridMapData.Cell.WALL)

	var blocked := _make_demon(Vector2i(7, 4), true)
	turns.submit_action(TurnAction.wait())
	assert_eq(blocked.cell, Vector2i(7, 4))

	# Narrow 1-wide corridor with two demons: front demon attacks, rear demon queues up
	# behind it without overlapping.
	grid = GridMapData.new(Vector2i(7, 3), GridMapData.Cell.WALL)
	for x in range(1, 6):
		grid.set_cell(Vector2i(x, 1), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(1, 1))
	turns = TurnManager.new()
	var front := _make_demon(Vector2i(2, 1), true)
	var rear := _make_demon(Vector2i(4, 1), true)
	turns.submit_action(TurnAction.wait())
	assert_eq(front.cell, Vector2i(2, 1))
	assert_eq(rear.cell, Vector2i(3, 1))
	turns.submit_action(TurnAction.wait())
	assert_eq(front.cell, Vector2i(2, 1))
	assert_eq(rear.cell, Vector2i(3, 1))


func _setup_blocked_ring() -> void:
	grid = GridMapData.new(Vector2i(9, 7), GridMapData.Cell.WALL)
	for x in range(1, 8):
		for y in range(1, 6):
			if x in [1, 7] or y in [1, 5]:
				grid.set_cell(Vector2i(x, y), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(1, 1))
	_make_demon(Vector2i(2, 1), true)


func test_rear_demon_closes_gap_before_waiting_on_ring() -> void:
	_setup_blocked_ring()
	var rear := _make_demon(Vector2i(5, 1), true)
	for x in [4, 3, 3]:
		turns.submit_action(TurnAction.wait())
		assert_eq(rear.cell, Vector2i(x, 1))


func test_rear_demon_waits_instead_of_circling_the_ring() -> void:
	_setup_blocked_ring()
	var rear := _make_demon(Vector2i(3, 1), true)
	watch_signals(rear)
	for _turn in 6:
		turns.submit_action(TurnAction.wait())
		assert_eq(rear.cell, Vector2i(3, 1))
	assert_signal_not_emitted(rear, "moved")


func test_room_detour_allows_two_extra_cells_but_rejects_four() -> void:
	_make_demon(Vector2i(5, 4), true)
	var rear := _make_demon(Vector2i(6, 4), true)
	for y in [3, 5]:
		grid.set_cell(Vector2i(5, y), GridMapData.Cell.WALL)
	# Six steps around the blocker versus two through it.
	turns.submit_action(TurnAction.wait())
	assert_eq(rear.cell, Vector2i(6, 4))

	# Opening the north route reduces the path to four steps.
	grid.set_cell(Vector2i(5, 3), GridMapData.Cell.FLOOR)
	for _turn in 3:
		turns.submit_action(TurnAction.wait())
	assert_eq(rear.cell, Vector2i(4, 3))


func test_knight_cannot_walk_onto_live_demon_but_can_after_it_dies() -> void:
	var demon := _make_demon(Vector2i(5, 4), false)
	watch_signals(turns)

	assert_false(movement.can_move(E))
	assert_false(movement.try_move(E))
	assert_eq(player.cell, Vector2i(4, 4))
	assert_eq(player.facing, N)
	assert_eq(turns.get_turn(), 0)
	assert_signal_not_emitted(turns, "player_acted")

	# Killing the demon frees the cell immediately.
	demon.take_damage(CombatConfig.BASIC_DEMON_HP)
	assert_true(movement.can_move(E))
	assert_true(movement.try_move(E))
	assert_eq(player.cell, Vector2i(5, 4))
	assert_eq(turns.get_turn(), 0)
	assert_eq(turns.action_points, 1)


func _simulate_floor(run_seed: int, floor_index: int, moves: Array[Facing.Dir]) -> Dictionary:
	var floor_data := FloorGenerator.generate(run_seed, floor_index)
	var sim_player := PlayerState.new(floor_data.start_cell)
	var sim_turns := TurnManager.new()
	var sim_move := PlayerMovement.new(floor_data.grid, sim_player, sim_turns)
	var demons := EnemySpawner.spawn_basic_demons(floor_data, run_seed, floor_index, sim_player, sim_turns)
	var spawn_cells: Array[Vector2i] = []
	for demon in demons:
		spawn_cells.append(demon.cell)
		demon.register_with(sim_turns)

	var trace: Array = []
	var any_woke := false
	var any_moved := false
	for dir in moves:
		if not sim_move.try_move(dir):
			sim_turns.submit_action(TurnAction.wait())
		var positions: Array[Vector2i] = []
		var awake_states: Array[bool] = []
		for i in demons.size():
			var demon := demons[i]
			positions.append(demon.cell)
			awake_states.append(demon.awake)
			if demon.awake:
				any_woke = true
			if demon.cell != spawn_cells[i]:
				any_moved = true
		trace.append([sim_player.cell, positions, awake_states])
	return {
		"trace": trace,
		"any_woke": any_woke,
		"any_moved": any_moved,
	}


func test_same_seed_and_actions_produce_identical_demon_positions() -> void:
	var actions: Array[Facing.Dir] = [
		E, E, E, E, E, E, E, E, E, E, E, E,
		W, W, W, W, W, W, W, W, W, W, W, W,
		S, S, S, S, S, S, S, S, S, S, S, S,
		E, E, E, E, E, E, E, E, E, E, E, E,
	]
	var first := _simulate_floor(42, 3, actions)
	var second := _simulate_floor(42, 3, actions)
	assert_eq(first, second)
	assert_true(first["any_woke"], "At least one demon should wake during the scripted run")
	assert_true(first["any_moved"], "At least one demon should move during the scripted run")
