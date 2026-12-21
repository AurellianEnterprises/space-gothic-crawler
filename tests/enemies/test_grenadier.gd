extends GutTest

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var board: TelegraphBoard


func before_each() -> void:
	grid = GridMapData.new(Vector2i(13, 13), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(6, 6))
	turns = TurnManager.new()
	board = TelegraphBoard.new()


func _spawn_main(seed_value: int = 42, depth: int = 5) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func test_each_type_marks_tiles_and_lands_next_turn() -> void:
	for g_type: Grenadier.Type in Grenadier.Type.values():
		var local_board := TelegraphBoard.new()
		var knight := PlayerState.new(Vector2i(6, 6))
		var unit := Grenadier.new(Vector2i(3, 5), grid, knight, local_board, g_type, 77)
		assert_eq(unit.hp, CombatConfig.GRENADIER_HP)
		var hits := []
		var acid_batches := []
		unit.attack.hit_player.connect(func(dmg: int, _src: Vector2i) -> void: hits.append(dmg))
		unit.acid_spawned.connect(func(cells: Array[Vector2i]) -> void: acid_batches.append(cells))

		# Turn 1: marks tiles, does not move, does not damage yet.
		unit.take_turn(1)
		assert_eq(unit.cell, Vector2i(3, 5), "must not move on throw turn")
		assert_true(unit.attack.is_active())
		assert_false(local_board.active_cells().is_empty())
		assert_true(hits.is_empty())
		assert_true(acid_batches.is_empty())

		# Turn 2: lands and clears red telegraph.
		unit.take_turn(2)
		assert_false(unit.attack.is_active())
		assert_true(local_board.active_cells().is_empty())
		if g_type == Grenadier.Type.ACID:
			assert_eq(acid_batches.size(), 1)
			assert_eq(acid_batches[0].size(), CombatConfig.GRENADIER_ACID_TILES)
			assert_true(hits.is_empty())
		else:
			assert_eq(hits, [CombatConfig.GRENADIER_DAMAGE_HALF_HEARTS])


func test_off_axis_throw_through_doorway_and_over_cover_and_enemies() -> void:
	# Room on the left, hallway on the right separated by a wall with one open doorway.
	for y in grid.size.y:
		grid.set_cell(Vector2i(5, y), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(5, 5), GridMapData.Cell.DOOR_OPEN)
	# Off-axis: grenadier at (3, 4), knight at (6, 6) -> Manhattan distance 5, neither row nor col shared.
	player.cell = Vector2i(6, 6)
	var unit := Grenadier.new(Vector2i(3, 4), grid, player, board, Grenadier.Type.FIRE)
	unit.take_turn(1)
	assert_true(unit.attack.is_active(), "must lob off-axis through open doorway at Manhattan 5")
	assert_eq(board.active_cells(), [Vector2i(6, 6)] as Array[Vector2i])

	# Pillar, crate, and ally on the line do not block a throw.
	for cover_kind: GridMapData.Cover in [GridMapData.Cover.PILLAR, GridMapData.Cover.CRATE]:
		var open_grid := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
		open_grid.set_cell(Vector2i(5, 4), GridMapData.Cell.WALL)
		open_grid.cover[Vector2i(5, 4)] = cover_kind
		var local_board := TelegraphBoard.new()
		var local_turns := TurnManager.new()
		var knight := PlayerState.new(Vector2i(5, 6))
		var ally := BasicDemon.new(Vector2i(5, 5), open_grid, knight, local_turns)
		ally.register_with(local_turns)
		var lobber := Grenadier.new(Vector2i(5, 2), open_grid, knight, local_board, Grenadier.Type.FIRE)
		lobber.register_with(local_turns)
		lobber.take_turn(1)
		assert_true(lobber.attack.is_active(), "throw must arc over cover and enemies")


func test_wall_and_closed_door_block_throw_sight_and_out_of_range_waits() -> void:
	for blocker: GridMapData.Cell in [GridMapData.Cell.WALL, GridMapData.Cell.DOOR_CLOSED]:
		var blocked_grid := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
		blocked_grid.set_cell(Vector2i(5, 4), blocker)
		var local_board := TelegraphBoard.new()
		var knight := PlayerState.new(Vector2i(5, 6))
		var unit := Grenadier.new(Vector2i(5, 2), blocked_grid, knight, local_board, Grenadier.Type.FIRE)
		unit.take_turn(1)
		assert_false(unit.awake)
		assert_false(unit.attack.is_active())
		unit.awake = true
		assert_false(Grenadier.has_throw_sight(blocked_grid, unit.cell, knight.cell), "wall or closed door must block throw")
		unit.take_turn(2)
		# It may not throw from behind the blocker, so it steps; from the new tile it
		# throws in the same turn only if that tile has throwing sight (#240).
		assert_ne(unit.cell, Vector2i(5, 2))
		assert_eq(
			unit.attack.is_active(),
			Grenadier.has_throw_sight(blocked_grid, unit.cell, knight.cell)
		)

	# Manhattan distance 6 is out of range (max 5).
	player.cell = Vector2i(6, 8)
	var far := Grenadier.new(Vector2i(6, 2), grid, player, board, Grenadier.Type.FIRE)
	far.take_turn(1)
	assert_true(far.awake)
	assert_eq(far.cell, Vector2i(6, 3), "approaches into range 5")
	assert_true(far.attack.is_active(), "throws the same turn it steps within Manhattan 5 (#240)")


func test_cooldown_five_turns_survival_distance_off_axis_and_cover() -> void:
	# 1. Open arena: starts on knight's column at distance 3 -> throws on turn 1,
	# cannot throw on turns 2..6 (5 turns), moves off column and away, then throws again on turn 7.
	player.cell = Vector2i(6, 6)
	var unit := Grenadier.new(Vector2i(6, 3), grid, player, board, Grenadier.Type.FIRE)
	unit.take_turn(1)
	assert_true(unit.attack.is_active())
	assert_eq(unit.cooldown, CombatConfig.GRENADIER_COOLDOWN_TURNS)

	# Turn 2: the grenade lands. Resolving ends the turn, so it stays put,
	# but the cooldown still ticks (#240).
	unit.take_turn(2)
	assert_false(unit.attack.is_active())
	assert_eq(unit.cell, Vector2i(6, 3), "never moves on the turn its grenade lands")
	assert_eq(unit.cooldown, CombatConfig.GRENADIER_COOLDOWN_TURNS - 1)

	# Keep knight within 5 tiles on turns 3..6 so only cooldown prevents throwing.
	for turn in range(3, 7):
		unit.take_turn(turn)
		assert_false(unit.attack.is_active(), "must not throw during cooldown turn %d" % turn)
		assert_gte(NoiseBus.manhattan_distance(unit.cell, player.cell), CombatConfig.GRENADIER_MIN_DISTANCE)
		assert_ne(unit.cell.x, player.cell.x, "must step off knight's column on turn %d" % turn)
		assert_ne(unit.cell.y, player.cell.y, "must stay off knight's row on turn %d" % turn)
		# Pull knight closer (distance 4) if grenadier escaped past range 5.
		if NoiseBus.manhattan_distance(unit.cell, player.cell) > CombatConfig.GRENADIER_RANGE:
			player.cell = unit.cell + Vector2i(-2, 2)

	assert_eq(unit.cooldown, 0)
	# Ensure within range 5 for turn 7.
	player.cell = unit.cell + Vector2i(-2, 2)
	unit.take_turn(7)
	assert_true(unit.attack.is_active(), "throws again once 5-turn cooldown ends")

	# 2. Cover preference: with a pillar blocking knight's view of an adjacent safe tile,
	# grenadier steps behind cover during cooldown.
	var cover_grid := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	cover_grid.set_cell(Vector2i(4, 5), GridMapData.Cell.WALL)
	cover_grid.cover[Vector2i(4, 5)] = GridMapData.Cover.PILLAR
	var knight := PlayerState.new(Vector2i(1, 5))
	var cover_board := TelegraphBoard.new()
	var hider := Grenadier.new(Vector2i(5, 4), cover_grid, knight, cover_board, Grenadier.Type.FIRE)
	hider.take_turn(1)
	assert_true(hider.attack.is_active())
	hider.take_turn(2)
	assert_eq(hider.cell, Vector2i(5, 4), "stays put on the turn its grenade lands")
	hider.take_turn(3)
	assert_eq(hider.cell, Vector2i(5, 5), "steps behind pillar where knight's view is blocked")
	assert_false(BasicDemon.has_line_of_sight(cover_grid, knight.cell, hider.cell))


func test_adjacent_knight_makes_grenadier_step_away_instead_of_throwing() -> void:
	player.cell = Vector2i(6, 6)
	var unit := Grenadier.new(Vector2i(6, 5), grid, player, board, Grenadier.Type.FIRE)
	var hits := []
	unit.attack.hit_player.connect(func(dmg: int, _src: Vector2i) -> void: hits.append(dmg))
	unit.take_turn(1)
	assert_false(unit.attack.is_active(), "must not throw when adjacent")
	assert_true(hits.is_empty(), "must have no melee attack")
	assert_eq(NoiseBus.manhattan_distance(unit.cell, player.cell), 2, "steps away from adjacent knight")
	assert_ne(unit.cell.x, player.cell.x, "steps off knight's column when stepping away")


func test_electric_strip_follows_hallway_and_is_deterministic_in_room() -> void:
	# East-West hallway at y = 5 (walls at y = 4 and y = 6).
	var hall := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.WALL)
	for x in range(1, 10):
		hall.set_cell(Vector2i(x, 5), GridMapData.Cell.FLOOR)
	var knight := PlayerState.new(Vector2i(5, 5))
	var hall_board := TelegraphBoard.new()
	var unit := Grenadier.new(Vector2i(2, 5), hall, knight, hall_board, Grenadier.Type.ELECTRIC)
	unit.take_turn(1)
	var strip := hall_board.active_cells()
	assert_eq(strip.size(), 3)
	for tile in [Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5)]:
		assert_has(strip, tile)

	# North-South hallway at x = 5.
	var ns_hall := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.WALL)
	for y in range(1, 10):
		ns_hall.set_cell(Vector2i(5, y), GridMapData.Cell.FLOOR)
	var ns_knight := PlayerState.new(Vector2i(5, 5))
	var ns_board := TelegraphBoard.new()
	var ns_unit := Grenadier.new(Vector2i(5, 2), ns_hall, ns_knight, ns_board, Grenadier.Type.ELECTRIC)
	ns_unit.take_turn(1)
	assert_eq(ns_board.active_cells().size(), 3)
	for tile in [Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 6)]:
		assert_has(ns_board.active_cells(), tile)

	# Stepping off the strip avoids the hit; staying on another tile of the strip still hits.
	var hits := []
	ns_unit.attack.hit_player.connect(func(dmg: int, _src: Vector2i) -> void: hits.append(dmg))
	ns_knight.cell = Vector2i(5, 6)
	ns_unit.take_turn(2)
	assert_eq(hits, [1], "moving along the strip still gets hit")

	# Open room determinism: same positions repeat exact strip.
	var first_board := TelegraphBoard.new()
	var second_board := TelegraphBoard.new()
	var a := Grenadier.new(Vector2i(3, 4), grid, PlayerState.new(Vector2i(6, 6)), first_board, Grenadier.Type.ELECTRIC)
	var b := Grenadier.new(Vector2i(3, 4), grid, PlayerState.new(Vector2i(6, 6)), second_board, Grenadier.Type.ELECTRIC)
	a.take_turn(1)
	b.take_turn(1)
	assert_eq(first_board.active_cells(), second_board.active_cells())
	assert_between(first_board.active_cells().size(), 2, 3)
	assert_has(first_board.active_cells(), Vector2i(6, 6))


func test_electric_strip_near_walls_covers_one_sided_strips_in_both_orientations() -> void:
	var cases := [
		# East-West dead-ends (3-tile and 2-tile, expanding east / west)
		{
			"name": "ew_next_3",
			"open": [Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5)],
			"grenadier": Vector2i(5, 5),
			"target": Vector2i(2, 5),
			"expected": [Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5)],
		},
		{
			"name": "ew_next_2",
			"open": [Vector2i(2, 5), Vector2i(3, 5), Vector2i(2, 6), Vector2i(2, 7)],
			"grenadier": Vector2i(2, 7),
			"target": Vector2i(2, 5),
			"expected": [Vector2i(2, 5), Vector2i(2, 6), Vector2i(2, 7)],
		},
		{
			"name": "ew_next_2_only",
			"open": [Vector2i(2, 5), Vector2i(3, 5), Vector2i(3, 6), Vector2i(3, 7)],
			"grenadier": Vector2i(3, 7),
			"target": Vector2i(2, 5),
			"expected": [Vector2i(2, 5), Vector2i(3, 5)],
		},
		{
			"name": "ew_prev_3",
			"open": [Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5)],
			"grenadier": Vector2i(2, 5),
			"target": Vector2i(5, 5),
			"expected": [Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5)],
		},
		{
			"name": "ew_prev_2_only",
			"open": [Vector2i(4, 5), Vector2i(5, 5), Vector2i(4, 6), Vector2i(4, 7)],
			"grenadier": Vector2i(4, 7),
			"target": Vector2i(5, 5),
			"expected": [Vector2i(4, 5), Vector2i(5, 5)],
		},
		# North-South dead-ends (3-tile and 2-tile, expanding south / north)
		{
			"name": "ns_next_3",
			"open": [Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5)],
			"grenadier": Vector2i(5, 5),
			"target": Vector2i(5, 2),
			"expected": [Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 4)],
		},
		{
			"name": "ns_next_2_only",
			"open": [Vector2i(5, 2), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3)],
			"grenadier": Vector2i(7, 3),
			"target": Vector2i(5, 2),
			"expected": [Vector2i(5, 2), Vector2i(5, 3)],
		},
		{
			"name": "ns_prev_3",
			"open": [Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5)],
			"grenadier": Vector2i(5, 2),
			"target": Vector2i(5, 5),
			"expected": [Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5)],
		},
		{
			"name": "ns_prev_2_only",
			"open": [Vector2i(5, 4), Vector2i(5, 5), Vector2i(6, 4), Vector2i(7, 4)],
			"grenadier": Vector2i(7, 4),
			"target": Vector2i(5, 5),
			"expected": [Vector2i(5, 4), Vector2i(5, 5)],
		},
	]
	for spec: Dictionary in cases:
		var local_grid := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.WALL)
		for tile: Vector2i in spec["open"]:
			local_grid.set_cell(tile, GridMapData.Cell.FLOOR)
		var local_board := TelegraphBoard.new()
		var knight := PlayerState.new(spec["target"])
		var unit := Grenadier.new(spec["grenadier"], local_grid, knight, local_board, Grenadier.Type.ELECTRIC)
		var hits := []
		unit.attack.hit_player.connect(func(dmg: int, _src: Vector2i) -> void: hits.append(dmg))
		unit.take_turn(1)
		var strip := local_board.active_cells()
		var expected: Array = spec["expected"]
		assert_eq(strip.size(), expected.size(), "%s strip length" % spec["name"])
		for tile: Vector2i in expected:
			assert_has(strip, tile, "%s should include %s" % [spec["name"], tile])
		unit.take_turn(2)
		assert_eq(hits, [CombatConfig.GRENADIER_DAMAGE_HALF_HEARTS], "%s lands damage" % spec["name"])


func test_fire_hits_only_target_tile_and_dodging_avoids_damage() -> void:
	player.cell = Vector2i(6, 6)
	var unit := Grenadier.new(Vector2i(3, 6), grid, player, board, Grenadier.Type.FIRE)
	var hits := []
	unit.attack.hit_player.connect(func(dmg: int, _src: Vector2i) -> void: hits.append(dmg))
	unit.take_turn(1)
	assert_eq(board.active_cells(), [Vector2i(6, 6)] as Array[Vector2i])
	# Step off the tile -> no damage.
	player.cell = Vector2i(7, 6)
	unit.take_turn(2)
	assert_true(hits.is_empty())


func test_vacuum_pull_two_cardinal_tiles_not_diagonal_and_blocked_by_obstacles() -> void:
	# Pull from 1 tile and 2 tiles cardinally onto landing tile + 1 half-heart.
	for offset: Vector2i in [Vector2i.RIGHT, Vector2i.RIGHT * 2, Vector2i.UP * 2]:
		var local_board := TelegraphBoard.new()
		var knight := PlayerState.new(Vector2i(6, 6))
		var unit := Grenadier.new(Vector2i(3, 6), grid, knight, local_board, Grenadier.Type.VACUUM)
		var hits := []
		unit.attack.hit_player.connect(func(dmg: int, _src: Vector2i) -> void: hits.append(dmg))
		unit.take_turn(1)
		assert_eq(local_board.active_cells(), [Vector2i(6, 6)] as Array[Vector2i])
		knight.cell = Vector2i(6, 6) + offset
		unit.take_turn(2)
		assert_eq(knight.cell, Vector2i(6, 6), "pulled from offset %s" % offset)
		assert_eq(hits, [1], "damaged after pull from %s" % offset)

	# Diagonal and 3-tile cardinal offsets are NOT pulled.
	for safe_offset: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i.RIGHT * 3]:
		var local_board := TelegraphBoard.new()
		var knight := PlayerState.new(Vector2i(6, 6))
		var unit := Grenadier.new(Vector2i(3, 6), grid, knight, local_board, Grenadier.Type.VACUUM)
		var hits := []
		unit.attack.hit_player.connect(func(dmg: int, _src: Vector2i) -> void: hits.append(dmg))
		unit.take_turn(1)
		knight.cell = Vector2i(6, 6) + safe_offset
		unit.take_turn(2)
		assert_eq(knight.cell, Vector2i(6, 6) + safe_offset, "not pulled from %s" % safe_offset)
		assert_true(hits.is_empty())

	# Wall, closed door, and cover (pillar/crate) between knight and landing tile block pull.
	for obstacle_kind in ["wall", "door", "pillar", "crate"]:
		var obs_grid := GridMapData.new(Vector2i(13, 13), GridMapData.Cell.FLOOR)
		var local_board := TelegraphBoard.new()
		var knight := PlayerState.new(Vector2i(6, 6))
		var unit := Grenadier.new(Vector2i(3, 6), obs_grid, knight, local_board, Grenadier.Type.VACUUM)
		var hits := []
		unit.attack.hit_player.connect(func(dmg: int, _src: Vector2i) -> void: hits.append(dmg))
		unit.take_turn(1)
		match obstacle_kind:
			"wall":
				obs_grid.set_cell(Vector2i(7, 6), GridMapData.Cell.WALL)
			"door":
				obs_grid.set_cell(Vector2i(7, 6), GridMapData.Cell.DOOR_CLOSED)
			"pillar":
				obs_grid.set_cell(Vector2i(7, 6), GridMapData.Cell.WALL)
				obs_grid.cover[Vector2i(7, 6)] = GridMapData.Cover.PILLAR
			"crate":
				obs_grid.set_cell(Vector2i(7, 6), GridMapData.Cell.WALL)
				obs_grid.cover[Vector2i(7, 6)] = GridMapData.Cover.CRATE
		knight.cell = Vector2i(8, 6)
		unit.take_turn(2)
		assert_eq(knight.cell, Vector2i(8, 6), "%s must block vacuum pull" % obstacle_kind)
		assert_true(hits.is_empty())

	# Being pulled by a floor breach clears the grenadier's attack warning tied to old cell.
	var breach_board := TelegraphBoard.new()
	var knight := PlayerState.new(Vector2i(6, 6))
	var grenadier := Grenadier.new(Vector2i(3, 6), grid, knight, breach_board, Grenadier.Type.VACUUM)
	grenadier.take_turn(1)
	assert_true(grenadier.attack.is_active())
	var field := HazardField.new()
	field.add(VacuumBreach.new(Vector2i(3, 5), CombatConfig.HAZARD_OFF_TURNS))
	field.advance(knight, [grenadier], func(_d, _c): fail_test("unexpected player hit"))
	assert_eq(grenadier.cell, Vector2i(3, 5))
	assert_false(grenadier.attack.is_active())
	assert_true(breach_board.active_cells().is_empty())


func test_acid_spread_five_in_5x5_excludes_obstacles_seeded_and_lasts_three_turns() -> void:
	# Open 5x5: marks 25 tiles, picks 5 distinct seeded tiles, repeats identically for same seed.
	var spreads := []
	for replay in 2:
		var local_board := TelegraphBoard.new()
		var knight := PlayerState.new(Vector2i(6, 6))
		var unit := Grenadier.new(Vector2i(2, 6), grid, knight, local_board, Grenadier.Type.ACID, 12345)
		var spawned: Array[Vector2i] = []
		unit.acid_spawned.connect(func(cells: Array[Vector2i]) -> void: spawned.assign(cells))
		unit.take_turn(1)
		assert_eq(local_board.active_cells().size(), 25, "marks full 5x5 square")
		unit.take_turn(2)
		assert_eq(spawned.size(), 5)
		for tile in spawned:
			assert_lte(absi(tile.x - 6), 2)
			assert_lte(absi(tile.y - 6), 2)
		spreads.append(spawned)
	assert_eq(spreads[0], spreads[1], "same seed and actions repeat exact spread")

	# Center tile is not guaranteed to be chosen across seeds.
	var center_omitted := false
	for seed_val in range(1, 40):
		var local_board := TelegraphBoard.new()
		var knight := PlayerState.new(Vector2i(6, 6))
		var unit := Grenadier.new(Vector2i(2, 6), grid, knight, local_board, Grenadier.Type.ACID, seed_val)
		var spawned: Array[Vector2i] = []
		unit.acid_spawned.connect(func(cells: Array[Vector2i]) -> void: spawned.assign(cells))
		unit.take_turn(1)
		unit.take_turn(2)
		if not spawned.has(Vector2i(6, 6)):
			center_omitted = true
			break
	assert_true(center_omitted, "center tile must not be guaranteed")

	# Walls, closed doors, and cover cannot hold acid; fewer than 5 valid tiles -> only those get acid.
	var tight := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.WALL)
	var valid_cells: Array[Vector2i] = [Vector2i(5, 5), Vector2i(6, 5), Vector2i(4, 5)]
	for c in valid_cells:
		tight.set_cell(c, GridMapData.Cell.FLOOR)
	# Also give grenadier a spot outside the 5x5 square with open doorway sight.
	tight.set_cell(Vector2i(2, 5), GridMapData.Cell.FLOOR)
	tight.set_cell(Vector2i(3, 5), GridMapData.Cell.DOOR_OPEN)
	# Add closed door and cover inside the 5x5 square.
	tight.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_CLOSED)
	tight.set_cell(Vector2i(5, 6), GridMapData.Cell.WALL)
	tight.cover[Vector2i(5, 6)] = GridMapData.Cover.CRATE
	var tight_board := TelegraphBoard.new()
	var tight_knight := PlayerState.new(Vector2i(5, 5))
	var tight_unit := Grenadier.new(Vector2i(2, 5), tight, tight_knight, tight_board, Grenadier.Type.ACID, 99)
	var tight_spawned: Array[Vector2i] = []
	tight_unit.acid_spawned.connect(func(cells: Array[Vector2i]) -> void: tight_spawned.assign(cells))
	tight_unit.take_turn(1)
	assert_false(tight_board.active_cells().has(Vector2i(5, 4)), "closed door is not marked")
	# Opening an unmarked door between throw and landing must not let acid spill onto it.
	tight.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_OPEN)
	tight_unit.take_turn(2)
	# (3, 5) is open door at dx=-2 so total marked in 5x5 is 4 (< 5): (3,5), (4,5), (5,5), (6,5).
	assert_eq(tight_spawned.size(), 4)
	assert_false(tight_spawned.has(Vector2i(5, 4)), "unmarked door opened mid-flight cannot receive acid")
	assert_false(tight_spawned.has(Vector2i(5, 6)), "cover cannot hold acid")
	for tile in tight_spawned:
		assert_true(tight.is_walkable(tile))

	# Closing a marked open door between throw and landing filters it out as no longer eligible.
	tight.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_CLOSED)
	var close_board := TelegraphBoard.new()
	var close_knight := PlayerState.new(Vector2i(5, 5))
	var close_unit := Grenadier.new(Vector2i(2, 5), tight, close_knight, close_board, Grenadier.Type.ACID, 99)
	var close_spawned: Array[Vector2i] = []
	close_unit.acid_spawned.connect(func(cells: Array[Vector2i]) -> void: close_spawned.assign(cells))
	close_unit.take_turn(1)
	assert_true(close_board.active_cells().has(Vector2i(3, 5)), "open door was marked")
	tight.set_cell(Vector2i(3, 5), GridMapData.Cell.DOOR_CLOSED)
	close_unit.take_turn(2)
	assert_eq(close_spawned.size(), 3)
	assert_false(close_spawned.has(Vector2i(3, 5)), "closed door cannot hold acid even if previously marked")

	# Acid pools last 3 turns and hurt only the knight at end of turn.
	var field := HazardField.new()
	for tile in spreads[0]:
		field.add(AcidPool.new(tile))
	var acid_tile: Vector2i = spreads[0][0]
	var victim := PlayerState.new(acid_tile)
	var bystander := BasicDemon.new(acid_tile, grid, victim)
	var hits := []
	for tick in 3:
		assert_true(field.is_dangerous(acid_tile))
		field.advance(victim, [bystander], func(dmg: int, _c: Vector2i) -> void: hits.append(dmg))
	assert_false(field.is_dangerous(acid_tile))
	assert_eq(hits, [1, 1, 1])
	assert_eq(bystander.hp, CombatConfig.BASIC_DEMON_HP)


func test_grenades_hurt_only_knight_not_other_enemies() -> void:
	for g_type: Grenadier.Type in Grenadier.Type.values():
		var local_board := TelegraphBoard.new()
		var local_turns := TurnManager.new()
		var knight := PlayerState.new(Vector2i(6, 6))
		var ally := BasicDemon.new(Vector2i(6, 5), grid, knight, local_turns)
		ally.register_with(local_turns)
		var unit := Grenadier.new(Vector2i(3, 6), grid, knight, local_board, g_type, 55)
		unit.register_with(local_turns)
		var field := HazardField.new()
		unit.acid_spawned.connect(func(cells: Array[Vector2i]) -> void:
			for tile in cells:
				field.add(AcidPool.new(tile))
		)
		unit.take_turn(1)
		knight.cell = Vector2i(10, 10)
		var ally_hp := ally.hp
		var ally_cell := ally.cell
		unit.take_turn(2)
		field.advance(knight, [ally, unit], func(_d, _c) -> void: pass)
		assert_eq(ally.hp, ally_hp, "type %d must not hurt ally" % g_type)
		assert_eq(ally.cell, ally_cell, "type %d must not pull ally" % g_type)


func test_midfloor_save_and_reload_keeps_pending_grenade_cooldown_and_acid() -> void:
	var source := _spawn_main(42, 5)
	var grenadier: Grenadier
	for enemy in source.enemies:
		if enemy is Grenadier:
			grenadier = enemy
			break
	assert_not_null(grenadier)
	# Switch to acid grenadier in an open spot inside the start room to test pending + cooldown + acid.
	var origin: Vector2i = source.floor_data.start_cell
	var room: Rect2i = source.floor_data.rooms[0]
	var spot := Vector2i(-1, -1)
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var c := Vector2i(x, y)
			var d := NoiseBus.manhattan_distance(c, origin)
			if d >= 2 and d <= 5 and source.floor_data.grid.is_walkable(c):
				spot = c
				break
		if spot != Vector2i(-1, -1):
			break
	assert_ne(spot, Vector2i(-1, -1))
	grenadier.grenade_type = Grenadier.Type.ACID
	grenadier.cell = spot
	grenadier.awake = true
	for other in source.enemies:
		if other != grenadier:
			other.awake = other is SwarmUnit

	# Turn 1: throws acid grenade, enters 5-turn cooldown.
	assert_true(source.turns.submit_action(TurnAction.wait()))
	assert_true(grenadier.attack.is_active())
	assert_eq(grenadier.cooldown, CombatConfig.GRENADIER_COOLDOWN_TURNS)
	var pending_snap := RunSnapshot.capture(source)
	var target := _spawn_main(1, 1)
	assert_eq(target.resume_from(JSON.parse_string(JSON.stringify(pending_snap))), OK)
	assert_eq(RunSnapshot.capture(target), pending_snap)
	assert_eq(target.telegraph_board.active_cells(), source.telegraph_board.active_cells())

	# Turn 2: grenade lands identically on both scenes, leaving identical acid pools and cooldown = 4.
	assert_true(source.turns.submit_action(TurnAction.wait()))
	assert_true(target.turns.submit_action(TurnAction.wait()))
	var after_land_source := RunSnapshot.capture(source)
	var after_land_target := RunSnapshot.capture(target)
	assert_eq(after_land_target, after_land_source)
	assert_true(after_land_source.has("acid_pools"))
	assert_gt(after_land_source.acid_pools.size(), 1)

	# Reload again with acid pools + cooldown = 4 intact.
	var target2 := _spawn_main(2, 1)
	assert_eq(target2.resume_from(JSON.parse_string(JSON.stringify(after_land_source))), OK)
	assert_eq(RunSnapshot.capture(target2), after_land_source)

	# Invalid grenadier payloads are rejected cleanly.
	for bad_mutation in [
		func(row: Dictionary) -> void: row.grenade_type = "spike",
		func(row: Dictionary) -> void: row.cooldown = -1,
		func(row: Dictionary) -> void: row.cooldown = CombatConfig.GRENADIER_COOLDOWN_TURNS + 1,
		func(row: Dictionary) -> void: row.target = [],
	]:
		var bad := pending_snap.duplicate(true)
		for row in bad.enemies:
			if row.kind == "grenadier":
				bad_mutation.call(row)
		assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)

	# A valid grenadier row on a floor earlier than GRENADIER_FIRST_FLOOR is rejected.
	var early_scene := _spawn_main(42, 1)
	var early_snap := RunSnapshot.capture(early_scene)
	var early_occupied := {Vector2i(early_snap.cell[0], early_snap.cell[1]): true}
	for row in early_snap.enemies:
		early_occupied[Vector2i(row.cell[0], row.cell[1])] = true
	var free_cell := Vector2i(-1, -1)
	var early_room: Rect2i = early_scene.floor_data.rooms[0]
	for y in range(early_room.position.y, early_room.end.y):
		for x in range(early_room.position.x, early_room.end.x):
			var c := Vector2i(x, y)
			if early_scene.floor_data.grid.is_walkable(c) and not early_occupied.has(c):
				free_cell = c
				break
		if free_cell != Vector2i(-1, -1):
			break
	assert_ne(free_cell, Vector2i(-1, -1))
	early_snap.enemies.append({
		"kind": "grenadier",
		"grenade_type": "fire",
		"cell": [free_cell.x, free_cell.y],
		"hp": CombatConfig.GRENADIER_HP,
		"facing": Facing.Dir.SOUTH,
		"awake": false,
		"tier": RewardConfig.Tier.NORMAL,
		"group": -1,
		"cooldown": 0,
		"target": [],
		"warning": {},
	})
	assert_eq(RunSnapshot.validate(early_snap), ERR_INVALID_DATA)
	assert_eq(early_scene.resume_from(early_snap), ERR_INVALID_DATA)


func test_spawns_from_floor_four_deterministically_with_distinct_placeholder_art() -> void:
	var seen_types := {}
	for run_seed in [1, 7, 42, 99, 321, 777]:
		for depth in range(1, 11):
			var data := FloorGenerator.generate(run_seed, depth)
			var roster := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new()
			)
			var replay := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new()
			)
			var grenadiers := roster.filter(func(e: DamageableEntity) -> bool: return e is Grenadier)
			assert_eq(grenadiers.size(), EnemySpawner.composition_plan(run_seed, depth).grenadier_count)
			if depth < CombatConfig.GRENADIER_FIRST_FLOOR:
				assert_true(grenadiers.is_empty())
			for i in roster.size():
				assert_eq(roster[i].cell, replay[i].cell)
				if roster[i] is Grenadier:
					var g := roster[i] as Grenadier
					assert_eq(g.grenade_type, (replay[i] as Grenadier).grenade_type)
					seen_types[g.grenade_type] = true
					assert_false(data.rooms[0].has_point(g.cell))
					assert_ne(data.altar_room.get_center(), g.cell)
					assert_ne(data.upgrade_table_room.get_center(), g.cell)
					assert_ne(data.elevator_cell, g.cell)
	assert_eq(seen_types.size(), 4, "all four grenadier types must appear across seeds")

	# Placeholder textures exist, are distinct from each other and from the olive ranged unit.
	var textures := [
		WorldConfig.GRENADIER_ELECTRIC_TEXTURE,
		WorldConfig.GRENADIER_FIRE_TEXTURE,
		WorldConfig.GRENADIER_VACUUM_TEXTURE,
		WorldConfig.GRENADIER_ACID_TEXTURE,
	]
	for path in textures:
		assert_ne(path, WorldConfig.RANGED_UNIT_TEXTURE)
		assert_not_null(load(path))
