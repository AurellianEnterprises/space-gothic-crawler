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


func test_dash_stops_before_each_blocker_at_either_distance() -> void:
	for kind in ["wall", "door", "enemy", "cage", "elevator", "clear"]:
		for distance in [1, 2]:
			before_each()
			var cell: Vector2i = START + Vector2i.RIGHT * distance
			var elevator := Vector2i.ZERO
			match kind:
				"wall": grid.set_cell(cell, GridMapData.Cell.WALL)
				"door": grid.set_cell(cell, GridMapData.Cell.DOOR_CLOSED)
				"enemy": _target(cell)
				"cage": grid.movement_blocker = cell
				"elevator": elevator = cell
				"clear": _target(cell, 0)
			var slot := PlayerUtility.new(grid, player, turns, attacks)
			slot.equip(DashAbility.new(elevator))
			var steps: int = 2 if kind == "clear" else distance - 1
			assert_eq(slot.try_use(), steps > 0, kind)
			assert_eq(player.cell, START + Vector2i.RIGHT * steps, kind)
			assert_eq(player.facing, Facing.Dir.EAST)
			assert_eq(turns.get_turn(), 1 if steps else 0)
			assert_eq(slot.cooldown_remaining, 4 if steps else 0)
			for remaining in range(4, 0, -1):
				if steps == 0:
					break
				assert_false(slot.try_use())
				turns.submit_action(TurnAction.wait())
				assert_eq(slot.cooldown_remaining, remaining - 1)
