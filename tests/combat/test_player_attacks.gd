extends GutTest

const N := Facing.Dir.NORTH
const E := Facing.Dir.EAST
const S := Facing.Dir.SOUTH
const W := Facing.Dir.WEST

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var attacks: PlayerAttacks


class WatchingActor:
	extends RefCounted

	var dummy: DamageableEntity
	var attacks: PlayerAttacks
	var seen_hp: Array[int] = []
	var seen_alive: Array[bool] = []
	var nested_results: Array[bool] = []

	func take_turn(_turn: int) -> void:
		seen_hp.append(dummy.hp)
		seen_alive.append(dummy.is_alive())
		nested_results.append(attacks.try_melee())
		nested_results.append(attacks.try_ranged())


func before_each() -> void:
	grid = GridMapData.new(Vector2i(7, 7), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(3, 3), N)
	turns = TurnManager.new()
	attacks = PlayerAttacks.new(grid, player, turns)


func test_combat_config_balance_values() -> void:
	assert_eq(CombatConfig.MELEE_DAMAGE, 4)
	assert_eq(CombatConfig.RANGED_DAMAGE, 1)
	assert_eq(CombatConfig.RANGED_DAMAGE * 4, CombatConfig.MELEE_DAMAGE)
	assert_eq(CombatConfig.DUMMY_HP, 8)
	assert_gt(CombatConfig.RANGED_NOISE_LOUDNESS, 0)


func test_training_dummy_partial_damage_death_and_overkill() -> void:
	var dummy := DamageableEntity.new(Vector2i(1, 1))
	watch_signals(dummy)
	assert_eq(dummy.hp, CombatConfig.DUMMY_HP)
	assert_eq(dummy.max_hp, CombatConfig.DUMMY_HP)
	assert_true(dummy.is_alive())

	assert_eq(dummy.take_damage(0), 0)
	assert_eq(dummy.take_damage(-3), 0)
	assert_signal_not_emitted(dummy, "damaged")

	assert_eq(dummy.take_damage(3), 3)
	assert_eq(dummy.hp, 5)
	assert_true(dummy.is_alive())
	assert_signal_emitted_with_parameters(dummy, "damaged", [3, 5])
	assert_signal_not_emitted(dummy, "died")

	assert_eq(dummy.take_damage(10), 5)
	assert_eq(dummy.hp, 0)
	assert_false(dummy.is_alive())
	assert_signal_emitted_with_parameters(dummy, "damaged", [5, 0])
	assert_signal_emit_count(dummy, "died", 1)

	assert_eq(dummy.take_damage(4), 0)
	assert_signal_emit_count(dummy, "damaged", 2)
	assert_signal_emit_count(dummy, "died", 1)


func test_melee_hits_exact_front_arc_and_never_flanks_or_rear_for_every_facing() -> void:
	for dir: Facing.Dir in Facing.Dir.values():
		before_each()
		player.facing = dir
		watch_signals(attacks)

		var expected_arc: Array[Vector2i] = [
			Facing.cell_front_left(player.cell, dir),
			Facing.cell_front(player.cell, dir),
			Facing.cell_front_right(player.cell, dir),
		]
		assert_eq(attacks.get_melee_cells(), expected_arc, "melee arc for facing %d" % dir)

		# Place dummies on all 8 surrounding cells, the player's cell, and 2 cells ahead.
		var dummies: Dictionary[Vector2i, DamageableEntity] = {}
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var cell := player.cell + Vector2i(dx, dy)
				var d := DamageableEntity.new(cell)
				dummies[cell] = d
				attacks.add_target(d)
		var two_ahead := player.cell + Facing.offset(dir) * 2
		var far_dummy := DamageableEntity.new(two_ahead)
		dummies[two_ahead] = far_dummy
		attacks.add_target(far_dummy)

		assert_true(attacks.try_melee())
		assert_eq(turns.get_turn(), 1, "melee consumes 1 turn for facing %d" % dir)
		assert_signal_not_emitted(attacks, "noise_emitted", "melee must be silent")

		for cell: Vector2i in dummies:
			var expected_hp := (
				CombatConfig.DUMMY_HP - CombatConfig.MELEE_DAMAGE
				if expected_arc.has(cell)
				else CombatConfig.DUMMY_HP
			)
			assert_eq(
				dummies[cell].hp,
				expected_hp,
				"facing %d cell %s" % [dir, cell]
			)


func test_melee_kills_dummy_in_two_hits_and_ignores_dead_dummy() -> void:
	var dummy := DamageableEntity.new(Facing.cell_front(player.cell, N))
	attacks.add_target(dummy)
	watch_signals(dummy)
	watch_signals(attacks)

	assert_true(attacks.try_melee())
	assert_eq(dummy.hp, 4)
	assert_true(dummy.is_alive())

	assert_true(attacks.try_melee())
	assert_eq(dummy.hp, 0)
	assert_false(dummy.is_alive())
	assert_signal_emit_count(dummy, "died", 1)

	# Swinging again still consumes a turn, stays silent, and does not re-hit dead dummy.
	assert_true(attacks.try_melee())
	assert_eq(turns.get_turn(), 3)
	assert_signal_emit_count(dummy, "damaged", 2)
	assert_signal_not_emitted(attacks, "noise_emitted")


func test_ranged_stops_at_first_dummy_for_every_facing() -> void:
	for dir: Facing.Dir in Facing.Dir.values():
		before_each()
		player.facing = dir
		var step := Facing.offset(dir)
		var first_cell := player.cell + step * 2
		var second_cell := player.cell + step * 3
		var first_dummy := DamageableEntity.new(first_cell)
		var second_dummy := DamageableEntity.new(second_cell)
		attacks.add_target(first_dummy)
		attacks.add_target(second_dummy)

		var resolved: Array = []
		attacks.ranged_resolved.connect(
			func(
				path: Array[Vector2i],
				stop_cell: Vector2i,
				stop_reason: PlayerAttacks.RangedStop,
				hit_target: DamageableEntity,
				damage: int
			) -> void:
				resolved.append([path, stop_cell, stop_reason, hit_target, damage])
		)
		watch_signals(attacks)

		assert_true(attacks.try_ranged())
		assert_eq(turns.get_turn(), 1)
		assert_eq(first_dummy.hp, CombatConfig.DUMMY_HP - CombatConfig.RANGED_DAMAGE)
		assert_eq(second_dummy.hp, CombatConfig.DUMMY_HP, "second dummy shielded by first")
		assert_eq(resolved.size(), 1)
		assert_eq(resolved[0][0], [player.cell + step, first_cell] as Array[Vector2i])
		assert_eq(resolved[0][1], first_cell)
		assert_eq(resolved[0][2], PlayerAttacks.RangedStop.ENTITY)
		assert_eq(resolved[0][3], first_dummy)
		assert_eq(resolved[0][4], CombatConfig.RANGED_DAMAGE)
		assert_signal_emitted_with_parameters(
			attacks, "noise_emitted", [player.cell, CombatConfig.RANGED_NOISE_LOUDNESS]
		)


func test_ranged_stops_at_wall_and_closed_door_for_every_facing() -> void:
	for blocker: GridMapData.Cell in [GridMapData.Cell.WALL, GridMapData.Cell.DOOR_CLOSED]:
		for dir: Facing.Dir in Facing.Dir.values():
			before_each()
			player.facing = dir
			var step := Facing.offset(dir)
			var wall_cell := player.cell + step * 2
			var behind_cell := player.cell + step * 3
			grid.set_cell(wall_cell, blocker)
			var dummy := DamageableEntity.new(behind_cell)
			attacks.add_target(dummy)

			var actions: Array[TurnAction] = []
			turns.player_acted.connect(func(action: TurnAction) -> void: actions.append(action))
			watch_signals(attacks)

			assert_true(attacks.try_ranged())
			assert_eq(turns.get_turn(), 1)
			assert_eq(dummy.hp, CombatConfig.DUMMY_HP, "dummy behind blocker must not be hit")
			assert_eq(actions.size(), 1)
			assert_eq(actions[0].type, TurnAction.Type.RANGED)
			assert_eq(actions[0].payload[PlayerAttacks.STOP_CELL], wall_cell)
			assert_eq(
				actions[0].payload[PlayerAttacks.STOP_REASON],
				PlayerAttacks.RangedStop.BLOCKING_CELL
			)
			assert_eq(actions[0].payload[PlayerAttacks.CELLS], [player.cell + step] as Array[Vector2i])
			assert_signal_emitted_with_parameters(
				attacks, "noise_emitted", [player.cell, CombatConfig.RANGED_NOISE_LOUDNESS]
			)


func test_ranged_stops_at_grid_edge_when_hitting_nothing_for_every_facing() -> void:
	for dir: Facing.Dir in Facing.Dir.values():
		before_each()
		player.facing = dir
		var step := Facing.offset(dir)
		var expected_path: Array[Vector2i] = [
			player.cell + step,
			player.cell + step * 2,
			player.cell + step * 3,
		]

		var actions: Array[TurnAction] = []
		turns.player_acted.connect(func(action: TurnAction) -> void: actions.append(action))
		watch_signals(attacks)

		assert_true(attacks.try_ranged())
		assert_eq(turns.get_turn(), 1)
		assert_eq(actions[0].payload[PlayerAttacks.CELLS], expected_path)
		assert_eq(actions[0].payload[PlayerAttacks.STOP_CELL], expected_path[-1])
		assert_eq(actions[0].payload[PlayerAttacks.STOP_REASON], PlayerAttacks.RangedStop.NONE)
		assert_eq(actions[0].payload[PlayerAttacks.TARGETS], [] as Array[DamageableEntity])
		assert_signal_emitted_with_parameters(
			attacks, "noise_emitted", [player.cell, CombatConfig.RANGED_NOISE_LOUDNESS]
		)


func test_ranged_at_grid_edge_facing_out_hits_nothing_and_makes_noise() -> void:
	player.cell = Vector2i(3, 0)
	player.facing = N
	var actions: Array[TurnAction] = []
	turns.player_acted.connect(func(action: TurnAction) -> void: actions.append(action))
	watch_signals(attacks)

	assert_true(attacks.try_ranged())
	assert_eq(turns.get_turn(), 1)
	assert_eq(actions[0].payload[PlayerAttacks.CELLS], [] as Array[Vector2i])
	assert_eq(actions[0].payload[PlayerAttacks.STOP_CELL], Vector2i(3, 0))
	assert_eq(actions[0].payload[PlayerAttacks.STOP_REASON], PlayerAttacks.RangedStop.NONE)
	assert_signal_emitted_with_parameters(
		attacks, "noise_emitted", [Vector2i(3, 0), CombatConfig.RANGED_NOISE_LOUDNESS]
	)


func test_ranged_passes_through_open_door_and_dead_dummy_and_kills_in_eight_shots() -> void:
	grid.set_cell(Vector2i(3, 2), GridMapData.Cell.DOOR_OPEN)
	var dead_dummy := DamageableEntity.new(Vector2i(3, 1), 0)
	var live_dummy := DamageableEntity.new(Vector2i(3, 0))
	attacks.add_target(dead_dummy)
	attacks.add_target(live_dummy)

	for shot in CombatConfig.DUMMY_HP:
		assert_true(attacks.try_ranged())
		assert_eq(live_dummy.hp, CombatConfig.DUMMY_HP - (shot + 1) * CombatConfig.RANGED_DAMAGE)

	assert_false(live_dummy.is_alive())
	assert_eq(turns.get_turn(), 8)


func test_actors_see_damage_and_cannot_attack_mid_turn() -> void:
	var dummy := DamageableEntity.new(Facing.cell_front(player.cell, N), CombatConfig.MELEE_DAMAGE)
	attacks.add_target(dummy)
	var actor := WatchingActor.new()
	actor.dummy = dummy
	actor.attacks = attacks
	turns.register_actor(actor)
	watch_signals(attacks)

	assert_true(attacks.try_melee())
	assert_eq(actor.seen_hp, [0] as Array[int])
	assert_eq(actor.seen_alive, [false] as Array[bool])
	assert_eq(actor.nested_results, [false, false] as Array[bool])
	assert_eq(turns.get_turn(), 1)
	assert_signal_not_emitted(attacks, "noise_emitted")


func _run_combat_sequence() -> Array:
	before_each()
	grid.set_cell(Vector2i(5, 3), GridMapData.Cell.WALL)
	var d_north := DamageableEntity.new(Vector2i(3, 2))
	var d_east := DamageableEntity.new(Vector2i(4, 3))
	var d_south := DamageableEntity.new(Vector2i(3, 6))
	attacks.add_target(d_north)
	attacks.add_target(d_east)
	attacks.add_target(d_south)

	var trace: Array = []
	attacks.noise_emitted.connect(
		func(cell: Vector2i, loudness: int) -> void: trace.append(["noise", cell, loudness])
	)
	turns.player_acted.connect(
		func(action: TurnAction) -> void:
			trace.append([action.type, turns.get_turn(), d_north.hp, d_east.hp, d_south.hp])
	)

	player.facing = N
	attacks.try_melee()
	player.facing = E
	attacks.try_ranged()
	player.facing = S
	attacks.try_ranged()
	player.facing = W
	attacks.try_ranged()
	return trace


func test_same_combat_sequence_is_deterministic() -> void:
	var first := _run_combat_sequence()
	var second := _run_combat_sequence()
	assert_eq(first, second)


func test_cone_geometry_covers_range_five_and_forty_five_degrees_for_every_facing() -> void:
	var large_grid := GridMapData.new(Vector2i(15, 15), GridMapData.Cell.FLOOR)
	var origin := Vector2i(7, 7)
	for dir: Facing.Dir in Facing.Dir.values():
		var p := PlayerState.new(origin, dir)
		var tm := TurnManager.new()
		var atk := PlayerAttacks.new(large_grid, p, tm)
		var fwd := Facing.offset(dir)
		var side := Vector2i(-fwd.y, fwd.x)
		var cone := atk.get_ranged_cone_cells()

		# In-cone checks: straight at range 5, 45-deg diagonal at (3,3), angled at (4,3) (dist 5).
		assert_has(cone, origin + fwd * 5, "straight at range 5")
		assert_has(cone, origin + fwd * 3 + side * 3, "45-deg diagonal inside range")
		assert_has(cone, origin + fwd * 4 - side * 3, "dist 5 within 45 deg")

		# Out-of-cone checks: origin, behind, side, >45 deg, >5 distance.
		assert_does_not_have(cone, origin)
		assert_does_not_have(cone, origin - fwd)
		assert_does_not_have(cone, origin + side)
		assert_does_not_have(cone, origin + fwd + side * 2, ">45 deg")
		assert_does_not_have(cone, origin + fwd * 6, "beyond range 5")
		assert_does_not_have(cone, origin + fwd * 4 + side * 4, "diagonal dist > 5")


func test_try_ranged_at_rejects_outside_cone_and_blocks_walls_doors_pillars_and_crates() -> void:
	var large_grid := GridMapData.new(Vector2i(15, 15), GridMapData.Cell.FLOOR)
	var origin := Vector2i(7, 7)
	var p := PlayerState.new(origin, E)
	var tm := TurnManager.new()
	var atk := PlayerAttacks.new(large_grid, p, tm)
	var dummy := DamageableEntity.new(origin + Vector2i(4, 2))
	atk.add_target(dummy)

	# Targets outside cone return false without spending AP or dealing damage.
	for invalid: Vector2i in [
		origin,
		origin + Vector2i(-1, 0),
		origin + Vector2i(0, 2),
		origin + Vector2i(1, 2),
		origin + Vector2i(6, 0),
		Vector2i(-1, 7),
	]:
		assert_false(atk.try_ranged_at(invalid), "outside cone %s" % [invalid])
	assert_eq(tm.get_turn(), 0)
	assert_eq(tm.action_points, CombatConfig.PLAYER_ACTION_POINTS)

	# Walls, closed doors, pillars, and crates along the ray block the shot.
	var mid := origin + Vector2i(2, 1)
	for kind in ["wall", "door", "pillar", "crate"]:
		large_grid.set_cell(mid, GridMapData.Cell.FLOOR)
		large_grid.cover.erase(mid)
		match kind:
			"wall":
				large_grid.set_cell(mid, GridMapData.Cell.WALL)
			"door":
				large_grid.set_cell(mid, GridMapData.Cell.DOOR_CLOSED)
			"pillar":
				large_grid.set_cell(mid, GridMapData.Cell.WALL)
				large_grid.cover[mid] = GridMapData.Cover.PILLAR
			"crate":
				large_grid.cover[mid] = GridMapData.Cover.CRATE
		assert_does_not_have(atk.get_ranged_cone_cells(), dummy.cell, kind)
		assert_true(atk.try_ranged_at(dummy.cell), kind)
		assert_eq(dummy.hp, CombatConfig.DUMMY_HP, "blocked by %s" % kind)

	# Clear blocker -> angled bullet hits dummy.
	large_grid.set_cell(mid, GridMapData.Cell.FLOOR)
	large_grid.cover.erase(mid)
	assert_has(atk.get_ranged_cone_cells(), dummy.cell)
	assert_true(atk.try_ranged_at(dummy.cell))
	assert_eq(dummy.hp, CombatConfig.DUMMY_HP - CombatConfig.RANGED_DAMAGE)


func test_try_ranged_at_hits_first_enemy_along_angled_path_or_two_with_piercing() -> void:
	var large_grid := GridMapData.new(Vector2i(15, 15), GridMapData.Cell.FLOOR)
	var origin := Vector2i(7, 7)
	var p := PlayerState.new(origin, E)
	var tm := TurnManager.new()
	var atk := PlayerAttacks.new(large_grid, p, tm)
	var first := DamageableEntity.new(origin + Vector2i(2, 1), 4)
	var second := DamageableEntity.new(origin + Vector2i(4, 2), 4)
	atk.add_target(first)
	atk.add_target(second)

	# Aiming at second hits first and stops without piercing.
	assert_true(atk.try_ranged_at(second.cell))
	assert_eq(first.hp, 3)
	assert_eq(second.hp, 4)

	# With piercing_shot owned, aiming at first pierces through to second.
	var upgrades := RunUpgrades.new(PlayerHealth.new())
	upgrades.apply_purchase([&"piercing_shot"])
	atk.set_upgrades(upgrades)
	assert_true(atk.try_ranged_at(first.cell))
	assert_eq(first.hp, 2)
	assert_eq(second.hp, 3)
