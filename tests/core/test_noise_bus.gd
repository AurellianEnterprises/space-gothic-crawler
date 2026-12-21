extends GutTest
## Unit tests for NoiseBus range, listener filtering, swarm wake and determinism.


class _MockListener extends RefCounted:
	var cell: Vector2i
	var heard: Array[Array] = []

	func _init(start_cell: Vector2i) -> void:
		cell = start_cell

	func on_noise(source: Vector2i, loudness: int) -> void:
		heard.append([source, loudness])


class _InvalidListener extends RefCounted:
	var cell := Vector2i.ZERO


func _open_grid(width: int = 20, height: int = 20) -> GridMapData:
	var grid := GridMapData.new(Vector2i(width, height), GridMapData.Cell.FLOOR)
	for x in width:
		grid.set_cell(Vector2i(x, 0), GridMapData.Cell.WALL)
		grid.set_cell(Vector2i(x, height - 1), GridMapData.Cell.WALL)
	for y in height:
		grid.set_cell(Vector2i(0, y), GridMapData.Cell.WALL)
		grid.set_cell(Vector2i(width - 1, y), GridMapData.Cell.WALL)
	return grid


func test_manhattan_range_reaches_exact_boundary_and_excludes_beyond() -> void:
	var bus := NoiseBus.new()
	watch_signals(bus)

	var origin := Vector2i(5, 5)
	var at_origin := _MockListener.new(origin)
	var at_cardinal_edge := _MockListener.new(origin + Vector2i(8, 0))
	var at_diagonal_edge := _MockListener.new(origin + Vector2i(3, -5))
	var just_outside := _MockListener.new(origin + Vector2i(4, 5))
	var invalid := _InvalidListener.new()

	assert_true(bus.register_listener(at_origin))
	assert_false(bus.register_listener(at_origin), "duplicate registration is rejected")
	assert_true(bus.register_listener(at_cardinal_edge))
	assert_true(bus.register_listener(at_diagonal_edge))
	assert_true(bus.register_listener(just_outside))
	assert_false(bus.register_listener(invalid), "listener without on_noise is rejected")
	assert_false(bus.register_listener(null))

	var reached := bus.emit_noise(origin, 8)
	assert_eq(reached, [at_origin, at_cardinal_edge, at_diagonal_edge])
	assert_signal_emitted_with_parameters(bus, "noise", [origin, 8])
	assert_eq(at_origin.heard, [[origin, 8]])
	assert_eq(at_cardinal_edge.heard, [[origin, 8]])
	assert_eq(at_diagonal_edge.heard, [[origin, 8]])
	assert_true(just_outside.heard.is_empty())

	# Non-positive loudness does not emit or notify anyone.
	assert_eq(bus.emit_noise(origin, 0), [])
	assert_eq(bus.emit_noise(origin, -3), [])
	assert_signal_emit_count(bus, "noise", 1)

	# Unregistering stops delivery.
	assert_true(bus.unregister_listener(at_origin))
	assert_false(bus.unregister_listener(at_origin))
	assert_eq(bus.emit_noise(origin, 8), [at_cardinal_edge, at_diagonal_edge])


func test_swarm_group_wakes_within_range_and_stays_asleep_outside_range() -> void:
	var grid := _open_grid(24, 12)
	# Wall along x = 6 blocks all line of sight between the player and the swarm groups.
	for y in range(1, 11):
		grid.set_cell(Vector2i(6, y), GridMapData.Cell.WALL)

	var player := PlayerState.new(Vector2i(3, 5), Facing.Dir.WEST)
	var turns := TurnManager.new()
	var attacks := PlayerAttacks.new(grid, player, turns)
	var bus := NoiseBus.new()
	attacks.noise_emitted.connect(bus.emit_noise)

	# Group A: unit_a1 is at Manhattan distance 8 (5 east + 3 south); unit_a2 is at distance 10.
	var unit_a1 := SwarmUnit.new(Vector2i(8, 8), grid, player, turns)
	unit_a1.awake = false # Isolate the wake hook.
	var unit_a2 := SwarmUnit.new(Vector2i(10, 8), grid, player, turns)
	unit_a2.awake = false # Isolate the wake hook.
	var group_a: Array[SwarmUnit] = [unit_a1, unit_a2]
	for u in group_a:
		u.set_group(group_a)
		u.register_with(turns)
		assert_true(bus.register_listener(u))

	# Group B: closest unit is at Manhattan distance 9 (RANGED_NOISE_LOUDNESS + 1).
	var unit_b1 := SwarmUnit.new(Vector2i(12, 5), grid, player, turns)
	unit_b1.awake = false # Isolate the wake hook.
	var unit_b2 := SwarmUnit.new(Vector2i(13, 5), grid, player, turns)
	unit_b2.awake = false # Isolate the wake hook.
	var group_b: Array[SwarmUnit] = [unit_b1, unit_b2]
	for u in group_b:
		u.set_group(group_b)
		u.register_with(turns)
		assert_true(bus.register_listener(u))

	# Melee is silent: nobody wakes.
	assert_true(attacks.try_melee())
	assert_false(unit_a1.awake)
	assert_false(unit_a2.awake)
	assert_false(unit_b1.awake)
	assert_false(unit_b2.awake)

	# Ranged shot wakes Group A (via unit_a1 at distance 8) and leaves Group B asleep.
	assert_true(attacks.try_ranged())
	assert_true(unit_a1.awake)
	assert_true(unit_a2.awake, "waking one swarm member wakes its whole group")
	assert_false(unit_b1.awake, "group outside loudness range stays asleep")
	assert_false(unit_b2.awake)


func test_dead_swarm_unit_does_not_hear_noise_or_wake_peers() -> void:
	var grid := _open_grid(20, 10)
	var player := PlayerState.new(Vector2i(2, 5), Facing.Dir.EAST)
	var turns := TurnManager.new()
	var bus := NoiseBus.new()

	var dead_near := SwarmUnit.new(Vector2i(4, 5), grid, player, turns)
	dead_near.awake = false # Isolate the wake hook.
	var alive_far := SwarmUnit.new(Vector2i(15, 5), grid, player, turns)
	alive_far.awake = false # Isolate the wake hook.
	var group: Array[SwarmUnit] = [dead_near, alive_far]
	for u in group:
		u.set_group(group)
		bus.register_listener(u)

	dead_near.take_damage(dead_near.hp)
	assert_false(dead_near.is_alive())
	var reached := bus.emit_noise(player.cell, CombatConfig.RANGED_NOISE_LOUDNESS)
	assert_true(reached.is_empty())
	assert_false(alive_far.awake)


func test_other_enemy_types_ignore_noise() -> void:
	var grid := _open_grid(20, 12)
	for y in range(1, 11):
		grid.set_cell(Vector2i(5, y), GridMapData.Cell.WALL)

	var player := PlayerState.new(Vector2i(3, 5), Facing.Dir.WEST)
	var board := TelegraphBoard.new()
	var bus := NoiseBus.new()

	var demon := BasicDemon.new(Vector2i(7, 5), grid, player)
	var ranged := RangedUnit.new(Vector2i(7, 6), grid, player, board)
	var warden := Miniboss.new(Vector2i(7, 7), grid, player, board, Rect2i(6, 5, 4, 4))
	var boss := FinalBoss.new(Vector2i(7, 8), grid, player, board, Rect2i(6, 5, 4, 4), Vector2i(8, 6))

	assert_false(bus.register_listener(demon), "BasicDemon should ignore noise")
	# Ranged units investigate noise since #125; covered in test_ranged_unit.gd.
	assert_true(bus.register_listener(ranged))
	# The Warden and the final boss turn toward noise since #132; covered in their own tests.
	assert_true(bus.register_listener(warden))
	assert_true(bus.register_listener(boss))

	var reached := bus.emit_noise(player.cell, CombatConfig.RANGED_NOISE_LOUDNESS)
	assert_eq(reached, [ranged, warden, boss])
	for big: DamageableEntity in [warden, boss]:
		assert_eq(big.facing, Facing.Dir.WEST, "turns toward the noise")
		assert_false(big.awake, "turning toward noise does not wake it")
	assert_eq(warden.cell, Vector2i(7, 7))
	assert_eq(boss.cell, Vector2i(7, 8))
	assert_false(demon.awake)
	assert_true(ranged.awake)
	assert_false(warden.awake)
	assert_false(boss.awake)


func test_closed_door_limits_swarm_wake_but_preserves_bubble() -> void:
	var bus := NoiseBus.new()
	bus.grid = _open_grid()
	var player := PlayerState.new(Vector2i(3, 5), Facing.Dir.EAST)
	var swarm := SwarmUnit.new(Vector2i(7, 5), bus.grid, player, TurnManager.new())
	swarm.awake = false # Isolate the wake hook.
	bus.grid.set_cell(Vector2i(5, 5), GridMapData.Cell.DOOR_CLOSED)
	bus.register_listener(swarm)
	watch_signals(bus)
	assert_eq(bus.emit_noise(player.cell, 5), [])
	assert_false(swarm.awake)
	assert_signal_emitted_with_parameters(bus, "noise", [player.cell, 5])
	assert_eq(bus.emit_noise(player.cell, 6), [swarm])
	assert_true(swarm.awake)


func test_only_closed_doors_reduce_each_listeners_volume() -> void:
	var bus := NoiseBus.new()
	bus.grid = _open_grid()
	var source := Vector2i(5, 8)
	var near := _MockListener.new(Vector2i(5, 7))
	var far := _MockListener.new(Vector2i(5, 3))
	bus.register_listener(near)
	bus.register_listener(far)
	for type in [GridMapData.Cell.DOOR_OPEN, GridMapData.Cell.DOOR_BROKEN]:
		bus.grid.set_cell(Vector2i(5, 6), type)
		assert_eq(bus.emit_noise(source, 5), [near, far])
		assert_eq(far.heard.back(), [source, 5])
	bus.grid.set_cell(Vector2i(5, 6), GridMapData.Cell.DOOR_CLOSED)
	bus.grid.set_cell(Vector2i(5, 4), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(bus.emit_noise(source, 8), [near])
	assert_eq(bus.emit_noise(source, 9), [near, far])
	assert_eq(near.heard.back(), [source, 9])
	assert_eq(far.heard.back(), [source, 5])


func test_shortest_path_uses_fewest_doors_even_through_walls() -> void:
	var bus := NoiseBus.new()
	bus.grid = _open_grid()
	var source := Vector2i(6, 6)
	var listener := _MockListener.new(Vector2i(4, 4))
	bus.register_listener(listener)
	bus.grid.set_cell(Vector2i(5, 6), GridMapData.Cell.DOOR_CLOSED)
	bus.grid.set_cell(Vector2i(6, 5), GridMapData.Cell.WALL)
	assert_eq(bus.emit_noise(source, 4), [listener])
	bus.grid.set_cell(Vector2i(6, 5), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(bus.emit_noise(source, 4), [])
	assert_eq(bus.emit_noise(source, 6), [listener])
	assert_eq(listener.heard.back(), [source, 4])
