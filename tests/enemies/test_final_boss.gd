extends GutTest

const ROOM := Rect2i(2, 2, 9, 9) # Cells 2..10 on both axes.
const BEACON := Vector2i(6, 6)

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var board: TelegraphBoard
var boss: FinalBoss


func before_each() -> void:
	grid = GridMapData.new(Vector2i(13, 13), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(6, 12))
	turns = TurnManager.new()
	board = TelegraphBoard.new()
	_add_boss(Vector2i(6, 3))


func _add_boss(cell: Vector2i) -> void:
	if boss != null:
		turns.unregister_actor(boss)
	boss = FinalBoss.new(cell, grid, player, board, ROOM, BEACON)
	boss.register_with(turns)
	watch_signals(boss.attack)


func _wait() -> void:
	turns.submit_action(TurnAction.wait())


func _sorted(cells: Array[Vector2i]) -> Array[Vector2i]:
	var copy := cells.duplicate()
	copy.sort()
	return copy


func test_sleeps_until_it_sees_the_knight_and_stays_awake() -> void:
	for x in 13:
		grid.set_cell(Vector2i(x, 11), GridMapData.Cell.WALL)
	for i in 4:
		_wait()
	assert_false(boss.awake)
	assert_eq(boss.cell, Vector2i(6, 3))
	grid.set_cell(Vector2i(6, 11), GridMapData.Cell.DOOR_OPEN)
	_wait()
	assert_true(boss.awake)
	grid.set_cell(Vector2i(6, 11), GridMapData.Cell.DOOR_CLOSED)
	_wait()
	assert_true(boss.awake)


func test_rule_1_arc_slam_hits_a_knight_who_stays_for_two_half_hearts() -> void:
	for side in [Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4)]:
		_add_boss(Vector2i(6, 3))
		player.cell = side
		_wait()
		assert_eq(_sorted(board.active_cells()),
			[Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4)] as Array[Vector2i])
		assert_signal_not_emitted(boss.attack, "hit_player")
		_wait()
		assert_signal_emit_count(boss.attack, "hit_player", 1)
		assert_eq(get_signal_parameters(boss.attack, "hit_player")[0],
			CombatConfig.BOSS_ARC_DAMAGE_HALF_HEARTS)
		assert_eq(CombatConfig.BOSS_ARC_DAMAGE_HALF_HEARTS, 2)
		assert_true(board.active_cells().is_empty())
		assert_eq(boss.cell, Vector2i(6, 3))


func test_stepping_out_of_the_arc_dodges() -> void:
	player.cell = Vector2i(7, 4)
	_wait()
	player.cell = Vector2i(8, 4)
	_wait()
	assert_signal_not_emitted(boss.attack, "hit_player")
	assert_true(board.active_cells().is_empty())


func test_rule_2_lane_shot_hits_a_knight_who_stays_for_one_half_heart() -> void:
	for distance in range(CombatConfig.BOSS_LANE_MIN_RANGE, CombatConfig.BOSS_LANE_RANGE + 1):
		_add_boss(Vector2i(3, 3))
		player.cell = Vector2i(3, 3 + distance)
		_wait()
		assert_eq(_sorted(board.active_cells()), [
			Vector2i(3, 4), Vector2i(3, 5), Vector2i(3, 6), Vector2i(3, 7), Vector2i(3, 8)
		] as Array[Vector2i], "distance %d" % distance)
		assert_eq(boss.cell, Vector2i(3, 3))
		_wait()
		assert_signal_emit_count(boss.attack, "hit_player", 1)
		assert_eq(get_signal_parameters(boss.attack, "hit_player")[0], 1)
		assert_true(board.active_cells().is_empty())


func test_lane_faces_the_knight_and_reaches_sideways() -> void:
	_add_boss(Vector2i(3, 3))
	player.cell = Vector2i(6, 3)
	_wait()
	assert_eq(boss.facing, Facing.Dir.EAST)
	assert_true(board.active_cells().has(Vector2i(6, 3)))
	assert_eq(boss.cell, Vector2i(3, 3))


func test_stepping_out_of_the_lane_dodges() -> void:
	_add_boss(Vector2i(3, 3))
	player.cell = Vector2i(3, 6)
	_wait()
	player.cell = Vector2i(4, 6)
	_wait()
	assert_signal_not_emitted(boss.attack, "hit_player")
	assert_true(board.active_cells().is_empty())


func test_no_lane_shot_past_its_range_or_through_a_wall() -> void:
	_add_boss(Vector2i(3, 3))
	player.cell = Vector2i(3, 3 + CombatConfig.BOSS_LANE_RANGE + 1)
	_wait()
	assert_eq(boss.cell, Vector2i(3, 4), "it steps instead")
	# The step brings the knight into lane range, so it warns that same turn (#240).
	assert_true(boss.attack.is_active())
	assert_true(board.active_cells().has(player.cell))

	_add_boss(Vector2i(3, 3))
	player.cell = Vector2i(3, 6)
	grid.set_cell(Vector2i(3, 5), GridMapData.Cell.WALL)
	boss.awake = true
	_wait()
	assert_false(boss.attack.is_active())
	assert_ne(boss.cell, Vector2i(3, 3), "it steps instead")


func test_rule_3_an_adjacent_knight_outside_the_arc_makes_it_turn_not_fire() -> void:
	var sides := {
		Facing.Dir.NORTH: Vector2i.UP, Facing.Dir.EAST: Vector2i.RIGHT, Facing.Dir.WEST: Vector2i.LEFT
	}
	for dir: Facing.Dir in sides:
		_add_boss(Vector2i(4, 4))
		player.cell = boss.cell + sides[dir]
		_wait()
		assert_eq(boss.facing, dir)
		assert_eq(boss.cell, Vector2i(4, 4))
		assert_false(boss.attack.is_active(), "no lane shot at one cell")
		assert_true(boss.lane_toward(player.cell).is_empty())
		_wait()
		assert_true(boss.attack.is_active(), "then it slams")
		assert_eq(board.active_cells().size(), 3)
		boss.attack.cancel()


func test_rule_4_steps_every_turn_toward_the_knight() -> void:
	_add_boss(Vector2i(3, 3))
	player.cell = Vector2i(9, 10)
	var cells: Array[Vector2i] = []
	for i in 3:
		_wait()
		cells.append(boss.cell)
	assert_eq(cells.size(), 3)
	for i in 3:
		var before: Vector2i = Vector2i(3, 3) if i == 0 else cells[i - 1]
		var moved := cells[i] - before
		assert_eq(absi(moved.x) + absi(moved.y), 1, "one cell every turn")


func test_never_leaves_the_room_stands_on_the_beacon_or_moves_and_attacks() -> void:
	var knight_cells: Array[Vector2i] = [
		Vector2i(6, 12), Vector2i(0, 6), Vector2i(12, 0), Vector2i(6, 7), Vector2i(2, 10),
		Vector2i(10, 6), Vector2i(7, 6)
	]
	var demon := BasicDemon.new(Vector2i(5, 5), grid, player, turns)
	turns.register_actor(demon)
	demon.on_shoved()
	var moves := 0
	for turn in range(1, 71):
		player.cell = knight_cells[(turn / 10) % knight_cells.size()]
		if player.cell == boss.cell:
			continue
		var before := boss.cell
		var attacking := boss.attack.is_active()
		boss.take_turn(turn)
		assert_true(ROOM.has_point(boss.cell))
		assert_false(boss.cell in [BEACON, player.cell, demon.cell])
		if boss.cell != before:
			# Move, then act (#240): it may warn after moving, but never moves on a resolve turn.
			assert_false(attacking, "never moves while a warning resolves")
			moves += 1
	assert_gt(moves, 0)


func test_six_melee_hits_kill_it_and_cancel_its_warning() -> void:
	player.cell = Vector2i(6, 4)
	var attacks := PlayerAttacks.new(grid, player, turns, [boss])
	for i in 5:
		attacks.try_melee()
	assert_true(boss.is_alive())
	assert_eq(boss.hp, CombatConfig.BOSS_HP - 5 * CombatConfig.MELEE_DAMAGE)
	assert_true(boss.attack.is_active())
	attacks.try_melee()
	assert_false(boss.is_alive())
	assert_true(board.active_cells().is_empty())
	assert_false(turns.get_actors().has(boss))
	assert_false(boss.blocks_cell(boss.cell))


func test_shove_does_nothing() -> void:
	player.cell = Vector2i(6, 4)
	_wait()
	assert_false(ShoveAbility.new().use(grid, player, [boss]))
	assert_eq(boss.cell, Vector2i(6, 3))
	assert_true(boss.attack.is_active())


func test_same_seed_same_fight() -> void:
	var traces := []
	for run in 2:
		_add_boss(Vector2i(3, 3))
		player.cell = Vector2i(9, 10)
		var trace := []
		for path_cell: Vector2i in [
			Vector2i(9, 10), Vector2i(8, 10), Vector2i(8, 9), Vector2i(3, 9), Vector2i(4, 9)
		]:
			player.cell = path_cell
			_wait()
			trace.append([boss.cell, boss.facing, board.active_cells()])
		traces.append(trace)
		boss.attack.cancel()
	assert_eq(traces[0], traces[1])


func test_one_seeded_free_cell_in_the_beacon_room_only_on_the_boss_floor() -> void:
	for run_seed in range(1, 101):
		var data := FloorGenerator.generate(run_seed, CombatConfig.BOSS_FLOOR)
		var room := BossSpawner.beacon_room(data)
		var taken := _other_spawns(data, run_seed, CombatConfig.BOSS_FLOOR)
		var cell := BossSpawner.choose_spawn_cell(data, run_seed, CombatConfig.BOSS_FLOOR, taken)
		if (not room.has_point(cell) or taken.has(cell) or cell == data.elevator_cell
				or not data.grid.is_walkable(cell)
				or cell != BossSpawner.choose_spawn_cell(data, run_seed, CombatConfig.BOSS_FLOOR, taken)
				or taken != _other_spawns(data, run_seed, CombatConfig.BOSS_FLOOR)):
			fail_test("seed %d picked %s" % [run_seed, cell])
		for depth in range(1, CombatConfig.BOSS_FLOOR):
			var early := FloorGenerator.generate(run_seed, depth)
			if BossSpawner.choose_spawn_cell(early, run_seed, depth, []) != BossSpawner.NO_CELL:
				fail_test("seed %d floor %d has a boss" % [run_seed, depth])
	pass_test("checked 100 boss floors")


func test_the_beacon_room_holds_the_elevator_and_not_the_warden() -> void:
	var data := FloorGenerator.generate(7, CombatConfig.BOSS_FLOOR)
	var room := BossSpawner.beacon_room(data)
	assert_true(room.has_point(data.elevator_cell))
	assert_ne(room, data.upgrade_table_room)
	assert_false(room.has_point(data.start_cell))


func _other_spawns(data: FloorData, run_seed: int, depth: int) -> Array[Vector2i]:
	var cells := EnemySpawner.choose_spawn_cells(data, run_seed, depth)
	for group in SwarmSpawner.choose_spawn_groups(data, run_seed, depth, cells):
		cells.append_array(group)
	cells.append_array(RangedUnitSpawner.choose_spawn_cells(data, run_seed, depth, cells))
	var warden := MinibossSpawner.choose_spawn_cell(data, run_seed, depth, cells)
	if warden != MinibossSpawner.NO_CELL:
		cells.append(warden)
	return cells


func _wall_off_knight() -> void:
	for x in 13:
		grid.set_cell(Vector2i(x, 11), GridMapData.Cell.WALL)


func test_noise_turns_the_boss_toward_it_without_leaving_the_beacon_room() -> void:
	_wall_off_knight()
	var bus := NoiseBus.new()
	bus.grid = grid
	assert_true(bus.register_listener(boss), "the final boss listens for noise")
	assert_true(bus.emit_noise(Vector2i(0, 3), 10).has(boss))
	assert_eq(boss.facing, Facing.Dir.WEST)
	bus.emit_noise(Vector2i(6, 0), 10)
	assert_eq(boss.facing, Facing.Dir.NORTH)
	bus.emit_noise(Vector2i(12, 4), 10)
	assert_eq(boss.facing, Facing.Dir.EAST)
	for i in 6:
		_wait()
	assert_eq(boss.cell, Vector2i(6, 3), "it turns but does not walk toward the noise")
	assert_false(boss.awake, "noise alone does not wake it")
	assert_eq(boss.facing, Facing.Dir.EAST)


func test_noise_outside_the_room_never_draws_the_boss_out() -> void:
	_wall_off_knight()
	var bus := NoiseBus.new()
	bus.grid = grid
	bus.register_listener(boss)
	for i in 8:
		bus.emit_noise(Vector2i(0, 0), 12)
		_wait()
		assert_true(ROOM.has_point(boss.cell))
	assert_eq(boss.cell, Vector2i(6, 3))
	assert_eq(boss.facing, Facing.Dir.WEST)


func test_noise_does_not_turn_the_boss_mid_telegraph() -> void:
	player.cell = Vector2i(6, 4)
	_wait()
	assert_true(boss.attack.is_active())
	var warning := boss.attack.to_dict()
	boss.on_noise(Vector2i(0, 3), 10)
	assert_eq(boss.facing, Facing.Dir.SOUTH)
	assert_eq(boss.attack.to_dict(), warning, "the warned attack keeps its cells")
