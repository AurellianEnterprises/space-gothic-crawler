extends GutTest

const N := Facing.Dir.NORTH
const E := Facing.Dir.EAST
const S := Facing.Dir.SOUTH
const W := Facing.Dir.WEST

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var movement: PlayerMovement


## Records what an enemy would see of the player on its turn.
class WatchingActor:
	extends RefCounted

	var player: PlayerState
	var movement: PlayerMovement
	var seen: Array = []
	var nested_results: Array[bool] = []

	func take_turn(_turn: int) -> void:
		seen.append([player.cell, player.facing])
		nested_results.append(movement.try_move(Facing.Dir.SOUTH))
		nested_results.append(movement.try_turn(Facing.Dir.SOUTH))


func before_each() -> void:
	grid = GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(2, 2))
	turns = TurnManager.new()
	movement = PlayerMovement.new(grid, player, turns)


func _assert_state(cell: Vector2i, facing: Facing.Dir, turn: int) -> void:
	assert_eq(player.cell, cell, "cell")
	assert_eq(player.facing, facing, "facing")
	assert_eq(turns.get_turn(), turn, "turn")


func test_move_changes_cell_and_facing_and_costs_one_point() -> void:
	assert_true(movement.try_move(E))
	_assert_state(Vector2i(3, 2), E, 0)
	assert_eq(turns.action_points, 1)
	assert_true(movement.try_move(S))
	_assert_state(Vector2i(3, 3), S, 1)
	assert_eq(turns.action_points, 2)
	assert_true(movement.try_move(W))
	_assert_state(Vector2i(2, 3), W, 1)
	assert_eq(turns.action_points, 1)
	assert_true(movement.try_move(N))
	_assert_state(Vector2i(2, 2), N, 2)
	assert_eq(turns.action_points, 2)


func test_blocked_move_changes_nothing_and_is_free() -> void:
	watch_signals(turns)
	for type: GridMapData.Cell in [GridMapData.Cell.WALL, GridMapData.Cell.DOOR_CLOSED]:
		for dir: Facing.Dir in Facing.Dir.values():
			grid.set_cell(Facing.cell_front(player.cell, dir), type)
			assert_false(movement.can_move(dir))
			assert_false(movement.try_move(dir))
			_assert_state(Vector2i(2, 2), N, 0)
	assert_eq(turns.action_points, 2)
	assert_signal_not_emitted(turns, "player_acted")


func test_grid_edge_blocks_movement() -> void:
	player.cell = Vector2i(0, 0)
	assert_false(movement.try_move(N))
	assert_false(movement.try_move(W))
	_assert_state(Vector2i(0, 0), N, 0)
	assert_eq(turns.action_points, 2)


func test_open_door_can_be_entered() -> void:
	grid.set_cell(Vector2i(3, 2), GridMapData.Cell.DOOR_OPEN)
	assert_true(movement.try_move(E))
	_assert_state(Vector2i(3, 2), E, 0)
	assert_eq(turns.action_points, 1)


func test_turn_changes_only_facing_and_costs_one_point() -> void:
	assert_true(movement.try_turn(W))
	_assert_state(Vector2i(2, 2), W, 0)
	assert_eq(turns.action_points, 1)
	assert_true(movement.try_turn(E))
	_assert_state(Vector2i(2, 2), E, 1)
	assert_eq(turns.action_points, 2)


func test_turn_to_current_facing_is_rejected_and_free() -> void:
	assert_false(movement.try_turn(N))
	_assert_state(Vector2i(2, 2), N, 0)
	assert_eq(turns.action_points, 2)


func test_submitted_actions_carry_type_and_direction() -> void:
	var actions: Array[TurnAction] = []
	turns.player_acted.connect(func(action: TurnAction) -> void: actions.append(action))
	movement.try_move(E)
	movement.try_turn(S)
	assert_eq(actions.size(), 2)
	assert_eq(actions[0].type, TurnAction.Type.MOVE)
	assert_eq(actions[0].payload[PlayerMovement.DIRECTION], E)
	assert_eq(actions[1].type, TurnAction.Type.TURN)
	assert_eq(actions[1].payload[PlayerMovement.DIRECTION], S)


func test_actors_see_new_state_and_cannot_move_player_mid_turn() -> void:
	var actor := WatchingActor.new()
	actor.player = player
	actor.movement = movement
	turns.register_actor(actor)
	assert_true(movement.try_move(E))
	assert_true(actor.seen.is_empty())
	turns.submit_action(TurnAction.wait())
	assert_eq(actor.seen, [[Vector2i(3, 2), E]])
	assert_eq(actor.nested_results, [false, false] as Array[bool])
	_assert_state(Vector2i(3, 2), E, 1)
	assert_eq(turns.action_points, 2)


func _run_inputs() -> Array:
	before_each()
	grid.set_cell(Vector2i(3, 1), GridMapData.Cell.WALL)
	var trace: Array = []
	for dir: Facing.Dir in [N, E, W, W, S, E]:
		movement.try_move(dir)
		trace.append([player.cell, player.facing, turns.get_turn()])
		movement.try_turn(Facing.turned_right(player.facing))
		trace.append([player.cell, player.facing, turns.get_turn()])
	return trace


func test_same_inputs_give_same_position_and_facing() -> void:
	var first := _run_inputs()
	var second := _run_inputs()
	assert_eq(first, second)
	# N, (E blocked), W, W, S, E: five moves and six turns.
	assert_eq(first[-1], [Vector2i(1, 2), S, 5])
	assert_eq(turns.action_points, 1)


class BlockingActor:
	extends RefCounted

	var cell: Vector2i
	var alive := true

	func _init(start: Vector2i) -> void:
		cell = start

	func blocks_cell(target: Vector2i) -> bool:
		return alive and cell == target

	func take_turn(_turn: int) -> void:
		pass


func test_short_move_costs_one_ap_and_free_dash_costs_two_ap_and_ends_turn() -> void:
	grid = GridMapData.new(Vector2i(13, 13), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(6, 6))
	turns = TurnManager.new()
	movement = PlayerMovement.new(grid, player, turns)
	var actor := WatchingActor.new()
	actor.player = player
	actor.movement = movement
	turns.register_actor(actor)

	# 2-step short move costs 1 AP and does not end the turn.
	assert_true(movement.reachable_cells()["short_move"].has(Vector2i(8, 6)))
	assert_false(movement.reachable_cells()["short_move"].has(Vector2i(9, 6)))
	assert_true(movement.try_move_to(Vector2i(8, 6)))
	_assert_state(Vector2i(8, 6), E, 0)
	assert_eq(turns.action_points, 1)
	assert_true(actor.seen.is_empty())

	# At 1 AP, dash tiles (3-5 steps away) are unreachable while 2-step short moves work.
	assert_true(movement.reachable_cells()["dash"].is_empty())
	assert_false(movement.try_move_to(Vector2i(5, 6)))
	assert_false(movement.try_move_to(Vector2i(4, 6)))
	assert_false(movement.try_move_to(Vector2i(3, 6)))
	assert_true(movement.try_move_to(Vector2i(6, 6)))
	_assert_state(Vector2i(6, 6), W, 1)
	assert_eq(turns.action_points, 2)
	assert_eq(actor.seen.size(), 1)

	# At 2 AP, tiles 3, 4, and 5 steps away are dash tiles, while 6 steps away is unreachable.
	var dash_tiles: Array = movement.reachable_cells()["dash"]
	assert_true(dash_tiles.has(Vector2i(6, 3)), "3 steps away is a dash tile")
	assert_true(dash_tiles.has(Vector2i(6, 2)), "4 steps away is a dash tile")
	assert_true(dash_tiles.has(Vector2i(6, 1)), "5 steps away is a dash tile")
	assert_false(dash_tiles.has(Vector2i(6, 0)), "6 steps away is beyond dash range")
	assert_false(movement.try_move_to(Vector2i(6, 0)))
	_assert_state(Vector2i(6, 6), W, 1)
	assert_eq(turns.action_points, 2)

	# 4-step free dash at 2 AP costs 2 AP, ends the turn, and lets enemies act.
	assert_true(movement.try_move_to(Vector2i(6, 2)))
	_assert_state(Vector2i(6, 2), N, 2)
	assert_eq(turns.action_points, 2)
	assert_eq(actor.seen.size(), 2)
	assert_eq(actor.seen[1], [Vector2i(6, 2), N])

	# 5-step free dash at 2 AP also costs 2 AP, ends the turn, and lets enemies act.
	assert_true(movement.try_move_to(Vector2i(6, 7)))
	_assert_state(Vector2i(6, 7), S, 3)
	assert_eq(turns.action_points, 2)
	assert_eq(actor.seen.size(), 3)
	assert_eq(actor.seen[2], [Vector2i(6, 7), S])


func test_paths_avoid_walls_closed_doors_cover_and_living_enemies_and_face_last_step() -> void:
	grid = GridMapData.new(Vector2i(7, 7), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(2, 3))
	turns = TurnManager.new()
	movement = PlayerMovement.new(grid, player, turns)

	# Block direct east path with a wall, closed door, cover, and living enemy around it.
	grid.set_cell(Vector2i(3, 3), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(3, 2), GridMapData.Cell.DOOR_CLOSED)
	grid.set_cell(Vector2i(2, 2), GridMapData.Cell.WALL)
	grid.cover[Vector2i(2, 2)] = GridMapData.Cover.PILLAR
	var enemy := BlockingActor.new(Vector2i(2, 4))
	turns.register_actor(enemy)

	# Every blocker tile is unreachable.
	for blocked in [Vector2i(3, 3), Vector2i(3, 2), Vector2i(2, 2), Vector2i(2, 4)]:
		assert_false(movement.can_move_to(blocked))
		assert_false(movement.try_move_to(blocked))
	assert_eq(turns.action_points, 2)

	# Route around the living enemy via west -> south -> east: faces EAST on last step.
	grid.set_cell(Vector2i(1, 3), GridMapData.Cell.FLOOR)
	enemy.cell = Vector2i(3, 4)
	# From (2,3) to (4,4) is 5 steps around wall at (3,3) and enemy at (3,4) -> within dash range,
	# while (4,3) is 6 steps around -> out of dash range.
	assert_true(movement.can_move_to(Vector2i(4, 4)))
	assert_false(movement.can_move_to(Vector2i(4, 3)))
	# (2,4) -> (2,5) -> (3,5) is 3 steps: south, south, east -> faces EAST.
	assert_eq(
		movement.find_path(Vector2i(3, 5)),
		[Vector2i(2, 4), Vector2i(2, 5), Vector2i(3, 5)] as Array[Vector2i]
	)
	assert_true(movement.try_move_to(Vector2i(3, 5)))
	assert_eq(player.cell, Vector2i(3, 5))
	assert_eq(player.facing, E)
	assert_eq(turns.get_turn(), 1)

	# Dead enemies no longer block paths.
	enemy.alive = false
	assert_true(movement.can_move_to(Vector2i(3, 4)))


func test_step_handler_stops_movement_early_and_preserves_last_step_facing() -> void:
	grid = GridMapData.new(Vector2i(7, 7), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(1, 1))
	turns = TurnManager.new()
	var visited: Array[Vector2i] = []
	movement = PlayerMovement.new(
		grid,
		player,
		turns,
		func(cell: Vector2i) -> bool:
			visited.append(cell)
			return cell != Vector2i(2, 1)
	)
	assert_true(movement.try_move_to(Vector2i(4, 1)))
	assert_eq(visited, [Vector2i(2, 1)] as Array[Vector2i])
	assert_eq(player.cell, Vector2i(2, 1))
	assert_eq(player.facing, E)
	assert_eq(turns.get_turn(), 1)


func test_tile_movement_is_deterministic() -> void:
	var run := func() -> Array:
		var g := GridMapData.new(Vector2i(7, 7), GridMapData.Cell.FLOOR)
		g.set_cell(Vector2i(3, 2), GridMapData.Cell.WALL)
		g.set_cell(Vector2i(3, 3), GridMapData.Cell.DOOR_CLOSED)
		var p := PlayerState.new(Vector2i(2, 3))
		var t := TurnManager.new()
		var m := PlayerMovement.new(g, p, t)
		var trace := []
		for target in [Vector2i(2, 1), Vector2i(4, 1), Vector2i(4, 4), Vector2i(2, 4)]:
			var ranges := m.reachable_cells()
			m.try_move_to(target)
			trace.append([
				ranges["short_move"].duplicate(),
				ranges["dash"].duplicate(),
				p.cell,
				p.facing,
				t.get_turn(),
				t.action_points,
			])
		return trace
	assert_eq(run.call(), run.call())
