extends GutTest
## Issue #170: an awake basic demon that sees the knight and an awake ranged
## ally herds the knight toward that ally's firing lane instead of chasing.

const KNIGHT := Vector2i(4, 4)
## West of the knight on the same row: its firing lane runs east toward the knight.
const RANGED := Vector2i(0, 4)
## North of the knight. A plain chase steps south to (4, 2).
const DEMON := Vector2i(4, 1)
## The tile beside the knight on the side away from the ranged unit.
const HERD_TARGET := Vector2i(5, 4)

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var board: TelegraphBoard


func before_each() -> void:
	grid = GridMapData.new(Vector2i(9, 9), GridMapData.Cell.FLOOR)
	player = PlayerState.new(KNIGHT)
	turns = TurnManager.new()
	board = TelegraphBoard.new()


func _make_demon(start: Vector2i = DEMON) -> BasicDemon:
	var demon := BasicDemon.new(start, grid, player, turns)
	demon.awake = true
	demon.register_with(turns)
	return demon


func _make_ranged(awake: bool = true, start: Vector2i = RANGED) -> RangedUnit:
	var ranged := RangedUnit.new(start, grid, player, board)
	ranged.awake = awake
	ranged.register_with(turns)
	return ranged


## Steps the demon until it attacks (or `max_turns` pass). Returns visited cells.
func _walk(demon: BasicDemon, max_turns: int = 10) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	watch_signals(demon)
	for turn in range(1, max_turns + 1):
		demon.take_turn(turn)
		cells.append(demon.cell)
		if get_signal_emit_count(demon, "attacked_player") > 0:
			break
	return cells


func test_demon_herds_to_far_side_instead_of_chasing() -> void:
	_make_ranged()
	var demon := _make_demon()

	demon.take_turn(1)
	assert_ne(demon.cell, Vector2i(4, 2), "does not take the direct chase step")
	assert_eq(demon.cell, Vector2i(5, 1), "first step of the shortest route to the herd tile")

	var cells := _walk(demon)
	assert_eq(demon.cell, HERD_TARGET, "ends beside the knight, away from the ranged ally")
	assert_signal_emitted(demon, "attacked_player", "attacks once in herding position")
	assert_false(cells.has(Vector2i(4, 3)), "never stands on the near (north) side next to the knight")


func test_demon_herds_away_from_ranged_ally_in_same_column() -> void:
	_make_ranged(true, Vector2i(4, 0))
	# Every shortest route from here to (4, 5) stays south of row 4, so the
	# demon is never cardinally adjacent to the knight before it arrives.
	var demon := _make_demon(Vector2i(1, 7))

	_walk(demon)
	assert_eq(demon.cell, Vector2i(4, 5), "south of the knight, opposite the ranged unit to the north")


func test_adjacent_demon_still_attacks() -> void:
	_make_ranged()
	var demon := _make_demon(Vector2i(4, 3))
	watch_signals(demon)

	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(4, 3), "does not move to herd")
	assert_signal_emitted_with_parameters(
		demon,
		"attacked_player",
		[demon, CombatConfig.NORMAL_DEMON_DAMAGE_HALF_HEARTS, Vector2i(4, 3), Facing.Dir.NORTH]
	)


func test_sleeping_ranged_unit_means_plain_chase() -> void:
	_make_ranged(false)
	var demon := _make_demon()

	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(4, 2))


func test_dead_ranged_unit_means_plain_chase() -> void:
	var ranged := _make_ranged()
	ranged.take_damage(ranged.hp)
	var demon := _make_demon()

	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(4, 2))


func test_ranged_unit_out_of_demon_sight_means_plain_chase() -> void:
	for y in grid.size.y:
		grid.set_cell(Vector2i(1, y), GridMapData.Cell.WALL)
	_make_ranged()
	var demon := _make_demon()

	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(4, 2))


func test_no_ranged_unit_means_plain_chase() -> void:
	var demon := _make_demon()

	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(4, 2))


func test_carrier_and_elite_ignore_ranged_allies() -> void:
	var without_ally := _carrier_and_elite_cells(false)
	var with_ally := _carrier_and_elite_cells(true)
	assert_eq(with_ally, without_ally)
	assert_eq(with_ally[0], Vector2i(4, 2), "carrier still chases directly")
	assert_eq(with_ally[1], Vector2i(4, 2), "elite still chases directly")


func _carrier_and_elite_cells(with_ally: bool) -> Array[Vector2i]:
	before_each()
	if with_ally:
		_make_ranged()
	var carrier := Carrier.new(DEMON, grid, player, board)
	carrier.awake = true
	carrier.register_with(turns)
	carrier.take_turn(1)
	var carrier_cell := carrier.cell
	carrier.take_damage(carrier.hp)

	var elite := Elite.new(DEMON, grid, player, board)
	elite.register_with(turns)
	elite.take_turn(1)
	return [carrier_cell, elite.cell]


func test_same_setup_repeats_the_same_herding_moves() -> void:
	_make_ranged()
	var first := _walk(_make_demon())

	before_each()
	_make_ranged()
	var second := _walk(_make_demon())

	assert_gt(first.size(), 1)
	assert_eq(second, first)


func test_default_herd_cap_is_unlimited_and_keeps_long_herd_route() -> void:
	assert_eq(CombatConfig.HERD_MAX_EXTRA_STEPS, -1)
	_make_ranged()
	# Demon at (2, 4) between ranged (0, 4) and knight (4, 4):
	# direct route is 1 step to (3, 4); herd route around knight to (5, 4) is 5 steps (+4 extra).
	var demon := _make_demon(Vector2i(2, 4))
	assert_eq(demon.herd_max_extra_steps, -1)

	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(2, 3), "default -1 takes the long herd route instead of chasing")
	assert_ne(demon.cell, Vector2i(3, 4))


func test_herd_cap_of_two_chases_directly_on_long_route_and_herds_within_cap() -> void:
	_make_ranged()
	# Long herd route: direct = 1 step to (3, 4), herd = 5 steps to (5, 4) (+4 extra > cap 2).
	var long_detour := _make_demon(Vector2i(2, 4))
	long_detour.herd_max_extra_steps = 2
	long_detour.take_turn(1)
	assert_eq(long_detour.cell, Vector2i(3, 4), "chases directly when herd exceeds cap")

	# Exact cap boundary: direct = 2 steps to (4, 3), herd = 4 steps to (5, 4) (+2 extra == cap 2).
	before_each()
	_make_ranged()
	var within_cap := _make_demon(DEMON)
	within_cap.herd_max_extra_steps = 2
	within_cap.take_turn(1)
	assert_eq(within_cap.cell, Vector2i(5, 1), "still herds when extra steps equal the cap")

	# One step above cap (extra = 2 > cap = 1): falls back to direct chase.
	before_each()
	_make_ranged()
	var over_cap := _make_demon(DEMON)
	over_cap.herd_max_extra_steps = 1
	over_cap.take_turn(1)
	assert_eq(over_cap.cell, Vector2i(4, 2), "chases directly when extra steps exceed cap by one")


func test_capped_herding_is_deterministic_across_replays() -> void:
	_make_ranged()
	var first_demon := _make_demon(Vector2i(2, 4))
	first_demon.herd_max_extra_steps = 2
	var first := _walk(first_demon)

	before_each()
	_make_ranged()
	var second_demon := _make_demon(Vector2i(2, 4))
	second_demon.herd_max_extra_steps = 2
	var second := _walk(second_demon)

	assert_eq(first, second)
	assert_eq(first[0], Vector2i(3, 4))
