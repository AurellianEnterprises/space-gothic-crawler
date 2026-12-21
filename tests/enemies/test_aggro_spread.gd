extends GutTest
## Layout (11x11 floor): knight at (1,5), spotter at (1,1) in the same column.
## A wall at x=3 for y 2..10 hides the right side from the knight, but row 1
## stays open so (5,1) can see the spotter. (5,8) sees (5,1) only.

const KNIGHT := Vector2i(1, 5)
const SPOTTER := Vector2i(1, 1)
const ALLY := Vector2i(5, 1)
const FAR_ALLY := Vector2i(5, 8)

var grid: GridMapData
var player: PlayerState
var board: TelegraphBoard


func before_each() -> void:
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	for y in range(2, 11):
		grid.set_cell(Vector2i(3, y), GridMapData.Cell.WALL)
	player = PlayerState.new(KNIGHT)
	board = TelegraphBoard.new()


func _demon(at: Vector2i) -> BasicDemon:
	return BasicDemon.new(at, grid, player)


func test_layout_sight_lines() -> void:
	assert_true(BasicDemon.has_line_of_sight(grid, SPOTTER, KNIGHT))
	assert_false(BasicDemon.has_line_of_sight(grid, ALLY, KNIGHT))
	assert_true(BasicDemon.has_line_of_sight(grid, ALLY, SPOTTER))
	assert_false(BasicDemon.has_line_of_sight(grid, FAR_ALLY, KNIGHT))
	assert_false(BasicDemon.has_line_of_sight(grid, FAR_ALLY, SPOTTER))
	assert_true(BasicDemon.has_line_of_sight(grid, FAR_ALLY, ALLY))


func test_spotter_wakes_ally_that_sees_it_and_ally_pursues() -> void:
	var spotter := _demon(SPOTTER)
	var ally := _demon(ALLY)
	watch_signals(ally)
	var alerted := AggroSpread.spread([spotter, ally], grid, KNIGHT)
	assert_eq(alerted, [ally])
	assert_true(ally.awake)
	assert_signal_emit_count(ally, "woke_up", 1)
	ally.take_turn(1)
	assert_ne(ally.cell, ALLY, "an alerted ally pursues without seeing the knight")


func test_closed_door_between_spotter_and_ally_blocks_alert() -> void:
	grid.set_cell(Vector2i(3, 1), GridMapData.Cell.DOOR_CLOSED)
	var ally := _demon(ALLY)
	var alerted := AggroSpread.spread([_demon(SPOTTER), ally], grid, KNIGHT)
	assert_true(alerted.is_empty())
	assert_false(ally.awake)


func test_ally_must_see_spotter_from_its_own_side() -> void:
	# Regression from review: on a diagonal tie the line from spotter to ally
	# misses the door, but the line from ally to spotter hits it.
	var small := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	small.set_cell(Vector2i(2, 2), GridMapData.Cell.DOOR_CLOSED)
	var knight := PlayerState.new(Vector2i(1, 3))
	var spotter := BasicDemon.new(Vector2i(1, 1), small, knight)
	var ally := BasicDemon.new(Vector2i(3, 2), small, knight)
	assert_false(BasicDemon.has_line_of_sight(small, ally.cell, spotter.cell))
	assert_false(BasicDemon.has_line_of_sight(small, ally.cell, knight.cell))
	var alerted := AggroSpread.spread([spotter, ally], small, knight.cell)
	assert_true(alerted.is_empty())
	assert_false(ally.awake)


func test_alerted_ally_does_not_alert_further_allies() -> void:
	var ally := _demon(ALLY)
	var far := _demon(FAR_ALLY)
	var alerted := AggroSpread.spread([_demon(SPOTTER), ally, far], grid, KNIGHT)
	assert_eq(alerted, [ally])
	assert_true(ally.awake)
	assert_false(far.awake)


func test_no_spotter_means_no_alert() -> void:
	var ally := _demon(ALLY)
	var far := _demon(FAR_ALLY)
	assert_true(AggroSpread.spread([ally, far], grid, KNIGHT).is_empty())
	assert_false(ally.awake)


func test_dead_spotter_does_not_alert() -> void:
	var spotter := _demon(SPOTTER)
	spotter.take_damage(spotter.hp)
	var ally := _demon(ALLY)
	assert_true(AggroSpread.spread([spotter, ally], grid, KNIGHT).is_empty())
	assert_false(ally.awake)


func test_warden_is_never_pulled_and_never_spreads() -> void:
	var room := Rect2i(4, 0, 3, 3)
	var warden := Miniboss.new(ALLY, grid, player, board, room)
	assert_true(AggroSpread.spread([_demon(SPOTTER), warden], grid, KNIGHT).is_empty())
	assert_false(warden.awake)
	var spotting_warden := Miniboss.new(SPOTTER, grid, player, board, Rect2i(0, 0, 3, 3))
	var ally := _demon(ALLY)
	assert_true(AggroSpread.spread([spotting_warden, ally], grid, KNIGHT).is_empty())
	assert_false(ally.awake)


func test_elite_investigation_ends_when_alerted() -> void:
	var elite := Elite.new(ALLY, grid, player, board)
	elite.on_noise(Vector2i(9, 1), 10)
	assert_true(elite.investigating)
	var alerted := AggroSpread.spread([_demon(SPOTTER), elite], grid, KNIGHT)
	assert_eq(alerted, [elite])
	assert_true(elite.awake)
	assert_false(elite.investigating)
	assert_false(elite.patrolling)


func test_ranged_patrol_ends_when_alerted() -> void:
	var ranged := RangedUnit.new(ALLY, grid, player, board)
	ranged.on_noise(Vector2i(9, 1), 10)
	ranged.investigating = false
	ranged.patrolling = true
	var alerted := AggroSpread.spread([_demon(SPOTTER), ranged], grid, KNIGHT)
	assert_eq(alerted, [ranged])
	assert_true(ranged.awake)
	assert_false(ranged.investigating)
	assert_false(ranged.patrolling)


func test_swarm_ally_wakes_its_group() -> void:
	var a := SwarmUnit.new(ALLY, grid, player)
	a.awake = false # Isolate the wake hook.
	var b := SwarmUnit.new(FAR_ALLY, grid, player)
	b.awake = false # Isolate the wake hook.
	var group: Array[SwarmUnit] = [a, b]
	a.set_group(group)
	b.set_group(group)
	AggroSpread.spread([_demon(SPOTTER), a], grid, KNIGHT)
	assert_true(a.awake)
	assert_true(b.awake, "swarm reacts as if it saw the knight itself")


func test_same_layout_gives_same_alerts() -> void:
	var results: Array = []
	for replay in 2:
		var enemies: Array = [_demon(SPOTTER), _demon(ALLY), _demon(FAR_ALLY), _demon(Vector2i(7, 1))]
		var cells: Array = []
		for enemy in AggroSpread.spread(enemies, grid, KNIGHT):
			cells.append(enemy.cell)
		results.append(cells)
	assert_eq(results[0], results[1])
	assert_eq(results[0], [ALLY, Vector2i(7, 1)])
