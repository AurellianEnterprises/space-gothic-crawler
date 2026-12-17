extends GutTest

const START := Vector2i(2, 3)

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var attacks: PlayerAttacks
var upgrades: RunUpgrades


func before_each() -> void:
	grid = GridMapData.new(Vector2i(9, 7), GridMapData.Cell.FLOOR)
	player = PlayerState.new(START)
	player.facing = Facing.Dir.EAST
	turns = TurnManager.new()
	attacks = PlayerAttacks.new(grid, player, turns)
	upgrades = RunUpgrades.new(PlayerHealth.new())
	attacks.set_upgrades(upgrades)


func _target(cell: Vector2i, hp := 10) -> DamageableEntity:
	var target := DamageableEntity.new(cell, hp)
	attacks.add_target(target)
	return target


func test_sweep_hits_both_flanks_in_every_direction() -> void:
	for facing: Facing.Dir in Facing.Dir.values():
		player.facing = facing
		var left := _target(Facing.cell_left(START, facing))
		var right := _target(Facing.cell_right(START, facing))
		var rear := _target(Facing.cell_behind(START, facing))
		assert_eq(attacks.get_melee_cells().size(), 3)
		assert_true(attacks.try_melee())
		assert_eq([left.hp, right.hp, rear.hp], [10, 10, 10])
		upgrades.apply_purchase([&"keen_edge", &"wide_sweep"])
		assert_eq(attacks.get_melee_cells().size(), 5)
		assert_true(attacks.try_melee())
		assert_eq([left.hp, right.hp, rear.hp], [5, 5, 10])
		before_each()


func test_piercing_skips_dead_targets_and_stops_at_second_live_target() -> void:
	var first := _target(START + Vector2i.RIGHT)
	_target(START + Vector2i.RIGHT * 2, 0)
	var second := _target(START + Vector2i.RIGHT * 3)
	var third := _target(START + Vector2i.RIGHT * 4)
	assert_true(attacks.try_ranged())
	assert_eq([first.hp, second.hp, third.hp], [9, 10, 10])
	upgrades.apply_purchase([&"true_aim", &"piercing_shot"])
	watch_signals(attacks)
	assert_true(attacks.try_ranged())
	assert_eq([first.hp, second.hp, third.hp], [7, 8, 10])
	var shot: Array = get_signal_parameters(attacks, "ranged_resolved")
	assert_eq(shot[0].size(), 3)
	assert_eq(shot[1], second.cell)
	assert_signal_emit_count(attacks, "noise_emitted", 1)


func test_piercing_stops_at_solid_cells() -> void:
	upgrades.apply_purchase([&"true_aim", &"piercing_shot"])
	var first := _target(START + Vector2i.RIGHT)
	var second := _target(START + Vector2i.RIGHT * 3)
	for obstacle in [GridMapData.Cell.WALL, GridMapData.Cell.DOOR_CLOSED]:
		grid.set_cell(START + Vector2i.RIGHT * 2, obstacle)
		assert_true(attacks.try_ranged())
		assert_eq(second.hp, 10)
	assert_eq(first.hp, 6)


func test_discounted_dash_respects_blockers_and_four_full_turns() -> void:
	upgrades.apply_purchase([&"dash"])
	var movement := PlayerMovement.new(grid, player, turns)
	var wall_cell := START + Vector2i.RIGHT
	var far_dash := START + Vector2i(3, 0)
	var out_of_range := START + Vector2i(4, 0)
	grid.set_cell(wall_cell, GridMapData.Cell.WALL)
	# Wall at (3,3) forces a 5-step detour to (5,3) and pushes (6,3) to 6 steps (out of range).
	assert_false(movement.try_move_to(wall_cell))
	assert_false(movement.try_move_to(out_of_range))
	var path := movement.find_path(far_dash)
	assert_eq(path.size(), CombatConfig.PLAYER_DASH_RANGE)
	assert_false(path.has(wall_cell))
	assert_true(movement.try_move_to(far_dash))
	assert_eq(turns.action_points, 1)
	assert_true(movement.reachable_cells().dash.is_empty())
	assert_true(movement.try_turn(Facing.Dir.NORTH))
	assert_eq(turns.dash.cooldown, 4)
	assert_true(movement.try_move_to(START))
	assert_eq(turns.get_turn(), 2)
	for remaining in [3, 2, 1]:
		assert_eq(turns.dash.cooldown, remaining)
		turns.submit_action(TurnAction.wait())
	assert_true(movement.try_turn(Facing.Dir.WEST))
	assert_has(movement.reachable_cells().dash, far_dash)
	assert_true(movement.try_move_to(far_dash))
	assert_eq(turns.dash.cooldown, 4)


func test_run_and_gun_restricts_remaining_point() -> void:
	upgrades.apply_purchase([&"run_and_gun"])
	var movement := PlayerMovement.new(grid, player, turns)
	var slot := PlayerUtility.new(grid, player, turns, attacks)
	slot.equip(ShoveAbility.new(upgrades))
	assert_true(attacks.try_melee())
	assert_eq(turns.action_points, 1)
	assert_false(attacks.try_ranged())
	assert_false(slot.try_use())
	assert_false(turns.submit_action(TurnAction.wait()))
	assert_true(movement.try_move(Facing.Dir.NORTH))
	assert_eq(turns.get_turn(), 1)
	assert_true(movement.try_move(Facing.Dir.SOUTH))
	assert_true(attacks.try_ranged())
	assert_eq(turns.get_turn(), 2)
