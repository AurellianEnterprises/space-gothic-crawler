extends GutTest

const ROOM := Rect2i(3, 3, 5, 5) # Cells 3..7 on both axes, table at (5, 5).
const TABLE := Vector2i(5, 5)

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var board: TelegraphBoard
var warden: Miniboss


func before_each() -> void:
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(5, 9))
	turns = TurnManager.new()
	board = TelegraphBoard.new()
	_add_warden(Vector2i(5, 3))


func _add_warden(cell: Vector2i) -> void:
	if warden != null:
		turns.unregister_actor(warden)
	warden = Miniboss.new(cell, grid, player, board, ROOM)
	warden.register_with(turns)
	watch_signals(warden.attack)


func _wait() -> void:
	turns.submit_action(TurnAction.wait())


func test_sleeps_until_it_sees_the_knight_and_stays_awake() -> void:
	for x in 11:
		grid.set_cell(Vector2i(x, 8), GridMapData.Cell.WALL)
	for i in 4:
		_wait()
	assert_false(warden.awake)
	assert_eq(warden.cell, Vector2i(5, 3))
	grid.set_cell(Vector2i(5, 8), GridMapData.Cell.DOOR_OPEN)
	_wait()
	assert_true(warden.awake)
	grid.set_cell(Vector2i(5, 8), GridMapData.Cell.DOOR_CLOSED)
	_wait()
	assert_true(warden.awake)


func test_moves_at_most_every_second_turn_around_the_table() -> void:
	player.cell = Vector2i(5, 7)
	var cells: Array[Vector2i] = []
	for i in 6:
		_wait()
		cells.append(warden.cell)
	# Going around the table, every route is equally short and east comes first.
	assert_eq(cells, [
		Vector2i(6, 3), Vector2i(6, 3), Vector2i(6, 4), Vector2i(6, 4), Vector2i(6, 5), Vector2i(6, 5)
	] as Array[Vector2i])
	assert_eq(warden.facing, Facing.Dir.SOUTH)


func test_never_leaves_the_room_or_enters_taken_cells() -> void:
	var knight_cells: Array[Vector2i] = [
		Vector2i(5, 9), Vector2i(1, 5), Vector2i(9, 1), TABLE, Vector2i(3, 7), Vector2i(8, 5)
	]
	var demon := BasicDemon.new(Vector2i(4, 4), grid, player, turns)
	turns.register_actor(demon)
	demon.on_shoved()
	var last_move := -10
	for turn in range(1, 61):
		player.cell = knight_cells[(turn / 10) % knight_cells.size()]
		if player.cell == warden.cell:
			continue
		var before := warden.cell
		var attacking := warden.attack.is_active()
		warden.take_turn(turn)
		assert_true(ROOM.has_point(warden.cell))
		assert_false(warden.cell in [TABLE, player.cell, demon.cell])
		if warden.cell != before:
			assert_gte(turn - last_move, CombatConfig.MINIBOSS_MOVE_EVERY_N_TURNS)
			# Move, then act (#240): it may warn after moving, but never moves on a resolve turn.
			assert_false(attacking, "never moves while a warning resolves")
			last_move = turn
	assert_gt(last_move, 0)


func test_waits_at_the_edge_when_the_knight_is_outside() -> void:
	warden.cell = Vector2i(5, 7)
	for i in 4:
		_wait()
	assert_true(warden.awake)
	assert_eq(warden.cell, Vector2i(5, 7))


func test_waits_when_another_actor_blocks_the_only_way() -> void:
	player.cell = Vector2i(7, 7)
	warden.cell = Vector2i(3, 3)
	for cell in [Vector2i(4, 3), Vector2i(3, 4)]:
		var dummy := BasicDemon.new(cell, GridMapData.new(Vector2i.ZERO), player)
		turns.register_actor(dummy)
	warden.take_turn(1)
	assert_true(warden.awake)
	assert_eq(warden.cell, Vector2i(3, 3))


func test_slam_locks_the_arc_then_hits_a_knight_who_stays() -> void:
	for side in [Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4)]:
		_add_warden(Vector2i(5, 3))
		player.cell = side
		_wait()
		var locked := board.active_cells()
		locked.sort()
		assert_eq(locked, [Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4)] as Array[Vector2i])
		assert_signal_not_emitted(warden.attack, "hit_player")
		_wait()
		assert_signal_emit_count(warden.attack, "hit_player", 1)
		assert_eq(get_signal_parameters(warden.attack, "hit_player")[0], 2)
		assert_true(board.active_cells().is_empty())
		assert_eq(warden.cell, Vector2i(5, 3))


func test_stepping_out_of_the_arc_dodges() -> void:
	player.cell = Vector2i(6, 4)
	_wait()
	player.cell = Vector2i(6, 3)
	_wait()
	assert_signal_not_emitted(warden.attack, "hit_player")
	assert_true(board.active_cells().is_empty())
	assert_eq(warden.facing, Facing.Dir.SOUTH, "the dodge still spent its turn")
	_wait()
	assert_eq(warden.facing, Facing.Dir.EAST)


func test_turns_to_face_a_flanking_knight_before_attacking() -> void:
	var sides := {
		Facing.Dir.NORTH: Vector2i.UP, Facing.Dir.EAST: Vector2i.RIGHT, Facing.Dir.WEST: Vector2i.LEFT
	}
	for dir: Facing.Dir in sides:
		_add_warden(Vector2i(4, 4))
		player.cell = warden.cell + sides[dir]
		_wait()
		assert_eq(warden.facing, dir)
		assert_eq(warden.cell, Vector2i(4, 4))
		assert_false(warden.attack.is_active())
		_wait()
		assert_true(warden.attack.is_active())
		warden.attack.cancel()


func test_three_melee_hits_kill_it_and_cancel_its_warning() -> void:
	player.cell = Vector2i(5, 4)
	var attacks := PlayerAttacks.new(grid, player, turns, [warden])
	attacks.try_melee()
	assert_true(warden.attack.is_active())
	assert_eq(warden.hp, 8)
	attacks.try_melee()
	assert_eq(warden.hp, 4)
	_wait()
	assert_true(warden.attack.is_active())
	attacks.try_melee()
	assert_false(warden.is_alive())
	assert_true(board.active_cells().is_empty())
	assert_false(turns.get_actors().has(warden))
	assert_false(warden.blocks_cell(warden.cell))


func test_shove_does_nothing() -> void:
	player.cell = Vector2i(5, 4)
	_wait()
	assert_false(ShoveAbility.new().use(grid, player, [warden]))
	assert_eq(warden.cell, Vector2i(5, 3))
	assert_true(warden.attack.is_active())


func test_one_seeded_free_cell_in_the_table_room_on_every_floor() -> void:
	for run_seed in range(1, 101):
		for depth in range(CombatConfig.MINIBOSS_FIRST_FLOOR, 11):
			var data := FloorGenerator.generate(run_seed, depth)
			var taken := _other_spawns(data, run_seed, depth)
			var cell := MinibossSpawner.choose_spawn_cell(data, run_seed, depth, taken)
			if (not data.upgrade_table_room.has_point(cell) or taken.has(cell)
					or cell == data.upgrade_table_room.get_center()
					or not data.grid.is_walkable(cell)
					or cell != MinibossSpawner.choose_spawn_cell(data, run_seed, depth, taken)
					or taken != _other_spawns(data, run_seed, depth)):
				fail_test("seed %d floor %d picked %s" % [run_seed, depth, cell])
	pass_test("checked 1000 floors")


func test_a_full_room_or_an_earlier_floor_has_no_warden() -> void:
	var data := FloorGenerator.generate(1, 1)
	var taken: Array[Vector2i] = []
	for y in data.grid.size.y:
		for x in data.grid.size.x:
			taken.append(Vector2i(x, y))
	assert_eq(MinibossSpawner.choose_spawn_cell(data, 1, 1, taken), MinibossSpawner.NO_CELL)
	assert_eq(
		MinibossSpawner.choose_spawn_cell(data, 1, CombatConfig.MINIBOSS_FIRST_FLOOR - 1, []),
		MinibossSpawner.NO_CELL
	)


func _other_spawns(data: FloorData, run_seed: int, depth: int) -> Array[Vector2i]:
	var cells := EnemySpawner.choose_spawn_cells(data, run_seed, depth)
	for group in SwarmSpawner.choose_spawn_groups(data, run_seed, depth, cells):
		cells.append_array(group)
	cells.append_array(RangedUnitSpawner.choose_spawn_cells(data, run_seed, depth, cells))
	return cells


func _wall_off_knight() -> void:
	for x in 11:
		grid.set_cell(Vector2i(x, 8), GridMapData.Cell.WALL)


func test_noise_turns_the_warden_toward_it_without_leaving_the_room() -> void:
	_wall_off_knight()
	var bus := NoiseBus.new()
	bus.grid = grid
	assert_true(bus.register_listener(warden), "the Warden listens for noise")
	assert_true(bus.emit_noise(Vector2i(0, 3), 10).has(warden))
	assert_eq(warden.facing, Facing.Dir.WEST)
	bus.emit_noise(Vector2i(5, 0), 10)
	assert_eq(warden.facing, Facing.Dir.NORTH)
	bus.emit_noise(Vector2i(9, 4), 10)
	assert_eq(warden.facing, Facing.Dir.EAST)
	for i in 6:
		_wait()
	assert_eq(warden.cell, Vector2i(5, 3), "it turns but does not walk toward the noise")
	assert_false(warden.awake, "noise alone does not wake it")
	assert_eq(warden.facing, Facing.Dir.EAST)


func test_noise_outside_the_room_never_draws_the_warden_out() -> void:
	_wall_off_knight()
	var bus := NoiseBus.new()
	bus.grid = grid
	bus.register_listener(warden)
	for i in 8:
		bus.emit_noise(Vector2i(1, 1), 10)
		_wait()
		assert_true(ROOM.has_point(warden.cell))
	assert_eq(warden.cell, Vector2i(5, 3))
	assert_eq(warden.facing, Facing.Dir.WEST)


func test_noise_does_not_turn_a_warden_mid_telegraph() -> void:
	player.cell = Vector2i(5, 4)
	_wait()
	assert_true(warden.attack.is_active())
	var warning := warden.attack.to_dict()
	warden.on_noise(Vector2i(0, 3), 10)
	assert_eq(warden.facing, Facing.Dir.SOUTH)
	assert_eq(warden.attack.to_dict(), warning, "the warned slam keeps its arc")


func test_a_dead_warden_ignores_noise() -> void:
	warden.take_damage(warden.hp)
	warden.on_noise(Vector2i(0, 3), 10)
	assert_eq(warden.facing, Facing.Dir.SOUTH)
