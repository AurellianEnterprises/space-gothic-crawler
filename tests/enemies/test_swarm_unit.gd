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


func _make_unit(start_cell: Vector2i, awake: bool = false) -> SwarmUnit:
	var unit := SwarmUnit.new(start_cell, grid, player, turns)
	unit.awake = awake
	unit.register_with(turns)
	return unit


func test_swarm_unit_has_one_hp_and_dies_to_one_melee_or_ranged_hit() -> void:
	var melee_target := _make_unit(Vector2i(4, 3), true)
	var ranged_target := _make_unit(Vector2i(4, 1), true)
	assert_true(melee_target is DamageableEntity)
	assert_eq(melee_target.max_hp, CombatConfig.SWARM_UNIT_HP)
	assert_eq(melee_target.hp, 1)
	assert_true(turns.get_actors().has(melee_target))
	assert_true(melee_target.blocks_cell(Vector2i(4, 3)))

	var attacks := PlayerAttacks.new(grid, player, turns, [melee_target, ranged_target])
	watch_signals(melee_target)
	assert_true(attacks.try_melee())
	assert_false(melee_target.is_alive())
	assert_signal_emitted(melee_target, "died")
	assert_signal_not_emitted(melee_target, "attacked_player")
	assert_false(turns.get_actors().has(melee_target))
	assert_false(melee_target.blocks_cell(Vector2i(4, 3)))

	# Dead unit ignores take_turn and wake.
	melee_target.wake()
	assert_true(melee_target.awake)
	var prev_cell := melee_target.cell
	melee_target.take_turn(99)
	assert_eq(melee_target.cell, prev_cell)

	# One ranged shot (1 damage) also kills a swarm unit in one hit.
	watch_signals(ranged_target)
	assert_true(attacks.try_ranged())
	assert_false(ranged_target.is_alive())
	assert_signal_emitted(ranged_target, "died")
	assert_false(turns.get_actors().has(ranged_target))
	assert_false(ranged_target.blocks_cell(ranged_target.cell))


func test_awake_even_on_legacy_restore_and_breaking_a_door_ends_turn() -> void:
	for y in 9:
		grid.set_cell(Vector2i(5, y), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_CLOSED)
	var unit := SwarmUnit.new(Vector2i(7, 4), grid, player, turns)
	assert_true(unit.awake)
	var legacy := unit.to_dict()
	legacy.awake = false
	legacy.interrupted = true
	unit.restore_state(legacy, 0)
	assert_true(unit.awake)
	watch_signals(unit)
	unit.take_turn(1)
	assert_eq(unit.cell, Vector2i(6, 4))
	assert_eq(grid.get_cell(Vector2i(5, 4)), GridMapData.Cell.DOOR_BROKEN)
	assert_signal_not_emitted(unit, "attacked_player")
	unit.take_turn(2)
	assert_eq(unit.cell, Vector2i(5, 4))
	assert_signal_emit_count(unit, "attacked_player", 1)


func test_wake_method_wakes_living_peers_and_skips_dead_ones() -> void:
	var a := _make_unit(Vector2i(7, 3), false)
	var b := _make_unit(Vector2i(7, 4), false)
	var c := _make_unit(Vector2i(7, 5), false)
	var group: Array[SwarmUnit] = [a, b, c]
	for member in group:
		member.set_group(group)

	b.take_damage(1)
	assert_false(b.is_alive())

	watch_signals(a)
	watch_signals(b)
	watch_signals(c)
	a.wake()
	a.wake() # Second call is a no-op.
	assert_true(a.awake)
	assert_false(b.awake)
	assert_true(c.awake)
	assert_signal_emit_count(a, "woke_up", 1)
	assert_signal_emit_count(b, "woke_up", 0)
	assert_signal_emit_count(c, "woke_up", 1)


func test_awake_unit_moves_then_attacks_same_turn_and_reports_four_sides() -> void:
	var unit := _make_unit(Vector2i(6, 4), true)
	watch_signals(unit)

	# Free action does not run swarm units.
	turns.submit_action(TurnAction.interact())
	assert_eq(unit.cell, Vector2i(6, 4))
	assert_signal_not_emitted(unit, "attacked_player")

	# Turn 1: 2 cells away -> steps to (5, 4) and attacks in the same turn (#240).
	turns.submit_action(TurnAction.wait())
	assert_eq(unit.cell, Vector2i(5, 4))
	assert_eq(unit.facing, W)
	assert_signal_emit_count(unit, "moved", 1)
	assert_signal_emit_count(unit, "attacked_player", 1)
	assert_eq(
		get_signal_parameters(unit, "attacked_player"),
		[unit, CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS, Vector2i(5, 4), E]
	)

	# Turn 2: adjacent -> attacks for 1 half-heart without moving.
	turns.submit_action(TurnAction.wait())
	assert_eq(unit.cell, Vector2i(5, 4))
	assert_signal_emit_count(unit, "moved", 1)
	assert_signal_emit_count(unit, "attacked_player", 2)

	var cases := [
		[Vector2i(4, 3), N, S],
		[Vector2i(5, 4), E, W],
		[Vector2i(4, 5), S, N],
		[Vector2i(3, 4), W, E],
	]
	for entry in cases:
		turns.reset()
		var attacker := _make_unit(entry[0], true)
		watch_signals(attacker)
		turns.submit_action(TurnAction.wait())
		assert_signal_emit_count(attacker, "attacked_player", 1)
		assert_eq(
			get_signal_parameters(attacker, "attacked_player"),
			[attacker, CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS, entry[0], entry[1]]
		)
		assert_eq(attacker.facing, entry[2])
		assert_eq(attacker.cell, entry[0])


func test_never_enters_blocked_cells_and_blocks_knight_until_dead() -> void:
	# Seal the room with walls. Awake enemies can now break doors.
	for x in range(3, 6):
		grid.set_cell(Vector2i(x, 3), GridMapData.Cell.WALL)
		grid.set_cell(Vector2i(x, 5), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(3, 4), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(5, 4), GridMapData.Cell.WALL)

	var blocked := _make_unit(Vector2i(7, 4), true)
	turns.submit_action(TurnAction.wait())
	assert_eq(blocked.cell, Vector2i(7, 4))

	# 1-wide corridor with a demon in front and two swarm units behind: never overlap.
	grid = GridMapData.new(Vector2i(8, 3), GridMapData.Cell.WALL)
	for x in range(1, 7):
		grid.set_cell(Vector2i(x, 1), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(1, 1))
	turns = TurnManager.new()
	movement = PlayerMovement.new(grid, player, turns)
	var demon := BasicDemon.new(Vector2i(2, 1), grid, player, turns)
	demon.awake = true
	demon.register_with(turns)
	var swarm_a := _make_unit(Vector2i(4, 1), true)
	var swarm_b := _make_unit(Vector2i(6, 1), true)

	turns.submit_action(TurnAction.wait())
	assert_eq(demon.cell, Vector2i(2, 1))
	assert_eq(swarm_a.cell, Vector2i(3, 1))
	assert_eq(swarm_b.cell, Vector2i(4, 1))

	turns.submit_action(TurnAction.wait())
	assert_eq(demon.cell, Vector2i(2, 1))
	assert_eq(swarm_a.cell, Vector2i(3, 1))
	assert_eq(swarm_b.cell, Vector2i(4, 1))

	# Knight cannot step onto a live swarm unit, but can once it dies.
	grid = GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(2, 2))
	turns = TurnManager.new()
	movement = PlayerMovement.new(grid, player, turns)
	var blocker := _make_unit(Vector2i(3, 2), false)
	assert_false(movement.can_move(E))
	assert_false(movement.try_move(E))
	assert_eq(player.cell, Vector2i(2, 2))
	assert_eq(turns.get_turn(), 0)

	blocker.take_damage(CombatConfig.SWARM_UNIT_HP)
	assert_true(movement.can_move(E))
	assert_true(movement.try_move(E))
	assert_eq(player.cell, Vector2i(3, 2))
	assert_eq(turns.get_turn(), 0)
	assert_eq(turns.action_points, 1)


func test_main_scene_spawns_draws_and_kills_swarm_units_through_enemy_path() -> void:
	var swarm_tex: Texture2D = load(WorldConfig.SWARM_UNIT_TEXTURE)
	assert_eq(swarm_tex.get_size(), Vector2.ONE * WorldConfig.TILE_SIZE)

	# Floor 1: no swarm units.
	var main_f1: Node2D = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(main_f1)
	var f1_demons := 2 * CombatConfig.demon_pack_count_for_floor(1)
	var f1_minibosses := 1 + int(main_f1.floor_data.currency_room.has_area())
	assert_eq(main_f1.enemies.size(), f1_demons + f1_minibosses)
	for i in f1_demons:
		assert_true(main_f1.enemies[i] is BasicDemon)
	for i in range(f1_demons, main_f1.enemies.size()):
		assert_true(main_f1.enemies[i] is Miniboss)
	assert_false(main_f1.enemies.any(func(enemy: Object) -> bool: return enemy is SwarmUnit))

	# Floor 2: two packs including a ranged unit first, then 1 swarm group of 3, then minibosses, all registered identically.
	var main_f2: Node2D = load("res://scenes/main.tscn").instantiate()
	main_f2.floor_index = 2
	add_child_autofree(main_f2)
	var demon_count := 2 * CombatConfig.demon_pack_count_for_floor(2) + 1
	var swarm_count := CombatConfig.swarm_group_count_for_floor(2) * CombatConfig.SWARM_GROUP_SIZE
	var f2_minibosses := 1 + int(main_f2.floor_data.currency_room.has_area())
	assert_eq(main_f2.enemies.size(), demon_count + swarm_count + f2_minibosses)
	assert_eq(main_f2.turns.get_actors(), main_f2.enemies)
	assert_eq(main_f2.attacks.get_targets(), main_f2.enemies)
	assert_eq(main_f2.get_node("World/Enemies").get_child_count(), demon_count + swarm_count + f2_minibosses)

	var first_swarm: SwarmUnit = main_f2.enemies[demon_count]
	assert_true(first_swarm is SwarmUnit)
	var first_view: SwarmView = main_f2.get_node("World/Enemies").get_child(demon_count)
	assert_true(first_view is SwarmView)
	assert_eq(first_view.position, WorldConfig.cell_center(first_swarm.cell))

	# Adjacent awake swarm hits knight for 1 half-heart via Main.apply_hit_to_player.
	first_swarm.cell = Facing.cell_front(main_f2.player.cell, Facing.Dir.NORTH)
	assert_true(first_swarm.awake)
	var hp_before: int = main_f2.health.half_hearts
	main_f2.turns.submit_action(TurnAction.wait())
	assert_eq(main_f2.health.half_hearts, hp_before - CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS)
	assert_true(main_f2.turns.pinned)
	assert_true(main_f2._knight.snare.visible)

	# One ranged shot kills the swarm unit and removes it from enemies, turns, attacks, and World/Enemies.
	var count_before: int = main_f2.enemies.size()
	assert_true(main_f2.attacks.try_ranged())
	assert_false(first_swarm.is_alive())
	assert_eq(main_f2.enemies.size(), count_before - 1)
	assert_false(main_f2.enemies.has(first_swarm))
	assert_false(main_f2.turns.get_actors().has(first_swarm))
	assert_false(main_f2.attacks.get_targets().has(first_swarm))
	assert_eq(main_f2.get_node("World/Enemies").get_child_count(), count_before - 1)


func _simulate_floor(run_seed: int, floor_index: int, moves: Array[Facing.Dir]) -> Array:
	var floor_data := FloorGenerator.generate(run_seed, floor_index)
	var sim_player := PlayerState.new(floor_data.start_cell)
	var sim_turns := TurnManager.new()
	var sim_move := PlayerMovement.new(floor_data.grid, sim_player, sim_turns)
	var demons := EnemySpawner.spawn_basic_demons(floor_data, run_seed, floor_index, sim_player, sim_turns)
	var occupied: Array[Vector2i] = []
	for demon in demons:
		occupied.append(demon.cell)
		demon.register_with(sim_turns)
	var swarm := SwarmSpawner.spawn_swarm_groups(
		floor_data, run_seed, floor_index, sim_player, sim_turns, occupied
	)
	for unit in swarm:
		unit.register_with(sim_turns)

	var trace: Array = []
	for dir in moves:
		if not sim_move.try_move(dir):
			sim_turns.submit_action(TurnAction.wait())
		var positions: Array[Vector2i] = []
		for demon in demons:
			positions.append(demon.cell)
		for unit in swarm:
			positions.append(unit.cell)
		trace.append([sim_player.cell, positions])
	return trace


func test_same_seed_and_actions_produce_identical_swarm_and_demon_positions() -> void:
	var actions: Array[Facing.Dir] = [E, E, E, E, S, S, S, S, W, W, N, E, S, S, E, E]
	var first := _simulate_floor(42, 5, actions)
	var second := _simulate_floor(42, 5, actions)
	assert_eq(first, second)


func test_visible_shooters_draw_swarm_to_far_side_and_sleepers_do_not() -> void:
	var west := Vector2i(0, 4)
	var board := TelegraphBoard.new()
	for ally in [RangedUnit.new(west, grid, player, board), DiagonalShooter.new(west, grid, player, board), Grenadier.new(west, grid, player, board)]:
		turns.reset()
		ally.register_with(turns)
		var unit := _make_unit(Vector2i(4, 1), true)
		unit.take_turn(1)
		assert_eq(unit.cell, Vector2i(4, 3))
		assert_true(turns.pinned)
		ally.awake = true
		unit.cell = Vector2i(4, 1)
		unit.take_turn(2)
		assert_eq(unit.cell, Vector2i(5, 2))
		unit.take_turn(3)
		assert_eq(unit.cell, Vector2i(5, 4))
		unit.cell = Vector2i(4, 1)
		unit.herd_max_extra_steps = 0
		unit.take_turn(4)
		assert_eq(unit.cell, Vector2i(4, 3))
		unit.cell = Vector2i(4, 1)
		unit.herd_max_extra_steps = 1
		unit.take_turn(5)
		assert_eq(unit.cell, Vector2i(4, 3))
		unit.cell = Vector2i(4, 1)
		unit.herd_max_extra_steps = 2
		unit.take_turn(6)
		assert_eq(unit.cell, Vector2i(5, 2))


func test_occupied_flank_sends_second_unit_to_other_far_side() -> void:
	var ally := Grenadier.new(Vector2i(0, 8), grid, player, TelegraphBoard.new())
	ally.awake = true
	ally.register_with(turns)
	var first := _make_unit(Vector2i(4, 1), true)
	var second := _make_unit(Vector2i(6, 3), true)
	first.take_turn(1)
	second.take_turn(1)
	assert_eq(first.cell, Vector2i(4, 3))
	assert_eq(second.cell, Vector2i(5, 4))


func test_escort_prefers_awake_then_sleeping_then_chases_when_both_die() -> void:
	player.cell = Vector2i(8, 4)
	for y in 8:
		grid.set_cell(Vector2i(6, y), GridMapData.Cell.WALL)
	var board := TelegraphBoard.new()
	var sleeper := RangedUnit.new(Vector2i(1, 6), grid, player, board)
	var active := DiagonalShooter.new(Vector2i(1, 0), grid, player, board)
	sleeper.register_with(turns)
	active.register_with(turns)
	active.awake = true
	var unit := SwarmUnit.new(Vector2i(1, 4), grid, player, turns)
	unit.take_turn(1)
	assert_eq(unit.cell, Vector2i(1, 2))
	unit.take_turn(2)
	assert_eq(unit.cell, Vector2i(1, 2))
	active.take_damage(active.hp)
	unit.take_turn(3)
	assert_eq(unit.cell, Vector2i(1, 4))
	sleeper.take_damage(sleeper.hp)
	unit.take_turn(4)
	assert_eq(unit.cell, Vector2i(3, 4))


func test_escort_never_breaks_door_and_uses_nearest_reachable_shooter() -> void:
	player.cell = Vector2i(8, 8)
	for x in 9:
		grid.set_cell(Vector2i(x, 3), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(4, 3), GridMapData.Cell.DOOR_CLOSED)
	var board := TelegraphBoard.new()
	for tile in [Vector2i(4, 4), Vector2i(0, 0), Vector2i(8, 2)]:
		var ally := Grenadier.new(tile, grid, player, board)
		ally.register_with(turns)
	var unit := SwarmUnit.new(Vector2i(4, 2), grid, player, turns)
	unit.take_turn(1)
	assert_eq(unit.cell, Vector2i(6, 2))
	assert_eq(grid.get_cell(Vector2i(4, 3)), GridMapData.Cell.DOOR_CLOSED)


func test_hidden_knight_without_allies_uses_open_detour_before_door() -> void:
	var unit := SwarmUnit.new(Vector2i(4, 1), grid, player, turns)
	var door := Vector2i(4, 2)
	grid.set_cell(door, GridMapData.Cell.DOOR_CLOSED)
	unit.take_turn(1)
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(unit.cell, Vector2i(5, 2))
