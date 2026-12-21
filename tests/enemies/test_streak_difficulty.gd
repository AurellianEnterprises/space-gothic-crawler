extends GutTest
## Tests for streak difficulty composition, early-floor safety, capping, determinism and save restore.

var _temp_dir := ""


func before_each() -> void:
	_temp_dir = "user://test_streak_difficulty_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_temp_dir)


func after_each() -> void:
	if not _temp_dir.is_empty():
		_remove_tree(_temp_dir)
		_temp_dir = ""


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir != null:
		dir.list_dir_begin()
		var entry := dir.get_next()
		while not entry.is_empty():
			if entry != "." and entry != "..":
				var child := path.path_join(entry)
				if dir.current_is_dir():
					_remove_tree(child)
				else:
					DirAccess.remove_absolute(child)
			entry = dir.get_next()
		dir.list_dir_end()
	DirAccess.remove_absolute(path)


func _roster_signature(roster: Array[DamageableEntity]) -> Array[Array]:
	var rows: Array[Array] = []
	for enemy in roster:
		rows.append([_enemy_kind(enemy), enemy.cell, enemy.hp])
	return rows


func _enemy_kind(enemy: DamageableEntity) -> StringName:
	if enemy is SlowSwipe:
		return &"slow_swipe"
	if enemy is Elite:
		return &"elite"
	if enemy is Carrier:
		return &"carrier"
	if enemy is RangedUnit:
		return &"ranged"
	if enemy is Grenadier:
		return &"grenadier"
	if enemy is RushCrawler:
		return &"rush"
	if enemy is SwarmUnit:
		return &"swarm"
	if enemy is Miniboss:
		return &"miniboss"
	if enemy is FinalBoss:
		return &"boss"
	return &"demon"


func _dangerous_archetypes(roster: Array[DamageableEntity]) -> Array[StringName]:
	var found: Array[StringName] = []
	for enemy in roster:
		var kind := _enemy_kind(enemy)
		if kind in [&"ranged", &"rush", &"carrier", &"elite"] and not found.has(kind):
			found.append(kind)
	return found


func _expected_hp(enemy: DamageableEntity) -> int:
	match _enemy_kind(enemy):
		&"slow_swipe":
			return CombatConfig.SLOW_SWIPE_HP
		&"elite":
			return CombatConfig.elite_hp_for_rank((enemy as Elite).rank)
		&"carrier":
			return CombatConfig.CARRIER_HP
		&"ranged":
			return CombatConfig.RANGED_UNIT_HP
		&"grenadier":
			return CombatConfig.GRENADIER_HP
		&"rush":
			return CombatConfig.RUSH_CRAWLER_HP
		&"swarm":
			return CombatConfig.SWARM_UNIT_HP
		&"miniboss":
			return CombatConfig.MINIBOSS_HP
		&"boss":
			return CombatConfig.BOSS_HP
		_:
			return CombatConfig.BASIC_DEMON_HP


func _spawn_main(seed_value: int, depth: int, difficulty: int) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	main.streak_difficulty = difficulty
	main.settings_path = _temp_dir.path_join("settings.json")
	viewport.add_child(main)
	return main


func test_difficulty_caps_at_seven_while_slot_displays_full_streak() -> void:
	assert_eq(CombatConfig.difficulty_for_streak(-3), 0)
	assert_eq(CombatConfig.difficulty_for_streak(0), 0)
	assert_eq(CombatConfig.difficulty_for_streak(4), 4)
	assert_eq(CombatConfig.difficulty_for_streak(7), 7)
	assert_eq(CombatConfig.difficulty_for_streak(10), 7)

	var slots := SaveSlots.new(_temp_dir)
	for _i in 10:
		assert_true(slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_eq(slots.win_streak(1), 10)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var screen := SlotScreen.new()
	screen.save_dir = _temp_dir
	viewport.add_child(screen)

	var streak_label: Label = screen.card(1).get_node("StreakBox/StreakRow/Streak")
	assert_eq(streak_label.text, "10", "displayed streak continues beyond 7")

	screen.open_slot(1)
	assert_eq(screen.main.streak_difficulty, CombatConfig.MAX_STREAK_DIFFICULTY)

	# Difficulty > 7 produces identical spawns to difficulty 7.
	for run_seed in [11, 42, 77]:
		for depth in range(1, CombatConfig.BOSS_FLOOR + 1):
			var data := FloorGenerator.generate(run_seed, depth)
			var at_seven := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new(), 7
			)
			var at_ten := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new(), 10
			)
			assert_eq(_roster_signature(at_ten), _roster_signature(at_seven))


func test_difficulty_zero_matches_base_spawns() -> void:
	for run_seed in [7, 42, 99, 1337]:
		for depth in range(1, CombatConfig.BOSS_FLOOR + 1):
			var data := FloorGenerator.generate(run_seed, depth)
			var default_roster := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new()
			)
			var zero_roster := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new(), 0
			)
			assert_eq(_roster_signature(zero_roster), _roster_signature(default_roster))
			for enemy in zero_roster:
				var kind := _enemy_kind(enemy)
				if depth < CombatConfig.RANGED_FIRST_FLOOR:
					assert_ne(kind, &"ranged")
				if depth < CombatConfig.RUSH_FIRST_FLOOR:
					assert_ne(kind, &"rush")
				if depth < CombatConfig.ELITE_FIRST_FLOOR:
					assert_ne(kind, &"elite")
				if depth < CombatConfig.CARRIER_FIRST_FLOOR:
					assert_ne(kind, &"carrier")


func test_higher_difficulty_places_dangerous_archetypes_earlier_without_changing_stats() -> void:
	var saw_early_ranged := false
	var saw_early_rush := false
	var saw_early_carrier := false
	var saw_early_elite := false
	var saw_extra_ranged := false
	var saw_extra_rush := false

	for run_seed in range(1, 61):
		for depth in range(1, 7):
			var data := FloorGenerator.generate(run_seed, depth)
			var roster := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new(), 7
			)
			var occupied := HazardPlacer.floor_start_occupied(roster, null)
			var strips := HazardPlacer.place(data, run_seed, depth, occupied)
			var vents := HazardPlacer.place_fire_vents(data, run_seed, depth, occupied, strips)
			var seen_cells: Dictionary[Vector2i, bool] = {}
			var ranged_count := 0
			var rush_count := 0
			for enemy in roster:
				assert_eq(enemy.hp, _expected_hp(enemy), "difficulty must not change HP")
				assert_false(seen_cells.has(enemy.cell), "no overlapping enemies")
				seen_cells[enemy.cell] = true
				assert_ne(enemy.cell, data.start_cell)
				assert_ne(enemy.cell, data.elevator_cell)
				var kind := _enemy_kind(enemy)
				if kind == &"ranged":
					ranged_count += 1
					if depth < CombatConfig.RANGED_FIRST_FLOOR:
						saw_early_ranged = true
				elif kind == &"rush":
					rush_count += 1
					if depth < CombatConfig.RUSH_FIRST_FLOOR:
						saw_early_rush = true
				elif kind == &"carrier" and depth < CombatConfig.CARRIER_FIRST_FLOOR:
					saw_early_carrier = true
				elif kind == &"elite":
					if depth < CombatConfig.ELITE_FIRST_FLOOR:
						saw_early_elite = true
					for strip in strips:
						assert_false(strip.cells.has(enemy.cell))
					for vent in vents:
						assert_false(vent.cells.has(enemy.cell))
			if depth >= CombatConfig.RANGED_FIRST_FLOOR and ranged_count > EnemySpawner.composition_plan(run_seed, depth).ranged_count:
				saw_extra_ranged = true
			if depth >= CombatConfig.RUSH_FIRST_FLOOR and rush_count > 2 * EnemySpawner.composition_plan(run_seed, depth).rush_packs:
				saw_extra_rush = true

	assert_true(saw_early_ranged, "ranged unit appears before floor 2 at high difficulty")
	assert_false(saw_early_rush, "rush packs would stack two threats on floors 1 and 2")
	assert_true(saw_early_carrier, "carrier appears before floor 5 at high difficulty")
	assert_true(saw_early_elite, "elite appears before floor 4 at high difficulty")
	assert_true(saw_extra_ranged, "extra ranged units can appear on later floors")
	assert_true(saw_extra_rush, "extra rush packs can appear on later floors")


func test_early_floors_never_have_more_than_one_dangerous_archetype() -> void:
	for difficulty in [1, 3, 5, 7, 10]:
		for depth in [1, 2]:
			for run_seed in range(1, 101):
				var data := FloorGenerator.generate(run_seed, depth)
				var roster := EnemySpawner.initial_roster(
					data, run_seed, depth, PlayerState.new(data.start_cell),
					TelegraphBoard.new(), difficulty
				)
				var dangerous := _dangerous_archetypes(roster)
				assert_lte(
					dangerous.size(), 1,
					"seed %d floor %d diff %d had %s" % [run_seed, depth, difficulty, dangerous]
				)

	# Floor 3 is past the early-floor safety cap and can combine multiple dangerous archetypes.
	var saw_combo_on_floor_3 := false
	for run_seed in range(1, 41):
		var data := FloorGenerator.generate(run_seed, 3)
		var roster := EnemySpawner.initial_roster(
			data, run_seed, 3, PlayerState.new(data.start_cell), TelegraphBoard.new(), 7
		)
		if _dangerous_archetypes(roster).size() >= 2:
			saw_combo_on_floor_3 = true
			break
	assert_true(saw_combo_on_floor_3, "floor 3 can combine dangerous archetypes at difficulty 7")


func test_same_seed_and_difficulty_repeat_spawns_including_after_save() -> void:
	# Find seeds that produce an early carrier (floor 1..4) and an early elite (floor 1..3) at diff 7.
	var carrier_seed := -1
	var carrier_floor := -1
	var elite_seed := -1
	var elite_floor := -1
	for run_seed in range(1, 100):
		for depth in range(1, CombatConfig.CARRIER_FIRST_FLOOR):
			var data := FloorGenerator.generate(run_seed, depth)
			var roster := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new(), 7
			)
			var again := EnemySpawner.initial_roster(
				data, run_seed, depth, PlayerState.new(data.start_cell), TelegraphBoard.new(), 7
			)
			assert_eq(_roster_signature(roster), _roster_signature(again))
			for enemy in roster:
				if carrier_seed == -1 and enemy is Carrier:
					carrier_seed = run_seed
					carrier_floor = depth
				if elite_seed == -1 and enemy is Elite and depth < CombatConfig.ELITE_FIRST_FLOOR:
					elite_seed = run_seed
					elite_floor = depth
	assert_ne(carrier_seed, -1)
	assert_ne(elite_seed, -1)

	# Round-trip early elite snapshot through JSON and verify difficulty and roster match.
	var elite_main := _spawn_main(elite_seed, elite_floor, 7)
	var elite_snap := RunSnapshot.capture(elite_main)
	assert_eq(elite_snap["difficulty"], 7)
	var restored_elite := _spawn_main(1, 1, 0)
	assert_eq(restored_elite.resume_from(JSON.parse_string(JSON.stringify(elite_snap))), OK)
	assert_eq(restored_elite.streak_difficulty, 7)
	assert_eq(_roster_signature(restored_elite.enemies), _roster_signature(elite_main.enemies))

	# Early carrier alive AND killed (leaving an acid pool) both validate and restore cleanly.
	var carrier_main := _spawn_main(carrier_seed, carrier_floor, 7)
	var carrier_snap := RunSnapshot.capture(carrier_main)
	var restored_carrier := _spawn_main(1, 1, 0)
	assert_eq(restored_carrier.resume_from(JSON.parse_string(JSON.stringify(carrier_snap))), OK)
	assert_eq(_roster_signature(restored_carrier.enemies), _roster_signature(carrier_main.enemies))

	var early_carrier: Carrier
	for enemy in carrier_main.enemies:
		if enemy is Carrier:
			early_carrier = enemy
			break
	assert_not_null(early_carrier)
	early_carrier.take_damage(early_carrier.hp)
	var acid_snap := RunSnapshot.capture(carrier_main)
	assert_true(acid_snap.has("acid_pools"))
	var restored_acid := _spawn_main(1, 1, 0)
	assert_eq(restored_acid.resume_from(JSON.parse_string(JSON.stringify(acid_snap))), OK)
	assert_eq(RunSnapshot.capture(restored_acid), acid_snap)

	# Descending after resume keeps the saved difficulty and repeats the uninterrupted floor spawns.
	var next_floor := elite_floor + 1
	var expected_next := _spawn_main(elite_seed, next_floor, 7)
	restored_elite.floor_index = next_floor
	restored_elite._enter_floor()
	assert_eq(_roster_signature(restored_elite.enemies), _roster_signature(expected_next.enemies))

	# SlotScreen resume preserves the snapshot's saved difficulty even if slot streak changes.
	var slots := SaveSlots.new(_temp_dir)
	assert_true(slots.write(1, elite_snap))
	var screen_vp := SubViewport.new()
	screen_vp.size = Vector2i(1080, 1920)
	add_child_autofree(screen_vp)
	var screen := SlotScreen.new()
	screen.save_dir = _temp_dir
	screen_vp.add_child(screen)
	assert_eq(slots.win_streak(1), 0)
	screen.open_slot(1)
	assert_eq(screen.main.streak_difficulty, 7)
	assert_eq(_roster_signature(screen.main.enemies), _roster_signature(elite_main.enemies))

	# Legacy snapshot without "difficulty" restores safely as difficulty 0.
	var base_main := _spawn_main(42, 3, 0)
	var legacy_snap := RunSnapshot.capture(base_main)
	legacy_snap.erase("difficulty")
	var restored_legacy := _spawn_main(1, 1, 5)
	assert_eq(restored_legacy.resume_from(legacy_snap), OK)
	assert_eq(restored_legacy.streak_difficulty, 0)
	assert_eq(_roster_signature(restored_legacy.enemies), _roster_signature(base_main.enemies))
