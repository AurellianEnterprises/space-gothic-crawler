extends GutTest
## Knight melee, shots and Charged Shot damaging crates (#270).

const N := Facing.Dir.NORTH
const E := Facing.Dir.EAST

var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var attacks: PlayerAttacks


func before_each() -> void:
	grid = GridMapData.new(Vector2i(9, 9), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(4, 4), N)
	turns = TurnManager.new()
	attacks = PlayerAttacks.new(grid, player, turns)


func _place(cell: Vector2i, kind: GridMapData.Cover) -> void:
	grid.set_cell(cell, GridMapData.Cell.WALL)
	grid.cover[cell] = kind


func _upgrade(ids: Array[StringName]) -> void:
	var upgrades := RunUpgrades.new(PlayerHealth.new())
	upgrades.apply_purchase(ids)
	attacks.set_upgrades(upgrades)


func _hits_to_break(cell: Vector2i, attack: Callable) -> int:
	var count := 0
	while grid.cover.has(cell) and count < 50:
		assert_true(attack.call())
		count += 1
	return count


func test_two_base_melee_hits_break_a_crate() -> void:
	var crate := Vector2i(4, 3)
	_place(crate, GridMapData.Cover.CRATE)
	assert_true(attacks.try_melee())
	assert_eq(grid.get_crate_hp(crate), 8)
	assert_true(grid.cover.has(crate))
	assert_false(grid.is_walkable(crate))
	assert_true(attacks.try_melee())
	assert_false(grid.cover.has(crate))
	assert_eq(grid.get_cell(crate), GridMapData.Cell.FLOOR)
	assert_true(grid.is_walkable(crate))
	assert_true(grid.broken_crates.has(crate))


func test_upgraded_melee_still_takes_two_hits() -> void:
	for ids: Array[StringName] in [[&"keen_edge"] as Array[StringName], [&"keen_edge", &"keen_edge"] as Array[StringName]]:
		before_each()
		_upgrade(ids)
		var crate := Vector2i(4, 3)
		_place(crate, GridMapData.Cover.CRATE)
		assert_eq(_hits_to_break(crate, attacks.try_melee), 2, "melee %d" % turns.upgrades.melee_damage())


func test_eight_base_shots_break_a_crate_and_upgraded_shots_take_fewer() -> void:
	var expected := {0: 8, 1: 4, 2: 3}
	for level: int in expected:
		before_each()
		var ids: Array[StringName] = []
		for i in level:
			ids.append(&"true_aim")
		_upgrade(ids)
		var crate := Vector2i(4, 1)
		_place(crate, GridMapData.Cover.CRATE)
		assert_eq(_hits_to_break(crate, attacks.try_ranged), expected[level], "shot level %d" % level)


func test_shot_through_broken_crate_is_no_longer_blocked() -> void:
	var crate := Vector2i(4, 2)
	_place(crate, GridMapData.Cover.CRATE)
	var dummy := DamageableEntity.new(Vector2i(4, 1))
	attacks.add_target(dummy)
	grid.damage_crate(crate, 14)
	assert_true(attacks.try_ranged())
	assert_false(grid.cover.has(crate))
	assert_eq(dummy.hp, dummy.max_hp, "the breaking shot stops at the crate")
	assert_true(attacks.try_ranged())
	assert_lt(dummy.hp, dummy.max_hp)


func test_charged_shot_stopped_by_crate_deals_its_damage_times_two() -> void:
	var crate := Vector2i(4, 1)
	_place(crate, GridMapData.Cover.CRATE)
	assert_true(attacks.try_charged_release())
	var expected := maxi(0, CombatConfig.crate_max_half_points() - CombatConfig.CHARGED_SHOT_DAMAGE * 2)
	assert_eq(grid.get_crate_hp(crate), expected)
	if expected == 0:
		assert_false(grid.cover.has(crate))


func test_pillars_take_no_damage_and_keep_blocking() -> void:
	var front := Vector2i(4, 3)
	_place(front, GridMapData.Cover.PILLAR)
	var hits: Array = []
	grid.crate_hit.connect(func(cell: Vector2i, hp: int) -> void: hits.append([cell, hp]))
	for i in 3:
		assert_true(attacks.try_melee())
		assert_true(attacks.try_ranged())
	assert_true(attacks.try_charged_release())
	assert_eq(grid.cover.get(front), GridMapData.Cover.PILLAR)
	assert_eq(grid.get_cell(front), GridMapData.Cell.WALL)
	assert_false(grid.crate_hp.has(front))
	assert_eq(hits, [])


func test_wide_sweep_side_cells_hit_a_crate() -> void:
	_upgrade([&"wide_sweep"])
	var side := Facing.cell_left(player.cell, player.facing)
	_place(side, GridMapData.Cover.CRATE)
	assert_true(attacks.try_melee())
	assert_eq(grid.get_crate_hp(side), 8)


func test_melee_without_wide_sweep_misses_side_crate() -> void:
	var side := Facing.cell_left(player.cell, player.facing)
	_place(side, GridMapData.Cover.CRATE)
	assert_true(attacks.try_melee())
	assert_eq(grid.get_crate_hp(side), 16)


func test_piercing_shot_stops_at_crate_and_damages_it_once() -> void:
	_upgrade([&"piercing_shot"])
	var crate := Vector2i(4, 2)
	_place(crate, GridMapData.Cover.CRATE)
	var behind := DamageableEntity.new(Vector2i(4, 1))
	attacks.add_target(behind)
	assert_true(attacks.try_ranged())
	assert_eq(grid.get_crate_hp(crate), 14)
	assert_eq(behind.hp, behind.max_hp)


func test_diagonal_squeeze_between_solid_corners_damages_no_crate() -> void:
	# Shooting north-east from (4,4): the corners (5,4) and (4,3) are both solid.
	var corner_a := Vector2i(5, 4)
	var corner_b := Vector2i(4, 3)
	_place(corner_a, GridMapData.Cover.CRATE)
	_place(corner_b, GridMapData.Cover.CRATE)
	player.facing = N
	var hits: Array = []
	grid.crate_hit.connect(func(cell: Vector2i, hp: int) -> void: hits.append([cell, hp]))
	assert_true(attacks.try_ranged_at(Vector2i(6, 2)))
	assert_eq(hits, [])
	assert_eq(grid.get_crate_hp(corner_a), 16)
	assert_eq(grid.get_crate_hp(corner_b), 16)


func test_crate_drops_are_deterministic_and_split_fifty_twenty_five_twenty_five() -> void:
	var counts := {CrateDrops.Drop.NONE: 0, CrateDrops.Drop.POTION: 0, CrateDrops.Drop.CURRENCY: 0}
	var total := 0
	for seed_value in range(1, 101):
		for floor_index in range(3, 7):
			for x in 5:
				var cell := Vector2i(x, seed_value % 7)
				var drop := CrateDrops.roll(seed_value, floor_index, cell)
				assert_eq(CrateDrops.roll(seed_value, floor_index, cell), drop)
				counts[drop] += 1
				total += 1
	assert_almost_eq(float(counts[CrateDrops.Drop.NONE]) / total, 0.5, 0.05)
	assert_almost_eq(float(counts[CrateDrops.Drop.POTION]) / total, 0.25, 0.05)
	assert_almost_eq(float(counts[CrateDrops.Drop.CURRENCY]) / total, 0.25, 0.05)


func test_crate_drop_roll_does_not_touch_rng_streams() -> void:
	RngService.start_run(77)
	var before := RngService.stream(&"cover").randi()
	RngService.start_run(77)
	CrateDrops.roll(77, 3, Vector2i(2, 2))
	assert_eq(RngService.stream(&"cover").randi(), before)
