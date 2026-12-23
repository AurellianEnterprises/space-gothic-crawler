extends GutTest
## Enemy telegraphs, shots and grenade blasts damaging and breaking crates (#271).

const MAIN_SCENE := "res://scenes/main.tscn"

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_main(seed_value: int = 42, depth: int = 3) -> Node2D:
	var instance: Node2D = load(MAIN_SCENE).instantiate()
	instance.run_seed = seed_value
	instance.floor_index = depth
	viewport.add_child(instance)
	return instance


## Replaces the floor grid with an open arena and removes default floor enemies so tests
## can position enemies, the knight and cover freely without interference.
func _clear_arena(main: Node2D, size: Vector2i = Vector2i(15, 15)) -> GridMapData:
	for enemy in main.enemies.duplicate():
		main.turns.unregister_actor(enemy)
		main.currency.unwatch(enemy)
		main._remove_enemy(enemy)
	main.hazard_field.clear()
	main.telegraph_board.clear()
	main.potions.clear()
	main.chests.clear()
	var grid := GridMapData.new(size, GridMapData.Cell.FLOOR)
	grid.crate_hit.connect(main._on_crate_hit)
	grid.crate_broken.connect(main._on_crate_broken)
	main.floor_data.grid = grid
	main._floor_view.show_grid(grid, SectorConfig.for_floor(main.floor_index))
	return grid


func _place_cover(grid: GridMapData, cell: Vector2i, kind: GridMapData.Cover) -> void:
	grid.set_cell(cell, GridMapData.Cell.WALL)
	grid.cover[cell] = kind


func _register_enemy(main: Node2D, enemy: DamageableEntity) -> void:
	var view := Sprite2D.new()
	main.register_enemy(enemy, view, RewardConfig.Tier.NORMAL)


func _find_crate(drop: CrateDrops.Drop) -> Dictionary:
	for depth in range(3, CombatConfig.BOSS_FLOOR):
		for seed_value in range(1, 200):
			var data := FloorGenerator.generate(seed_value, depth)
			var crates: Array[Vector2i] = []
			for cell: Vector2i in data.grid.cover:
				if data.grid.cover[cell] == GridMapData.Cover.CRATE:
					crates.append(cell)
			crates.sort()
			for cell in crates:
				if CrateDrops.roll(seed_value, depth, cell) == drop:
					return {"seed": seed_value, "depth": depth, "cell": cell}
	return {}


func _popups(scene: Node2D) -> Array[CurrencyPopup]:
	var found: Array[CurrencyPopup] = []
	for child in scene.get_node("World/AttackEffects").get_children():
		if child is CurrencyPopup:
			found.append(child)
	return found


func _dust(scene: Node2D) -> Array[DustEffect]:
	var found: Array[DustEffect] = []
	for child in scene.get_node("World/AttackEffects").get_children():
		if child is DustEffect:
			found.append(child)
	return found


func _potions_at(scene: Node2D, cell: Vector2i) -> int:
	return scene.potions.filter(func(p: HealingPotion) -> bool: return p.cell == cell).size()


func test_one_half_heart_enemy_hit_deals_three_half_points_and_breaks_in_six_hits() -> void:
	var main := _spawn_main()
	var grid := _clear_arena(main)
	var crate := Vector2i(6, 5)
	_place_cover(grid, crate, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(5, 5)

	var shooter := RangedUnit.new(Vector2i(2, 5), grid, main.player, main.telegraph_board)
	shooter.awake = true
	_register_enemy(main, shooter)

	var turn := 1
	for hit_num in range(1, 6):
		main.player.cell = Vector2i(5, 5)
		shooter.take_turn(turn)
		assert_true(shooter.attack.is_active())
		turn += 1
		main.player.cell = Vector2i(5, 7)
		shooter.take_turn(turn)
		turn += 1
		assert_eq(grid.get_crate_hp(crate), 16 - hit_num * 3, "after %d 1-hh hits" % hit_num)
		assert_true(grid.cover.has(crate))
		assert_false(grid.is_walkable(crate))

	# 6th hit removes the last 1 half-point and breaks the crate.
	main.player.cell = Vector2i(5, 5)
	shooter.take_turn(turn)
	turn += 1
	main.player.cell = Vector2i(5, 7)
	shooter.take_turn(turn)
	assert_false(grid.cover.has(crate))
	assert_eq(grid.get_cell(crate), GridMapData.Cell.FLOOR)
	assert_true(grid.is_walkable(crate))
	assert_true(grid.broken_crates.has(crate))


func test_two_half_heart_enemy_hit_deals_six_half_points_and_breaks_in_three_hits() -> void:
	var main := _spawn_main()
	var grid := _clear_arena(main)
	var crate := Vector2i(6, 4)
	_place_cover(grid, crate, GridMapData.Cover.CRATE)

	var room := Rect2i(1, 1, 12, 12)
	var warden := Miniboss.new(Vector2i(5, 5), grid, main.player, main.telegraph_board, room)
	warden.facing = Facing.Dir.NORTH
	warden.awake = true
	warden.guards_currency = true
	_register_enemy(main, warden)

	var turn := 1
	for hit_num in range(1, 3):
		main.player.cell = Vector2i(5, 4)
		warden.take_turn(turn)
		assert_true(warden.attack.is_active())
		turn += 1
		main.player.cell = Vector2i(5, 2)
		warden.take_turn(turn)
		turn += 1
		assert_eq(grid.get_crate_hp(crate), 16 - hit_num * 6, "after %d 2-hh hits" % hit_num)
		assert_true(grid.cover.has(crate))

	# 3rd hit breaks the crate (4 - 6 -> 0).
	main.player.cell = Vector2i(5, 4)
	warden.take_turn(turn)
	turn += 1
	main.player.cell = Vector2i(5, 2)
	warden.take_turn(turn)
	assert_false(grid.cover.has(crate))
	assert_eq(grid.get_cell(crate), GridMapData.Cell.FLOOR)
	assert_true(grid.broken_crates.has(crate))


func test_carrier_burst_miniboss_slam_and_boss_arc_slam_damage_crate_even_when_knight_dodges() -> void:
	# 1. Carrier burst
	var main := _spawn_main()
	var grid := _clear_arena(main)
	var crate := Vector2i(6, 5)
	_place_cover(grid, crate, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(5, 4)
	var carrier := Carrier.new(Vector2i(5, 5), grid, main.player, main.telegraph_board)
	carrier.awake = true
	_register_enemy(main, carrier)

	var hp_before: int = main.health.half_hearts
	carrier.take_turn(1)
	assert_true(carrier.attack.is_active())
	main.player.cell = Vector2i(5, 2)
	carrier.take_turn(2)
	assert_eq(main.health.half_hearts, hp_before, "knight dodged carrier burst")
	assert_false(carrier.is_alive(), "carrier still dies on burst")
	assert_eq(grid.get_crate_hp(crate), 10, "carrier burst removes 6 half-points")

	# 2. Miniboss slam (and Warden vent leaves crates untouched)
	grid = _clear_arena(main)
	crate = Vector2i(4, 4)
	_place_cover(grid, crate, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(5, 4)
	var room := Rect2i(1, 1, 12, 12)
	var warden := Miniboss.new(Vector2i(5, 5), grid, main.player, main.telegraph_board, room)
	warden.facing = Facing.Dir.NORTH
	warden.awake = true
	_register_enemy(main, warden)
	hp_before = main.health.half_hearts
	warden.take_turn(1)
	assert_true(warden.attack.is_active())
	main.player.cell = Vector2i(5, 2)
	warden.take_turn(2)
	assert_eq(main.health.half_hearts, hp_before, "knight dodged warden slam")
	assert_eq(grid.get_crate_hp(crate), 10, "warden slam removes 6 half-points")

	# Trigger Warden vent: vents are floor hazards and must not damage adjacent crates.
	warden.take_turn(1 + CombatConfig.MINIBOSS_VENT_EVERY_N_TURNS)
	assert_true(warden.attack.is_active())
	warden.take_turn(2 + CombatConfig.MINIBOSS_VENT_EVERY_N_TURNS)
	assert_eq(grid.get_crate_hp(crate), 10, "warden vent must not damage crates")

	# 3. Final boss arc slam
	grid = _clear_arena(main)
	crate = Vector2i(6, 4)
	_place_cover(grid, crate, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(5, 4)
	var boss := FinalBoss.new(
		Vector2i(5, 5), grid, main.player, main.telegraph_board, room, Vector2i(10, 10)
	)
	boss.facing = Facing.Dir.NORTH
	boss.awake = true
	_register_enemy(main, boss)
	hp_before = main.health.half_hearts
	boss.take_turn(1)
	assert_true(boss.attack.is_active())
	assert_false(boss.is_lane_warning())
	main.player.cell = Vector2i(5, 2)
	boss.take_turn(2)
	assert_eq(main.health.half_hearts, hp_before, "knight dodged boss arc slam")
	assert_eq(grid.get_crate_hp(crate), 10, "boss arc slam removes 6 half-points")


func test_ranged_diagonal_and_boss_lane_shots_damage_crate_at_end_of_lane() -> void:
	# 1. Ranged unit: crate ending lane past the knight (hit + dodge), max range vs beyond range.
	var main := _spawn_main()
	var grid := _clear_arena(main)
	var crate := Vector2i(6, 5)
	_place_cover(grid, crate, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(4, 5)
	var ranged := RangedUnit.new(Vector2i(2, 5), grid, main.player, main.telegraph_board)
	ranged.awake = true
	_register_enemy(main, ranged)
	ranged.take_turn(1)
	ranged.take_turn(2)
	assert_eq(grid.get_crate_hp(crate), 13, "ranged shot hits crate past the knight")

	# Crate right at max range (step 5) is hit; crate at step 6 (beyond range) is untouched.
	var max_range_crate := Vector2i(2 + CombatConfig.RANGED_UNIT_RANGE, 8)
	var out_of_range_crate := Vector2i(2 + CombatConfig.RANGED_UNIT_RANGE + 1, 9)
	_place_cover(grid, max_range_crate, GridMapData.Cover.CRATE)
	_place_cover(grid, out_of_range_crate, GridMapData.Cover.CRATE)
	ranged.cell = Vector2i(2, 8)
	main.player.cell = Vector2i(4, 8)
	ranged.take_turn(3)
	main.player.cell = Vector2i(4, 7)
	ranged.take_turn(4)
	assert_eq(grid.get_crate_hp(max_range_crate), 13, "crate at max range takes damage")
	ranged.cell = Vector2i(2, 9)
	main.player.cell = Vector2i(4, 9)
	ranged.take_turn(5)
	main.player.cell = Vector2i(4, 7)
	ranged.take_turn(6)
	assert_eq(grid.get_crate_hp(out_of_range_crate), 16, "crate beyond max range stays intact")

	# Crate included directly inside a lane's cells past the knight also takes damage.
	var in_lane_crate := Vector2i(5, 11)
	_place_cover(grid, in_lane_crate, GridMapData.Cover.CRATE)
	ranged.cell = Vector2i(2, 11)
	ranged.attack.begin(
		Vector2i(2, 11),
		[Vector2i(3, 11), Vector2i(4, 11), in_lane_crate] as Array[Vector2i],
		CombatConfig.RANGED_UNIT_DAMAGE_HALF_HEARTS,
		7
	)
	ranged.take_turn(8)
	assert_eq(grid.get_crate_hp(in_lane_crate), 13, "crate inside lane cells takes damage")

	# 2. Diagonal shooter: normal hit, corner squeeze, and enemy blocking mid-flight.
	grid = _clear_arena(main)
	var diag_crate := Vector2i(6, 6)
	_place_cover(grid, diag_crate, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(4, 4)
	var diag := DiagonalShooter.new(Vector2i(2, 2), grid, main.player, main.telegraph_board)
	diag.awake = true
	_register_enemy(main, diag)
	diag.take_turn(1)
	main.player.cell = Vector2i(4, 6)
	diag.take_turn(2)
	assert_eq(grid.get_crate_hp(diag_crate), 13, "diagonal shot hits crate ending its lane")

	# Diagonal shot stopped by squeezing between two solid corners damages no crate.
	grid = _clear_arena(main)
	var corner_a := Vector2i(5, 4)
	var corner_b := Vector2i(4, 5)
	var behind_squeeze := Vector2i(5, 5)
	_place_cover(grid, corner_a, GridMapData.Cover.CRATE)
	_place_cover(grid, corner_b, GridMapData.Cover.CRATE)
	_place_cover(grid, behind_squeeze, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(4, 4)
	diag = DiagonalShooter.new(Vector2i(2, 2), grid, main.player, main.telegraph_board)
	diag.awake = true
	_register_enemy(main, diag)
	diag.take_turn(1)
	assert_true(diag.attack.is_active())
	diag.take_turn(2)
	assert_eq(grid.get_crate_hp(corner_a), 16, "corner crate A untouched by squeeze")
	assert_eq(grid.get_crate_hp(corner_b), 16, "corner crate B untouched by squeeze")
	assert_eq(grid.get_crate_hp(behind_squeeze), 16, "crate behind solid squeeze untouched")

	# Diagonal shot blocked by another enemy stepping into the lane before impact does not hit crate.
	grid = _clear_arena(main)
	var blocked_crate := Vector2i(6, 6)
	_place_cover(grid, blocked_crate, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(4, 4)
	diag = DiagonalShooter.new(Vector2i(2, 2), grid, main.player, main.telegraph_board)
	diag.awake = true
	_register_enemy(main, diag)
	var blocker := BasicDemon.new(Vector2i(1, 9), grid, main.player, main.turns)
	_register_enemy(main, blocker)
	diag.take_turn(1)
	assert_true(diag.attack.is_active())
	blocker.cell = Vector2i(5, 5)
	diag.take_turn(2)
	assert_eq(grid.get_crate_hp(blocked_crate), 16, "blocked diagonal shot does not reach crate")

	# 3. Final boss lane shot
	grid = _clear_arena(main)
	var boss_crate := Vector2i(7, 5)
	_place_cover(grid, boss_crate, GridMapData.Cover.CRATE)
	main.player.cell = Vector2i(5, 5)
	var room := Rect2i(1, 1, 12, 12)
	var boss := FinalBoss.new(
		Vector2i(2, 5), grid, main.player, main.telegraph_board, room, Vector2i(12, 12)
	)
	boss.facing = Facing.Dir.EAST
	boss.awake = true
	_register_enemy(main, boss)
	boss.take_turn(1)
	assert_true(boss.attack.is_active())
	assert_true(boss.is_lane_warning())
	main.player.cell = Vector2i(5, 7)
	boss.take_turn(2)
	assert_eq(grid.get_crate_hp(boss_crate), 13, "boss lane shot removes 3 half-points")


func test_electric_fire_and_vacuum_grenades_splash_crates_once_and_break_in_six_hits() -> void:
	for g_type: Grenadier.Type in [Grenadier.Type.ELECTRIC, Grenadier.Type.FIRE, Grenadier.Type.VACUUM]:
		var main := _spawn_main()
		var grid := _clear_arena(main)
		var crate := Vector2i(6, 5)
		_place_cover(grid, crate, GridMapData.Cover.CRATE)
		main.player.cell = Vector2i(6, 6)
		var unit := Grenadier.new(Vector2i(3, 6), grid, main.player, main.telegraph_board, g_type)
		unit.awake = true
		_register_enemy(main, unit)

		# 6 blasts break the cardinally adjacent crate; vacuum still pulls the knight.
		var turn := 1
		for hit_num in range(1, 7):
			unit.cooldown = 0
			unit.cell = Vector2i(3, 6)
			main.player.cell = Vector2i(6, 6)
			unit.take_turn(turn)
			assert_true(unit.attack.is_active(), "type %d throws on hit %d" % [g_type, hit_num])
			if g_type == Grenadier.Type.VACUUM and hit_num == 1:
				main.player.cell = Vector2i(8, 6)
			else:
				main.player.cell = Vector2i(10, 10)
			turn += 1
			unit.take_turn(turn)
			turn += 1
			if g_type == Grenadier.Type.VACUUM and hit_num == 1:
				assert_eq(main.player.cell, Vector2i(6, 6), "vacuum pull is unchanged")
			if hit_num < 6:
				assert_eq(
					grid.get_crate_hp(crate),
					16 - hit_num * 3,
					"type %d hit %d leaves %d half-points" % [g_type, hit_num, 16 - hit_num * 3]
				)
			else:
				assert_false(grid.cover.has(crate), "type %d breaks crate on 6th hit" % g_type)
				assert_eq(grid.get_cell(crate), GridMapData.Cell.FLOOR)

	# A crate directly on a blast cell and a crate next to two blast cells are each hit only once.
	var main := _spawn_main()
	var grid := _clear_arena(main)
	var on_blast := Vector2i(5, 5)
	var next_to_two := Vector2i(6, 5)
	_place_cover(grid, on_blast, GridMapData.Cover.CRATE)
	_place_cover(grid, next_to_two, GridMapData.Cover.CRATE)
	main.sound.clear_history()
	main._on_grenade_landed(
		Grenadier.Type.ELECTRIC,
		[on_blast, Vector2i(6, 4), Vector2i(6, 6)] as Array[Vector2i]
	)
	assert_eq(grid.get_crate_hp(on_blast), 13, "crate on blast cell takes 3 half-points once")
	assert_eq(grid.get_crate_hp(next_to_two), 13, "crate next to two blast cells takes 3 half-points once")
	assert_eq(main.sound.last_played.count(&"crate_hit"), 2, "each non-breaking grenade crate hit knocks once")
	assert_eq(main.sound.last_played.count(&"enemy_hit"), 0)
	assert_eq(main.sound.last_played.count(&"crate_break"), 0)


func test_grenade_blasts_leave_pillars_and_diagonal_crates_intact() -> void:
	for g_type: Grenadier.Type in [Grenadier.Type.ELECTRIC, Grenadier.Type.FIRE, Grenadier.Type.VACUUM]:
		var main := _spawn_main()
		var grid := _clear_arena(main)
		# Put walls north/south of (6, 6) so electric strip runs E-W: (5,6), (6,6), (7,6).
		var pillar := Vector2i(6, 5)
		_place_cover(grid, pillar, GridMapData.Cover.PILLAR)
		grid.set_cell(Vector2i(6, 7), GridMapData.Cell.WALL)
		# (8, 5) is diagonal-only from (7, 6) for electric, and (7, 7) is diagonal-only for fire/vacuum.
		var diag_crate := Vector2i(8, 5) if g_type == Grenadier.Type.ELECTRIC else Vector2i(7, 7)
		_place_cover(grid, diag_crate, GridMapData.Cover.CRATE)

		main.player.cell = Vector2i(6, 6)
		var unit := Grenadier.new(Vector2i(3, 6), grid, main.player, main.telegraph_board, g_type)
		unit.awake = true
		_register_enemy(main, unit)
		unit.take_turn(1)
		main.player.cell = Vector2i(10, 10)
		unit.take_turn(2)

		assert_eq(grid.cover.get(pillar), GridMapData.Cover.PILLAR, "type %d keeps pillar" % g_type)
		assert_eq(grid.get_cell(pillar), GridMapData.Cell.WALL)
		assert_eq(grid.get_crate_hp(diag_crate), 16, "type %d does not splash diagonal crate" % g_type)


func test_acid_grenades_place_pools_only_on_walkable_cells_and_never_damage_crates() -> void:
	var main := _spawn_main()
	var grid := _clear_arena(main)
	var crates: Array[Vector2i] = [Vector2i(6, 5), Vector2i(7, 6), Vector2i(5, 5), Vector2i(6, 7)]
	for cell in crates:
		_place_cover(grid, cell, GridMapData.Cover.CRATE)
	var pillar := Vector2i(5, 6)
	_place_cover(grid, pillar, GridMapData.Cover.PILLAR)

	var hits: Array = []
	grid.crate_hit.connect(func(cell: Vector2i, hp: int) -> void: hits.append([cell, hp]))

	main.player.cell = Vector2i(6, 6)
	var unit := Grenadier.new(Vector2i(2, 6), grid, main.player, main.telegraph_board, Grenadier.Type.ACID, 99)
	unit.awake = true
	_register_enemy(main, unit)
	unit.take_turn(1)
	unit.take_turn(2)

	var acid_pools: Array = main.hazard_field.hazards.filter(func(h: Hazard) -> bool: return h is AcidPool)
	assert_gt(acid_pools.size(), 0, "acid grenade spawns pools")
	for pool: Hazard in acid_pools:
		for tile in pool.cells:
			assert_true(grid.is_walkable(tile), "acid pool cell %s must be walkable" % tile)
			assert_false(crates.has(tile))
			assert_ne(tile, pillar)
	for cell in crates:
		assert_eq(grid.get_crate_hp(cell), 16, "acid never damages crate at %s" % cell)
	assert_eq(grid.cover.get(pillar), GridMapData.Cover.PILLAR)
	assert_eq(hits, [])


func test_pillars_take_no_damage_from_any_enemy_attack_and_keep_blocking() -> void:
	var main := _spawn_main()
	var grid := _clear_arena(main)
	var pillar := Vector2i(6, 5)
	_place_cover(grid, pillar, GridMapData.Cover.PILLAR)
	var hits: Array = []
	grid.crate_hit.connect(func(cell: Vector2i, hp: int) -> void: hits.append([cell, hp]))

	# Carrier burst
	main.player.cell = Vector2i(5, 4)
	var carrier := Carrier.new(Vector2i(5, 5), grid, main.player, main.telegraph_board)
	carrier.awake = true
	_register_enemy(main, carrier)
	carrier.take_turn(1)
	main.player.cell = Vector2i(1, 1)
	carrier.take_turn(2)

	# Miniboss slam
	var room := Rect2i(1, 1, 13, 13)
	main.player.cell = Vector2i(5, 5)
	var warden := Miniboss.new(Vector2i(5, 6), grid, main.player, main.telegraph_board, room)
	warden.facing = Facing.Dir.NORTH
	warden.awake = true
	warden.guards_currency = true
	_register_enemy(main, warden)
	warden.take_turn(1)
	main.player.cell = Vector2i(1, 1)
	warden.take_turn(2)

	# Final boss arc slam + lane shot
	main.player.cell = Vector2i(5, 5)
	var boss := FinalBoss.new(
		Vector2i(5, 6), grid, main.player, main.telegraph_board, room, Vector2i(12, 12)
	)
	boss.facing = Facing.Dir.NORTH
	boss.awake = true
	_register_enemy(main, boss)
	boss.take_turn(1)
	main.player.cell = Vector2i(1, 1)
	boss.take_turn(2)
	boss.cell = Vector2i(2, 5)
	boss.facing = Facing.Dir.EAST
	main.player.cell = Vector2i(4, 5)
	boss.take_turn(3)
	main.player.cell = Vector2i(1, 1)
	boss.take_turn(4)

	# Ranged unit shot
	main.player.cell = Vector2i(4, 5)
	var ranged := RangedUnit.new(Vector2i(2, 5), grid, main.player, main.telegraph_board)
	ranged.awake = true
	_register_enemy(main, ranged)
	ranged.take_turn(1)
	main.player.cell = Vector2i(1, 1)
	ranged.take_turn(2)

	# Diagonal shooter shot
	main.player.cell = Vector2i(5, 4)
	var diag := DiagonalShooter.new(Vector2i(3, 2), grid, main.player, main.telegraph_board)
	diag.awake = true
	_register_enemy(main, diag)
	diag.take_turn(1)
	main.player.cell = Vector2i(1, 1)
	diag.take_turn(2)

	# All 4 grenade types
	for g_type: Grenadier.Type in Grenadier.Type.values():
		main.player.cell = Vector2i(5, 5)
		var gren := Grenadier.new(Vector2i(2, 5), grid, main.player, main.telegraph_board, g_type, 7)
		gren.awake = true
		_register_enemy(main, gren)
		gren.take_turn(1)
		main.player.cell = Vector2i(1, 1)
		gren.take_turn(2)

	assert_eq(hits, [])
	assert_eq(grid.cover.get(pillar), GridMapData.Cover.PILLAR)
	assert_eq(grid.get_cell(pillar), GridMapData.Cell.WALL)
	assert_false(grid.is_walkable(pillar))
	assert_false(grid.crate_hp.has(pillar))


func test_enemy_broken_crate_gives_same_feedback_and_drop_as_knight_and_reload_does_not_reroll() -> void:
	for drop: CrateDrops.Drop in [CrateDrops.Drop.POTION, CrateDrops.Drop.CURRENCY, CrateDrops.Drop.NONE]:
		var found := _find_crate(drop)
		assert_false(found.is_empty(), "found floor with crate drop %d" % drop)
		var main := _spawn_main(found["seed"], found["depth"])
		var crate: Vector2i = found["cell"]
		var grid: GridMapData = main.floor_data.grid
		var view: FloorView = main.get_node("World/FloorView")

		# Reuse an existing ranged unit on this floor so the post-break snapshot stays valid.
		var shooter: RangedUnit = null
		for enemy in main.enemies:
			if enemy is RangedUnit and not (enemy is DiagonalShooter):
				shooter = enemy
				break
		assert_not_null(shooter, "floor %d has a ranged unit" % found["depth"])

		var shoot_cell := Vector2i(-1, -1)
		var bait_cell := Vector2i(-1, -1)
		for dir: Facing.Dir in [Facing.Dir.NORTH, Facing.Dir.EAST, Facing.Dir.SOUTH, Facing.Dir.WEST]:
			var step := Facing.offset(dir)
			var mid: Vector2i = crate - step
			var from: Vector2i = crate - step * 2
			if not grid.is_walkable(mid) or not grid.is_walkable(from):
				continue
			if main.enemies.any(func(e: DamageableEntity) -> bool: return e != shooter and e.is_alive() and (e.cell == from or e.cell == mid)):
				continue
			shoot_cell = from
			bait_cell = mid
			break
		assert_ne(shoot_cell, Vector2i(-1, -1))

		shooter.cell = shoot_cell
		shooter.awake = true
		shooter.investigating = false
		shooter.patrolling = false

		var currency_before: int = main.currency.total
		var potions_before: int = main.potions.size()
		var expected_drop := CrateDrops.roll(found["seed"], found["depth"], crate)
		assert_eq(expected_drop, drop)

		# 6 ranged shots (3 half-points each) crack, worsen cracks below half HP, then break the crate.
		var turn := 1
		for shot_idx in range(1, 7):
			main.sound.clear_history()
			main.player.cell = bait_cell
			shooter.take_turn(turn)
			assert_true(shooter.attack.is_active(), "shot %d locks lane into crate" % shot_idx)
			turn += 1
			main.player.cell = main.floor_data.start_cell
			shooter.take_turn(turn)
			turn += 1
			if shot_idx == 1:
				assert_eq(grid.get_crate_hp(crate), 13)
				assert_eq(view.crate_damage_stage(crate), 1)
				assert_eq(main.sound.last_played.count(&"crate_hit"), 1)
				assert_eq(main.sound.last_played.count(&"enemy_hit"), 0)
				assert_eq(main.sound.last_played.count(&"crate_break"), 0)
			elif shot_idx == 3:
				assert_eq(grid.get_crate_hp(crate), 7)
				assert_eq(view.crate_damage_stage(crate), 2)
				assert_eq(main.sound.last_played.count(&"crate_hit"), 1)
				assert_eq(main.sound.last_played.count(&"enemy_hit"), 0)
				assert_eq(main.sound.last_played.count(&"crate_break"), 0)

		assert_false(grid.cover.has(crate))
		assert_eq(grid.get_cell(crate), GridMapData.Cell.FLOOR)
		assert_eq(view.crate_damage_stage(crate), 0)
		assert_eq(main.sound.last_played.count(&"crate_break"), 1)
		assert_eq(main.sound.last_played.count(&"crate_hit"), 0, "the breaking shot plays only crate_break")
		assert_eq(_dust(main).size(), 1)
		match drop:
			CrateDrops.Drop.POTION:
				assert_eq(_potions_at(main, crate), 1)
				assert_eq(main.currency.total, currency_before)
			CrateDrops.Drop.CURRENCY:
				assert_eq(main.currency.total - currency_before, RewardConfig.CRATE_KILL_CURRENCY)
				assert_eq(_popups(main).size(), 1)
				assert_eq(main.potions.size(), potions_before)
			CrateDrops.Drop.NONE:
				assert_eq(main.currency.total, currency_before)
				assert_eq(main.potions.size(), potions_before)

		# Save/reload keeps the broken crate and its drop without rerolling or duplicating.
		var currency_after: int = main.currency.total
		var potions_after: int = main.potions.size()
		var snap: Variant = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
		main.free()
		var reloaded := _spawn_main(1, 1)
		assert_eq(RunSnapshot.restore(reloaded, snap), OK)
		assert_true(reloaded.floor_data.grid.broken_crates.has(crate))
		assert_eq(reloaded.floor_data.grid.get_cell(crate), GridMapData.Cell.FLOOR)
		assert_eq(reloaded.currency.total, currency_after)
		assert_eq(reloaded.potions.size(), potions_after)
		assert_eq(_dust(reloaded).size(), 0)
		assert_eq(_popups(reloaded).size(), 0)
		reloaded.free()


func test_enemy_crate_damage_is_deterministic_for_same_seed() -> void:
	var results := []
	for replay in 2:
		var main := _spawn_main(77, 4)
		var grid := _clear_arena(main)
		var crate_a := Vector2i(6, 5)
		var crate_b := Vector2i(6, 7)
		_place_cover(grid, crate_a, GridMapData.Cover.CRATE)
		_place_cover(grid, crate_b, GridMapData.Cover.CRATE)

		main.player.cell = Vector2i(5, 5)
		var ranged := RangedUnit.new(Vector2i(2, 5), grid, main.player, main.telegraph_board)
		ranged.awake = true
		_register_enemy(main, ranged)
		ranged.take_turn(1)
		main.player.cell = Vector2i(5, 7)
		ranged.take_turn(2)

		var gren := Grenadier.new(
			Vector2i(2, 7), grid, main.player, main.telegraph_board, Grenadier.Type.FIRE
		)
		gren.awake = true
		_register_enemy(main, gren)
		gren.take_turn(3)
		main.player.cell = Vector2i(10, 10)
		gren.take_turn(4)

		results.append({
			"hp_a": grid.get_crate_hp(crate_a),
			"hp_b": grid.get_crate_hp(crate_b),
			"currency": main.currency.total,
			"potions": main.potions.size(),
		})
		main.free()
	assert_eq(results[0], results[1])
	assert_eq(results[0]["hp_a"], 13)
	assert_eq(results[0]["hp_b"], 13)
