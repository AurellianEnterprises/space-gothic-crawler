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
