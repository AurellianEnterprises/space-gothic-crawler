extends GutTest

var _viewport: SubViewport


func before_each() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1080, 1920)
	add_child_autofree(_viewport)


func _spawn_main(seed_value: int, depth: int) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	_viewport.add_child(main)
	return main


func _find_floor_with(min_crates: int, min_pillars: int, crates_only: bool = false) -> Dictionary:
	for depth in range(3, CombatConfig.BOSS_FLOOR + 1):
		for seed_value in range(1, 200):
			var data := FloorGenerator.generate(seed_value, depth)
			var crates: Array[Vector2i] = []
			var pillars: Array[Vector2i] = []
			for cell: Vector2i in data.grid.cover:
				if data.grid.cover[cell] == GridMapData.Cover.CRATE:
					crates.append(cell)
				else:
					pillars.append(cell)
			if crates_only and not pillars.is_empty():
				continue
			if crates.size() >= min_crates and pillars.size() >= min_pillars:
				crates.sort()
				pillars.sort()
				return {
					"seed": seed_value,
					"depth": depth,
					"crates": crates,
					"pillars": pillars,
				}
	return {}


func test_damage_crate_lowers_half_points_and_breaks_at_sixteen() -> void:
	assert_eq(CombatConfig.CRATE_HP_IN_MELEE_HITS, 2)
	assert_eq(CombatConfig.ENEMY_CRATE_DAMAGE_NUMERATOR, 3)
	assert_eq(CombatConfig.crate_max_half_points(), 16)

	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	var crate := Vector2i(2, 2)
	grid.set_cell(crate, GridMapData.Cell.WALL)
	grid.cover[crate] = GridMapData.Cover.CRATE

	var hits: Array[Array] = []
	var broken: Array[Vector2i] = []
	grid.crate_hit.connect(func(cell: Vector2i, hp: int) -> void: hits.append([cell, hp]))
	grid.crate_broken.connect(func(cell: Vector2i) -> void: broken.append(cell))

	assert_false(grid.crate_hp.has(crate))
	assert_eq(grid.get_crate_hp(crate), 16)

	# Non-positive damage does nothing.
	assert_false(grid.damage_crate(crate, 0))
	assert_false(grid.damage_crate(crate, -4))
	assert_false(grid.crate_hp.has(crate))
	assert_eq(hits.size(), 0)
	assert_eq(broken.size(), 0)

	# Exact half-point tracking: 3 + 8 + 2 + 3 = 16 breaks the crate.
	assert_false(grid.damage_crate(crate, 3))
	assert_eq(grid.crate_hp[crate], 13)
	assert_eq(grid.get_crate_hp(crate), 13)
	assert_eq(grid.get_cell(crate), GridMapData.Cell.WALL)
	assert_true(grid.cover.has(crate))

	assert_false(grid.damage_crate(crate, 8))
	assert_eq(grid.crate_hp[crate], 5)
	assert_eq(grid.get_crate_hp(crate), 5)

	assert_false(grid.damage_crate(crate, 2))
	assert_eq(grid.crate_hp[crate], 3)
	assert_eq(broken.size(), 0)

	assert_true(grid.damage_crate(crate, 3))
	assert_false(grid.cover.has(crate))
	assert_false(grid.crate_hp.has(crate))
	assert_true(grid.broken_crates.has(crate))
	assert_eq(grid.get_crate_hp(crate), 0)
	assert_eq(grid.get_cell(crate), GridMapData.Cell.FLOOR)
	assert_eq(hits, [[crate, 13], [crate, 5], [crate, 3], [crate, 0]])
	assert_eq(broken, [crate])

	# Damaging the broken cell again does nothing.
	assert_false(grid.damage_crate(crate, 8))
	assert_eq(hits.size(), 4)
	assert_eq(broken.size(), 1)

	# Single-hit overkill breaks cleanly with 0 remaining.
	var second := Vector2i(3, 2)
	grid.set_cell(second, GridMapData.Cell.WALL)
	grid.cover[second] = GridMapData.Cover.CRATE
	assert_true(grid.damage_crate(second, 25))
	assert_false(grid.cover.has(second))
	assert_false(grid.crate_hp.has(second))
	assert_eq(grid.get_cell(second), GridMapData.Cell.FLOOR)
	assert_eq(hits[-1], [second, 0])
	assert_eq(broken, [crate, second])


func test_pillars_and_non_cover_cells_ignore_damage_crate() -> void:
	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	var pillar := Vector2i(1, 1)
	var wall := Vector2i(2, 1)
	var floor_cell := Vector2i(3, 1)
	var door := Vector2i(4, 1)
	var outside := Vector2i(-1, 0)
	grid.set_cell(pillar, GridMapData.Cell.WALL)
	grid.cover[pillar] = GridMapData.Cover.PILLAR
	grid.set_cell(wall, GridMapData.Cell.WALL)
	grid.set_cell(door, GridMapData.Cell.DOOR_CLOSED)

	var hits := 0
	var breaks := 0
	grid.crate_hit.connect(func(_c: Vector2i, _hp: int) -> void: hits += 1)
	grid.crate_broken.connect(func(_c: Vector2i) -> void: breaks += 1)

	for cell: Vector2i in [pillar, wall, floor_cell, door, outside]:
		assert_false(grid.damage_crate(cell, 16), str(cell))

	assert_eq(hits, 0)
	assert_eq(breaks, 0)
	assert_true(grid.crate_hp.is_empty())
	assert_true(grid.broken_crates.is_empty())
	assert_eq(grid.cover.get(pillar), GridMapData.Cover.PILLAR)
	assert_eq(grid.get_cell(pillar), GridMapData.Cell.WALL)
	assert_false(grid.is_walkable(pillar))
	assert_eq(grid.get_crate_hp(pillar), 0)
	assert_eq(grid.get_cell(wall), GridMapData.Cell.WALL)
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)


func test_broken_crate_unblocks_movement_sight_shots_and_occupancy() -> void:
	var grid := GridMapData.new(Vector2i(7, 3), GridMapData.Cell.FLOOR)
	var crate := Vector2i(2, 1)
	grid.set_cell(crate, GridMapData.Cell.WALL)
	grid.cover[crate] = GridMapData.Cover.CRATE

	var player := PlayerState.new(Vector2i(1, 1), Facing.Dir.EAST)
	var turns := TurnManager.new()
	var movement := PlayerMovement.new(grid, player, turns)
	var attacks := PlayerAttacks.new(grid, player, turns)
	var demon := BasicDemon.new(Vector2i(3, 1), grid, player)
	demon.awake = true
	attacks.add_target(demon)

	# Both intact and damaged crates block movement, sight and shots.
	for half_points in [0, 8]:
		if half_points > 0:
			assert_false(grid.damage_crate(crate, half_points))
		assert_false(grid.is_walkable(crate))
		assert_false(movement.try_move(Facing.Dir.EAST))
		assert_eq(player.cell, Vector2i(1, 1))
		assert_false(BasicDemon.has_line_of_sight(grid, demon.cell, player.cell))
		var hp_before := demon.hp
		assert_true(attacks.try_ranged())
		assert_eq(demon.hp, hp_before)
		turns.set_turn(turns.get_turn() + 1)

	# Breaking the crate opens movement, sight, shots and occupancy.
	var broke_cells: Array[Vector2i] = []
	grid.crate_broken.connect(func(c: Vector2i) -> void: broke_cells.append(c))
	assert_true(grid.damage_crate(crate, 8))
	assert_eq(broke_cells, [crate])
	assert_eq(grid.get_cell(crate), GridMapData.Cell.FLOOR)
	assert_true(grid.is_walkable(crate))
	assert_false(grid.cover.has(crate))
	assert_false(grid.crate_hp.has(crate))
	assert_true(BasicDemon.has_line_of_sight(grid, demon.cell, player.cell))

	# Shot passes through the broken crate cell and hits the enemy.
	var hp_before := demon.hp
	assert_true(attacks.try_ranged())
	assert_lt(demon.hp, hp_before)

	# Enemy can path onto and occupy the broken crate cell.
	demon.take_turn(1)
	assert_eq(demon.cell, crate)

	# Once the enemy leaves, the knight can step onto the broken crate cell.
	demon.cell = Vector2i(5, 1)
	turns.set_turn(turns.get_turn() + 1)
	assert_true(movement.try_move(Facing.Dir.EAST))
	assert_eq(player.cell, crate)


func test_snapshot_roundtrip_keeps_damaged_and_broken_crates_and_omits_when_untouched() -> void:
	var found := _find_floor_with(3, 1)
	assert_false(found.is_empty(), "expected a floor with >= 3 crates and >= 1 pillar")
	var seed_value: int = found["seed"]
	var depth: int = found["depth"]
	var crates: Array[Vector2i] = found["crates"]
	var pillar: Vector2i = found["pillars"][0]

	var source := _spawn_main(seed_value, depth)
	var clean_snap := RunSnapshot.capture(source)
	assert_false(clean_snap.has("crate_hp"), "untouched save omits crate_hp")
	assert_false(clean_snap.has("broken_crates"), "untouched save omits broken_crates")

	var damaged_cell := crates[0]
	var broken_for_player := crates[1]
	var broken_for_enemy := crates[2]
	assert_false(source.floor_data.grid.damage_crate(damaged_cell, 5))
	assert_true(source.floor_data.grid.damage_crate(broken_for_player, 16))
	assert_true(source.floor_data.grid.damage_crate(broken_for_enemy, 16))
	source.player.cell = broken_for_player
	# Place a normal enemy on the second broken crate cell to verify enemy occupancy restores.
	var moved_enemy: DamageableEntity = null
	for enemy: DamageableEntity in source.enemies:
		if enemy is BasicDemon:
			enemy.cell = broken_for_enemy
			moved_enemy = enemy
			break
	assert_not_null(moved_enemy)

	var snap := RunSnapshot.capture(source)
	assert_eq(snap.get("crate_hp"), [{"cell": [damaged_cell.x, damaged_cell.y], "hp": 11}])
	var expected_broken: Array = [broken_for_player, broken_for_enemy]
	expected_broken.sort()
	assert_eq(
		snap.get("broken_crates"),
		expected_broken.map(func(c: Vector2i) -> Array: return [c.x, c.y])
	)
	source.free()

	var decoded: Variant = JSON.parse_string(JSON.stringify(snap))
	var target := _spawn_main(1, 1)
	assert_eq(RunSnapshot.restore(target, decoded), OK)

	var grid: GridMapData = target.floor_data.grid
	assert_eq(grid.cover.get(damaged_cell), GridMapData.Cover.CRATE)
	assert_eq(grid.get_cell(damaged_cell), GridMapData.Cell.WALL)
	assert_eq(grid.crate_hp.get(damaged_cell), 11)
	assert_eq(grid.get_crate_hp(damaged_cell), 11)

	for cell: Vector2i in [broken_for_player, broken_for_enemy]:
		assert_false(grid.cover.has(cell))
		assert_false(grid.crate_hp.has(cell))
		assert_true(grid.broken_crates.has(cell))
		assert_eq(grid.get_cell(cell), GridMapData.Cell.FLOOR)
		assert_true(grid.is_walkable(cell))

	assert_eq(grid.cover.get(pillar), GridMapData.Cover.PILLAR)
	assert_eq(grid.get_cell(pillar), GridMapData.Cell.WALL)
	assert_eq(target.player.cell, broken_for_player)
	assert_true(target.enemies.any(func(e: DamageableEntity) -> bool: return e.cell == broken_for_enemy))

	# Re-saving after restore preserves crate state identically.
	var resaved := RunSnapshot.capture(target)
	assert_eq(resaved.get("crate_hp"), snap.get("crate_hp"))
	assert_eq(resaved.get("broken_crates"), snap.get("broken_crates"))
	assert_true(resaved.get("with_cover"))


func test_snapshot_roundtrip_breaking_all_crates_on_crate_only_floor() -> void:
	var found := _find_floor_with(1, 0, true)
	assert_false(found.is_empty(), "expected a crate-only floor")
	var crates: Array[Vector2i] = found["crates"]

	var source := _spawn_main(found["seed"], found["depth"])
	for cell: Vector2i in crates:
		assert_true(source.floor_data.grid.damage_crate(cell, 16))
	assert_true(source.floor_data.grid.cover.is_empty())

	var snap := RunSnapshot.capture(source)
	assert_true(snap.get("with_cover"), "with_cover stays true when all cover cells were broken crates")
	assert_eq(snap.get("broken_crates").size(), crates.size())
	source.free()

	var target := _spawn_main(1, 1)
	assert_eq(RunSnapshot.restore(target, JSON.parse_string(JSON.stringify(snap))), OK)
	assert_true(target.floor_data.grid.cover.is_empty())
	for cell: Vector2i in crates:
		assert_eq(target.floor_data.grid.get_cell(cell), GridMapData.Cell.FLOOR)
		assert_true(target.floor_data.grid.broken_crates.has(cell))


func test_snapshot_rejects_malformed_crate_data_and_unbroken_occupancy() -> void:
	var found := _find_floor_with(2, 1)
	assert_false(found.is_empty())
	var crates: Array[Vector2i] = found["crates"]
	var pillar: Vector2i = found["pillars"][0]
	var crate_a := crates[0]
	var crate_b := crates[1]

	var source := _spawn_main(found["seed"], found["depth"])
	var base := RunSnapshot.capture(source)
	var plain_floor: Vector2i = source.floor_data.start_cell
	var plain_wall := Vector2i(0, 0)
	source.free()

	var target := _spawn_main(1, 1)
	var before_seed: int = target.run_seed

	var bad_snaps: Array[Dictionary] = []

	# Non-array container fields.
	for bad_container: Variant in [null, {}, "bad", 7]:
		var s1 := base.duplicate(true)
		s1["crate_hp"] = bad_container
		bad_snaps.append(s1)
		var s2 := base.duplicate(true)
		s2["broken_crates"] = bad_container
		bad_snaps.append(s2)

	# Out-of-range or non-integer HP values.
	for bad_hp: Variant in [0, -1, -16, 16, 17, 100, 1.5, "8", true, null]:
		var s := base.duplicate(true)
		s["crate_hp"] = [{"cell": [crate_a.x, crate_a.y], "hp": bad_hp}]
		bad_snaps.append(s)

	# Missing HP key or malformed entry.
	var missing_hp := base.duplicate(true)
	missing_hp["crate_hp"] = [{"cell": [crate_a.x, crate_a.y]}]
	bad_snaps.append(missing_hp)
	var non_dict_entry := base.duplicate(true)
	non_dict_entry["crate_hp"] = [[crate_a.x, crate_a.y]]
	bad_snaps.append(non_dict_entry)

	# Pillar, floor, wall, out-of-bounds cells in crate_hp and broken_crates.
	for non_crate: Vector2i in [pillar, plain_floor, plain_wall, Vector2i(-1, -1)]:
		var s_hp := base.duplicate(true)
		s_hp["crate_hp"] = [{"cell": [non_crate.x, non_crate.y], "hp": 8}]
		bad_snaps.append(s_hp)
		var s_br := base.duplicate(true)
		s_br["broken_crates"] = [[non_crate.x, non_crate.y]]
		bad_snaps.append(s_br)

	# Duplicate cells within crate_hp, within broken_crates, or across both.
	var dup_hp := base.duplicate(true)
	dup_hp["crate_hp"] = [
		{"cell": [crate_a.x, crate_a.y], "hp": 8},
		{"cell": [crate_a.x, crate_a.y], "hp": 6},
	]
	bad_snaps.append(dup_hp)

	var dup_broken := base.duplicate(true)
	dup_broken["broken_crates"] = [
		[crate_a.x, crate_a.y],
		[crate_a.x, crate_a.y],
	]
	bad_snaps.append(dup_broken)

	var both_damaged_and_broken := base.duplicate(true)
	both_damaged_and_broken["crate_hp"] = [{"cell": [crate_a.x, crate_a.y], "hp": 8}]
	both_damaged_and_broken["broken_crates"] = [[crate_a.x, crate_a.y]]
	bad_snaps.append(both_damaged_and_broken)

	# Knight standing on an unbroken crate (intact and damaged).
	var knight_intact := base.duplicate(true)
	knight_intact["cell"] = [crate_a.x, crate_a.y]
	bad_snaps.append(knight_intact)

	var knight_damaged := base.duplicate(true)
	knight_damaged["crate_hp"] = [{"cell": [crate_a.x, crate_a.y], "hp": 1}]
	knight_damaged["cell"] = [crate_a.x, crate_a.y]
	bad_snaps.append(knight_damaged)

	# Enemy standing on an unbroken crate (intact and damaged).
	assert_gt(base.enemies.size(), 0)
	var enemy_intact := base.duplicate(true)
	enemy_intact["enemies"][0]["cell"] = [crate_b.x, crate_b.y]
	bad_snaps.append(enemy_intact)

	var enemy_damaged := base.duplicate(true)
	enemy_damaged["crate_hp"] = [{"cell": [crate_b.x, crate_b.y], "hp": 4}]
	enemy_damaged["enemies"][0]["cell"] = [crate_b.x, crate_b.y]
	bad_snaps.append(enemy_damaged)

	for i in bad_snaps.size():
		assert_eq(
			RunSnapshot.restore(target, bad_snaps[i]),
			ERR_INVALID_DATA,
			"bad snapshot #%d must be rejected" % i
		)
	assert_eq(target.run_seed, before_seed, "rejected restores must not mutate target")

	# Format v1 saves reject crate fields too.
	var v1 := {
		"format_version": 1,
		"run_seed": 42,
		"floor_index": 3,
		"turn": 0,
		"health": {"current": 6, "max": 6, "directional_defense": false},
		"currency": 0,
		"sanctified_floors": [],
		"upgrades": {},
		"utility": {"id": "shove", "cooldown": 0},
		"boss_defeated": false,
		"run_won": false,
		"crate_hp": [],
	}
	assert_eq(RunSnapshot.validate(v1), ERR_INVALID_DATA)
	v1.erase("crate_hp")
	v1["broken_crates"] = []
	assert_eq(RunSnapshot.validate(v1), ERR_INVALID_DATA)


func test_older_saves_without_crate_fields_load_with_intact_crates() -> void:
	var found := _find_floor_with(2, 1)
	assert_false(found.is_empty())
	var crates: Array[Vector2i] = found["crates"]

	var source := _spawn_main(found["seed"], found["depth"])
	var legacy := RunSnapshot.capture(source)
	assert_false(legacy.has("crate_hp"))
	assert_false(legacy.has("broken_crates"))

	# Mutate crates in the live scene before restoring the older save.
	assert_false(source.floor_data.grid.damage_crate(crates[0], 6))
	assert_true(source.floor_data.grid.damage_crate(crates[1], 16))
	assert_eq(RunSnapshot.restore(source, JSON.parse_string(JSON.stringify(legacy))), OK)

	var grid: GridMapData = source.floor_data.grid
	assert_true(grid.crate_hp.is_empty())
	assert_true(grid.broken_crates.is_empty())
	for cell: Vector2i in crates:
		assert_eq(grid.cover.get(cell), GridMapData.Cover.CRATE)
		assert_eq(grid.get_cell(cell), GridMapData.Cell.WALL)
		assert_eq(grid.get_crate_hp(cell), CombatConfig.crate_max_half_points())
