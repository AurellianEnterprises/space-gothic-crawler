extends GutTest

const DOOR := Vector2i(1, 0)
const KINDS := ["demon", "swarm", "carrier", "rush", "ranged", "mini", "boss"]


func _chase(kind: String) -> Array:
	var grid := GridMapData.new(Vector2i(7, 1), GridMapData.Cell.FLOOR)
	grid.set_cell(DOOR, GridMapData.Cell.DOOR_CLOSED)
	var player := PlayerState.new(Vector2i(6, 0))
	var board := TelegraphBoard.new()
	var room := Rect2i(0, 0, 7, 3)
	var start := Vector2i.ZERO
	var actor: Variant
	match kind:
		"demon": actor = BasicDemon.new(start, grid, player)
		"swarm": actor = SwarmUnit.new(start, grid, player)
		"carrier": actor = Carrier.new(start, grid, player, board)
		"rush": actor = RushCrawler.new(start, grid, player, board)
		"ranged": actor = RangedUnit.new(start, grid, player, board)
		"mini": actor = Miniboss.new(start, grid, player, board, room)
		"boss": actor = FinalBoss.new(start, grid, player, board, room, room.get_center())
	var events := []
	grid.door_broken.connect(func(tile: Vector2i): events.append(tile))
	if kind == "swarm":
		assert_true(actor.awake)
	else:
		actor.take_turn(1)
		assert_false(actor.awake, kind)
		assert_eq(grid.get_cell(DOOR), GridMapData.Cell.DOOR_CLOSED, kind)
		actor.awake = true
	actor.take_turn(2)
	assert_eq(actor.cell, start, kind)
	assert_eq(grid.get_cell(DOOR), GridMapData.Cell.DOOR_BROKEN, kind)
	assert_true(grid.is_walkable(DOOR), kind)
	assert_true(BasicDemon.has_line_of_sight(grid, start, player.cell), kind)
	actor.take_turn(3)
	assert_eq(events, [DOOR], kind)
	if kind == "swarm":
		assert_eq(actor.cell, Vector2i(2, 0))
	elif kind in ["demon", "rush"]:
		assert_eq(actor.cell, DOOR, kind)
	return [events, actor.cell, actor.facing]


func test_only_awake_chasers_break_once_before_entering() -> void:
	for kind in KINDS:
		assert_eq(_chase(kind), _chase(kind), kind)


func test_close_ranged_unit_breaks_a_blocked_firing_lane() -> void:
	var grid := GridMapData.new(Vector2i(3, 1), GridMapData.Cell.FLOOR)
	grid.set_cell(DOOR, GridMapData.Cell.DOOR_CLOSED)
	var player := PlayerState.new(Vector2i(2, 0))
	var unit := RangedUnit.new(Vector2i.ZERO, grid, player, TelegraphBoard.new())
	unit.awake = true
	unit.take_turn(1)
	assert_eq(grid.get_cell(DOOR), GridMapData.Cell.DOOR_BROKEN)
	assert_false(unit.attack.is_active())
	unit.take_turn(2)
	assert_true(unit.attack.is_active())


func test_open_detour_costs_less_than_three_breaks() -> void:
	var grid := GridMapData.new(Vector2i(5, 2), GridMapData.Cell.FLOOR)
	for x in range(1, 4):
		grid.set_cell(Vector2i(x, 0), GridMapData.Cell.DOOR_CLOSED)
	var demon := BasicDemon.new(Vector2i.ZERO, grid, PlayerState.new(Vector2i(4, 0)))
	demon.awake = true
	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i.DOWN)
