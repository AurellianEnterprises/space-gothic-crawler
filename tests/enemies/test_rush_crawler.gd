extends GutTest
## Unit, spawner, determinism and scene tests for RushCrawler (#86).

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var board: TelegraphBoard


func before_each() -> void:
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	for x in 11:
		grid.set_cell(Vector2i(x, 0), GridMapData.Cell.WALL)
		grid.set_cell(Vector2i(x, 10), GridMapData.Cell.WALL)
	for y in 11:
		grid.set_cell(Vector2i(0, y), GridMapData.Cell.WALL)
		grid.set_cell(Vector2i(10, y), GridMapData.Cell.WALL)
	player = PlayerState.new(Vector2i(5, 5), Facing.Dir.NORTH)
	turns = TurnManager.new()
	board = TelegraphBoard.new()


func _make_crawler(start_cell: Vector2i, awake: bool = true) -> RushCrawler:
	var crawler := RushCrawler.new(start_cell, grid, player, board, turns)
	crawler.awake = awake
	crawler.register_with(turns)
	return crawler


func test_pause_with_two_empty_tiles_then_jump_hits_stationary_knight() -> void:
	var crawler := _make_crawler(Vector2i(2, 5))
	var hits: Array[Dictionary] = []
	crawler.attacked_player.connect(func(_c, dmg, from_cell, from_dir) -> void:
		hits.append({"dmg": dmg, "from": from_cell, "dir": from_dir})
	)

	# Turn 1: 2 empty tiles (3,5) and (4,5) between crawler (2,5) and knight (5,5).
	# Crawler stops, pauses, marks (3,5), (4,5), (5,5) red, and does not move or hit.
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_true(crawler.paused)
	assert_eq(crawler.cell, Vector2i(2, 5))
	assert_eq(crawler.facing, Facing.Dir.EAST)
	assert_true(hits.is_empty())
	var red := board.active_cells()
	assert_eq(red.size(), 3)
	assert_has(red, Vector2i(3, 5))
	assert_has(red, Vector2i(4, 5))
	assert_has(red, Vector2i(5, 5))

	# Turn 2: knight stayed on (5,5). Crawler jumps to (4,5) and hits from the west.
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_false(crawler.paused)
	assert_eq(crawler.cell, Vector2i(4, 5))
	assert_true(board.active_cells().is_empty())
	assert_eq(hits.size(), 1)
	assert_eq(hits[0]["dmg"], CombatConfig.RUSH_CRAWLER_DAMAGE_HALF_HEARTS)
	assert_eq(hits[0]["from"], Vector2i(4, 5))
	assert_eq(hits[0]["dir"], Facing.Dir.WEST)


func test_jump_misses_when_knight_steps_aside_and_cannot_double_jump() -> void:
	var crawler := _make_crawler(Vector2i(2, 5))
	var hits: Array = []
	crawler.attacked_player.connect(func(_c, dmg, _f, _d) -> void: hits.append(dmg))

	# Turn 1: pause toward (5, 5).
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_true(crawler.paused)

	# Turn 2: knight sidesteps to (5, 4); crawler lands on (4, 5) and misses.
	var movement := PlayerMovement.new(grid, player, turns)
	assert_true(movement.try_move(Facing.Dir.NORTH))
	assert_eq(player.cell, Vector2i(5, 4))
	assert_true(crawler.paused)
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_eq(crawler.cell, Vector2i(4, 5))
	assert_false(crawler.paused)
	assert_true(board.active_cells().is_empty())
	assert_true(hits.is_empty(), "sidestepping must dodge the jump")

	# Turn 3: knight moves to (7, 5) (2 empty tiles from (4,5) -> (5,5), (6,5)).
	# Crawler must pause again before it can jump a second time.
	player.cell = Vector2i(7, 5)
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_true(crawler.paused)
	assert_eq(crawler.cell, Vector2i(4, 5))
	assert_true(hits.is_empty())


func test_one_empty_tile_or_unaligned_does_not_pause_or_jump() -> void:
	# Only 1 empty tile (4,5) between crawler (3,5) and knight (5,5).
	var crawler := _make_crawler(Vector2i(3, 5))
	var hits: Array = []
	crawler.attacked_player.connect(func(_c, dmg, _f, _d) -> void: hits.append(dmg))

	assert_true(turns.submit_action(TurnAction.wait()))
	assert_false(crawler.paused)
	assert_true(board.active_cells().is_empty())
	# Steps one cell cardinally (to (4,5), adjacent to knight) and attacks that turn (#240).
	assert_eq(absi(crawler.cell.x - 3) + absi(crawler.cell.y - 5), 1)
	assert_eq(crawler.cell, Vector2i(4, 5))
	assert_eq(hits.size(), 1, "a step next to the knight attacks in the same turn")

	# Unaligned crawler at (2, 4) steps one tile to setup cell (2, 5) and crouches that
	# same turn (#240), then jumps on its next turn.
	var diag := _make_crawler(Vector2i(2, 4))
	player.cell = Vector2i(5, 5)
	crawler.take_damage(99)
	hits.clear()
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_eq(diag.cell, Vector2i(2, 5))
	assert_true(diag.paused)
	assert_eq(diag.facing, Facing.Dir.EAST)
	assert_eq(board.active_cells().size(), 3)
	assert_has(board.active_cells(), Vector2i(5, 5))
	var diag_hits: Array = []
	diag.attacked_player.connect(func(_c, dmg, _f, _d) -> void: diag_hits.append(dmg))
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_eq(diag.cell, Vector2i(4, 5))
	assert_false(diag.paused)
	assert_eq(diag_hits.size(), 1)


func test_adjacent_at_turn_start_attacks_normally_and_never_diagonally() -> void:
	var diag := _make_crawler(Vector2i(4, 4))
	var hits: Array = []
	diag.attacked_player.connect(func(_c, dmg, _f, _d) -> void: hits.append(dmg))

	# Diagonal to knight (5,5): never attacks diagonally, so it steps one cell first,
	# then attacks from the new cardinal cell in the same turn (#240).
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_eq(absi(diag.cell.x - 4) + absi(diag.cell.y - 4), 1)
	assert_ne(diag.cell, player.cell)
	assert_eq(hits.size(), 1)

	# Now cardinally adjacent to (5,5): attacks in place without moving or pausing.
	var adj_cell := diag.cell
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_eq(diag.cell, adj_cell)
	assert_false(diag.paused)
	assert_eq(hits.size(), 2)


func test_blocked_landing_tile_holds_pause_and_knight_cell_is_never_entered() -> void:
	var crawler := _make_crawler(Vector2i(2, 5))
	var blocker := BasicDemon.new(Vector2i(4, 4), grid, player, turns)
	blocker.register_with(turns)
	blocker.awake = false

	# Turn 1: crawler pauses targeting (5,5) with landing (4,5).
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_true(crawler.paused)

	# Move blocker onto the landing tile (4,5): crawler must stay paused and keep red tiles.
	blocker.cell = Vector2i(4, 5)
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_true(crawler.paused)
	assert_eq(crawler.cell, Vector2i(2, 5))
	assert_has(board.active_cells(), Vector2i(4, 5))

	# Clear blocker, then knight steps directly onto the landing tile (4,5).
	# Crawler must never enter the knight's cell.
	blocker.take_damage(99)
	player.cell = Vector2i(4, 5)
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_ne(crawler.cell, player.cell)
	assert_false(crawler.paused)
	assert_true(board.active_cells().is_empty())


func test_pause_cancelled_by_kill_shove_or_external_move() -> void:
	# Kill cancels pause and clears red tiles.
	var c1 := _make_crawler(Vector2i(2, 5))
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_true(c1.paused)
	assert_false(board.active_cells().is_empty())
	c1.take_damage(1)
	assert_false(c1.is_alive())
	assert_false(c1.paused)
	assert_true(board.active_cells().is_empty())

	# Shove cancels pause and interrupts the turn.
	var c2 := _make_crawler(Vector2i(2, 5))
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_true(c2.paused)
	c2.cell = Vector2i(1, 5)
	c2.on_shoved()
	assert_false(c2.paused)
	assert_true(board.active_cells().is_empty())
	c2.take_damage(1)

	# External movement without on_shoved also cancels the remembered pause before jumping.
	var c3 := _make_crawler(Vector2i(2, 5))
	assert_true(turns.submit_action(TurnAction.wait()))
	assert_true(c3.paused)
	c3.cell = Vector2i(2, 6)
	assert_true(turns.submit_action(TurnAction.wait()))
	# The old crouch is dropped (no jump); it steps back to (2, 5) and crouches anew there (#240).
	assert_ne(c3.cell, Vector2i(4, 5))
	assert_eq(c3.cell, Vector2i(2, 5))
	assert_true(c3.paused)
	assert_eq(c3.jump_landing_cell(), Vector2i(4, 5))


func test_spawner_respects_first_floor_exclusions_determinism_and_existing_placements() -> void:
	# Before RUSH_FIRST_FLOOR (floors 1..2), no rush crawlers spawn.
	for depth in range(1, CombatConfig.RUSH_FIRST_FLOOR):
		var floor_data := FloorGenerator.generate(42, depth)
		assert_true(RushCrawlerSpawner.choose_spawn_cells(floor_data, 42, depth).is_empty())

	# From RUSH_FIRST_FLOOR onward: deterministic pack of RUSH_PACK_SIZE, excluded rooms avoided,
	# and every earlier enemy's spawn cell is unchanged.
	for seed_value in [7, 42, 1337]:
		for depth in [4, 6, CombatConfig.BOSS_FLOOR]:
			var data := FloorGenerator.generate(seed_value, depth)
			var occupied: Array[Vector2i] = []
			var expected_demons := EnemySpawner.choose_spawn_cells(data, seed_value, depth)
			occupied.append_array(expected_demons)
			var expected_swarms: Array[Vector2i] = []
			var placed := EnemySpawner.spawn_basic_demons(data, seed_value, depth, PlayerState.new(data.start_cell))
			for g in SwarmSpawner.choose_spawn_groups(data, seed_value, depth, occupied, placed):
				for c: Vector2i in g:
					expected_swarms.append(c)
					occupied.append(c)
			data.demon_packs = false
			var expected_ranged := RangedUnitSpawner.choose_spawn_cells(
				data, seed_value, depth, occupied, CombatConfig.ranged_count_for_floor(depth - 1)
			)
			occupied.append_array(expected_ranged)
			var expected_warden := MinibossSpawner.choose_spawn_cell(data, seed_value, depth, occupied)
			if expected_warden != MinibossSpawner.NO_CELL:
				occupied.append(expected_warden)
			var expected_boss := BossSpawner.choose_spawn_cell(data, seed_value, depth, occupied)
			if expected_boss != BossSpawner.NO_CELL:
				occupied.append(expected_boss)

			var rush_cells := RushCrawlerSpawner.choose_spawn_cells(data, seed_value, depth, occupied)
			assert_eq(rush_cells, RushCrawlerSpawner.choose_spawn_cells(data, seed_value, depth, occupied))
			assert_eq(rush_cells.size(), CombatConfig.RUSH_PACK_SIZE)

			var start_room := data.rooms[0]
			var beacon_room := BossSpawner.beacon_room(data)
			for cell in rush_cells:
				assert_true(data.grid.is_walkable(cell))
				assert_false(occupied.has(cell), "must not overlap existing enemies")
				assert_false(start_room.has_point(cell), "must not spawn in start room")
				assert_false(data.altar_room.has_point(cell), "must not spawn in altar room")
				assert_false(data.upgrade_table_room.has_point(cell), "must not spawn in upgrade table room")
				assert_false(beacon_room.has_point(cell), "must not spawn in elevator/beacon room")

			# Verify EnemySpawner.initial_roster keeps all earlier placements identical.
			var roster := EnemySpawner.initial_roster(
				data, seed_value, depth, PlayerState.new(data.start_cell), TelegraphBoard.new()
			)
			var demons: Array[Vector2i] = []
			var swarms: Array[Vector2i] = []
			var ranged: Array[Vector2i] = []
			var crawlers: Array[Vector2i] = []
			var warden_cell := MinibossSpawner.NO_CELL
			var boss_cell := BossSpawner.NO_CELL
			for e in roster:
				if e is BasicDemon and not e is Carrier and not e is Elite and not e is SlowSwipe:
					demons.append(e.cell)
				elif e is SwarmUnit:
					swarms.append(e.cell)
				elif e is RangedUnit:
					ranged.append(e.cell)
				elif e is Miniboss:
					warden_cell = e.cell
				elif e is FinalBoss:
					boss_cell = e.cell
				elif e is RushCrawler:
					crawlers.append(e.cell)
			assert_eq(demons, expected_demons)
			assert_eq(swarms, expected_swarms)
			assert_eq(ranged, expected_ranged)
			assert_eq(warden_cell, expected_warden)
			assert_eq(boss_cell, expected_boss)
			assert_eq(crawlers, rush_cells)


func test_scene_view_crouch_one_hit_kill_currency_and_sanctify() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = 42
	main.floor_index = CombatConfig.RUSH_FIRST_FLOOR
	viewport.add_child(main)

	var crawlers: Array[RushCrawler] = []
	for enemy in main.enemies:
		if enemy is RushCrawler:
			crawlers.append(enemy)
	assert_eq(crawlers.size(), 2 * EnemySpawner.composition_plan(42, main.floor_index).rush_packs)

	# Verify view art size and idle texture.
	var first: RushCrawler = crawlers[0]
	var view: RushView = main._enemy_views[first]
	assert_true(view is RushView)
	assert_eq(view.texture.get_size(), Vector2(WorldConfig.TILE_SIZE, WorldConfig.TILE_SIZE))
	assert_eq(view.texture.resource_path, WorldConfig.RUSH_CRAWLER_TEXTURE)

	# Set up a clear 2-tile gap line and watch view switch to crouch + red tiles.
	var origin: Vector2i = main.floor_data.rooms[0].position
	for i in 4:
		main.floor_data.grid.set_cell(origin + Vector2i(i, 0), GridMapData.Cell.FLOOR)
	for other in main.enemies:
		if other != first:
			other.awake = false
			if other.cell.y == origin.y:
				other.cell = main.floor_data.upgrade_table_room.get_center()
	main.player.cell = origin + Vector2i(3, 0)
	main.player.facing = Facing.Dir.WEST
	first.cell = origin
	first.awake = true

	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(first.paused)
	assert_eq(view.texture.resource_path, WorldConfig.RUSH_CRAWLER_CROUCH_TEXTURE)
	assert_has(main.telegraph_board.active_cells(), main.player.cell)

	# One ranged shot kills it, awards normal currency, and clears its red tiles.
	assert_true(main.attacks.try_ranged())
	assert_false(first.is_alive())
	assert_eq(main.currency.total, RewardConfig.NORMAL_KILL_CURRENCY)
	assert_true(main.telegraph_board.active_cells().is_empty())

	# Remaining crawlers count toward floor clear (demonstration demon stays menacing until
	# all normal enemies including rush crawlers are gone) and sanctifying dusts them and
	# cancels any active crawler pause.
	var second: RushCrawler = crawlers[1]
	second.cell = origin
	second.awake = true
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(second.paused)
	assert_false(main.telegraph_board.active_cells().is_empty())

	main.player.cell = main.floor_data.altar_room.get_center()
	assert_true(main._try_plant_cross())
	assert_false(main.enemies.any(func(e: DamageableEntity) -> bool: return e is RushCrawler))
	assert_true(main.telegraph_board.active_cells().is_empty())
	assert_eq(main.currency.total, RewardConfig.NORMAL_KILL_CURRENCY, "dusting awards no currency")


func test_same_seed_and_inputs_replay_deterministically() -> void:
	var traces: Array = []
	for _run in 2:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1080, 1920)
		add_child_autofree(viewport)
		var main: Node2D = load("res://scenes/main.tscn").instantiate()
		main.run_seed = 99
		main.floor_index = CombatConfig.RUSH_FIRST_FLOOR
		viewport.add_child(main)
		var crawler: RushCrawler
		for e in main.enemies:
			if e is RushCrawler:
				crawler = e
				break
		var origin: Vector2i = main.floor_data.rooms[0].position
		for i in 4:
			main.floor_data.grid.set_cell(origin + Vector2i(i, 0), GridMapData.Cell.FLOOR)
		main.player.cell = origin + Vector2i(3, 0)
		crawler.cell = origin
		crawler.awake = true
		var trace := []
		for _step in 4:
			main.turns.submit_action(TurnAction.wait())
			trace.append([crawler.cell, crawler.paused, main.health.half_hearts])
		traces.append(trace)
		viewport.free()
	assert_eq(traces[0], traces[1])
