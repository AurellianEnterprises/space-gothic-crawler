extends GutTest
## Elite rank data, look and save (#251).

const DANGER_RED := Color("#ff3b4e")

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_main(seed_value: int = 42, depth: int = 4) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func _elite(main: Node2D) -> Elite:
	for enemy in main.enemies:
		if enemy is Elite:
			return enemy
	return null


func _make_elite() -> Elite:
	var data := FloorGenerator.generate(42, 4)
	return Elite.new(data.start_cell, data.grid, PlayerState.new(data.start_cell), TelegraphBoard.new())


func _view_for(elite: Elite) -> DemonView:
	var view := DemonView.new()
	add_child_autofree(view)
	view.show_demon(elite)
	return view


func test_default_rank_is_one_and_looks_like_today() -> void:
	var elite := _make_elite()
	assert_eq(elite.rank, 1)
	var view := _view_for(elite)
	assert_eq(view.texture.resource_path, "res://assets/placeholder/elite_placeholder.svg")
	assert_eq(view.self_modulate, Color.WHITE, "rank 1 keeps the current elite art untinted")
	assert_eq(view.modulate, Color.WHITE)
	assert_eq(view.visible_crest_count(), 0)


func test_higher_ranks_show_tint_and_crests_never_danger_red() -> void:
	var elite := _make_elite()
	for rank in [2, 3]:
		elite.rank = rank
		var view := _view_for(elite)
		assert_eq(view.self_modulate, Elite.RANK_COLORS[rank - 1])
		assert_eq(view.visible_crest_count(), rank - 1, "one crest per rank above base")
	assert_eq(Elite.RANK_COLORS.size(), Elite.MAX_RANK)
	for color: Color in Elite.RANK_COLORS:
		assert_ne(color, DANGER_RED)
		# Far from red: the hue sits between green-cyan and magenta-pink, never near 0.
		assert_true(color.h > 0.1 and color.h < 0.95, "rank hue %f is not red" % color.h)


func test_rank_is_clamped_and_view_resets_when_rank_drops() -> void:
	var elite := _make_elite()
	elite.rank = 9
	assert_eq(elite.rank, Elite.MAX_RANK)
	elite.rank = 0
	assert_eq(elite.rank, 1)
	elite.rank = 3
	var view := _view_for(elite)
	assert_eq(view.visible_crest_count(), 2)
	elite.rank = 1
	view.show_demon(elite)
	assert_eq(view.visible_crest_count(), 0)
	assert_eq(view.self_modulate, Color.WHITE)


func test_hit_flash_does_not_clear_rank_tint() -> void:
	var elite := _make_elite()
	elite.rank = 2
	var view := _view_for(elite)
	view.flash_hit()
	assert_eq(view.self_modulate, Elite.RANK_COLORS[1])


func test_rank_survives_save_and_legacy_rows_load_as_rank_one() -> void:
	var main := _spawn_main()
	var elite := _elite(main)
	assert_not_null(elite)
	assert_eq(elite.rank, 1)
	assert_false(elite.to_dict().has("rank"), "rank 1 rows match pre-#251 saves")
	elite.rank = 3
	assert_eq(elite.to_dict().rank, 3)
	var snap := RunSnapshot.capture(main)
	var resumed := _spawn_main(100, 1)
	assert_eq(resumed.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	var restored := _elite(resumed)
	assert_eq(restored.rank, 3)
	assert_eq(resumed._enemy_views[restored].self_modulate, Elite.RANK_COLORS[2])
	assert_eq(resumed._enemy_views[restored].visible_crest_count(), 2)

	var legacy := RunSnapshot.capture(main)
	for row in legacy.enemies:
		if row.kind == "elite":
			row.erase("rank")
	var old := _spawn_main(100, 1)
	assert_eq(old.resume_from(legacy), OK)
	assert_eq(_elite(old).rank, 1)


func test_bad_rank_is_rejected() -> void:
	var main := _spawn_main()
	for bad: Variant in [0, 4, -1, 1.5, "2", true, null]:
		var snap := RunSnapshot.capture(main)
		for row in snap.enemies:
			if row.kind == "elite":
				row.rank = bad
		var target := _spawn_main(100, 1)
		assert_ne(target.resume_from(snap), OK, "rank %s is rejected" % [bad])


func test_difficulty_zero_keeps_rank_one_early_and_rolls_higher_ranks_deeper() -> void:
	for depth in [4, 5]:
		for seed_value in range(1, 51):
			assert_eq(
				EnemySpawner.choose_elite_rank(seed_value, depth, 0), 1,
				"diff 0 floor %d seed %d must stay rank 1" % [depth, seed_value]
			)

	var floor6_ranks := {}
	for seed_value in range(1, 81):
		floor6_ranks[EnemySpawner.choose_elite_rank(seed_value, 6, 0)] = true
	assert_true(floor6_ranks.has(1), "floor 6 still rolls rank 1")
	assert_true(floor6_ranks.has(2), "floor 6 can roll rank 2 at diff 0")
	assert_false(floor6_ranks.has(3), "floor 6 cannot roll rank 3 at diff 0")

	var floor10_ranks := {}
	for seed_value in range(1, 101):
		floor10_ranks[EnemySpawner.choose_elite_rank(seed_value, 10, 0)] = true
	assert_true(floor10_ranks.has(1), "floor 10 keeps rolling rank 1")
	assert_true(floor10_ranks.has(2), "floor 10 can roll rank 2")
	assert_true(floor10_ranks.has(3), "floor 10 can roll rank 3")


func test_higher_difficulty_shifts_higher_ranks_earlier_never_on_floors_one_or_two() -> void:
	for depth in [1, 2]:
		for difficulty in range(0, CombatConfig.MAX_STREAK_DIFFICULTY + 1):
			for seed_value in range(1, 61):
				assert_eq(
					EnemySpawner.choose_elite_rank(seed_value, depth, difficulty), 1,
					"floor %d diff %d seed %d must always be rank 1" % [depth, difficulty, seed_value]
				)

	# Verify actual early-spawned elites on floors 1..2 at max difficulty stay rank 1.
	var saw_early_floor_elite := false
	for depth in [1, 2]:
		for seed_value in range(1, 61):
			var data := FloorGenerator.generate(seed_value, depth)
			var roster := EnemySpawner.initial_roster(
				data, seed_value, depth, PlayerState.new(data.start_cell), TelegraphBoard.new(), 7
			)
			for enemy in roster:
				if enemy is Elite:
					saw_early_floor_elite = true
					assert_eq(enemy.rank, 1, "early floor %d elite must stay rank 1" % depth)
					assert_eq(enemy.max_hp, CombatConfig.ELITE_HP)
	assert_true(saw_early_floor_elite, "expected at least one early floor 1..2 elite at diff 7")

	# Higher difficulty brings rank 2 to floor 4 (diff 2) and rank 3 to floor 3 (diff 7).
	var floor4_diff2 := {}
	for seed_value in range(1, 81):
		floor4_diff2[EnemySpawner.choose_elite_rank(seed_value, 4, 2)] = true
	assert_true(floor4_diff2.has(2), "diff 2 unlocks rank 2 on floor 4")
	assert_false(floor4_diff2.has(3), "diff 2 keeps rank 3 locked on floor 4")

	var floor3_diff7 := {}
	for seed_value in range(1, 101):
		floor3_diff7[EnemySpawner.choose_elite_rank(seed_value, 3, 7)] = true
	assert_true(floor3_diff7.has(1), "diff 7 floor 3 keeps rank 1")
	assert_true(floor3_diff7.has(2), "diff 7 floor 3 unlocks rank 2")
	assert_true(floor3_diff7.has(3), "diff 7 floor 3 unlocks rank 3")


func test_same_seed_floor_and_difficulty_give_same_rank_and_stats() -> void:
	for depth in [4, 6, 8, 10]:
		for difficulty in [0, 3, 7]:
			for seed_value in [42, 1337]:
				var first := EnemySpawner.choose_elite_rank(seed_value, depth, difficulty)
				var second := EnemySpawner.choose_elite_rank(seed_value, depth, difficulty)
				assert_eq(first, second, "deterministic rank for %d:%d:%d" % [seed_value, depth, difficulty])

	var main_a := _spawn_main_with_difficulty(42, 10, 0)
	var main_b := _spawn_main_with_difficulty(42, 10, 0)
	var elite_a := _elite(main_a)
	var elite_b := _elite(main_b)
	assert_not_null(elite_a)
	assert_not_null(elite_b)
	assert_eq(elite_a.rank, elite_b.rank)
	assert_eq(elite_a.cell, elite_b.cell)
	assert_eq(elite_a.max_hp, elite_b.max_hp)


func test_rank_scales_hp_and_currency_keeps_damage_and_snapshot_limits() -> void:
	var data := FloorGenerator.generate(42, 4)
	for rank: int in [1, 2, 3]:
		var player := PlayerState.new(data.start_cell + Vector2i.RIGHT)
		var board := TelegraphBoard.new()
		var elite := Elite.new(data.start_cell, data.grid, player, board, rank)
		var expected_hp: int = CombatConfig.ELITE_HP + (rank - 1) * CombatConfig.ELITE_HP_PER_RANK
		assert_eq(elite.rank, rank)
		assert_eq(elite.max_hp, expected_hp)
		assert_eq(elite.hp, expected_hp)
		elite.awake = true
		elite.take_turn(1)
		assert_true(elite.attack.is_active())
		assert_eq(
			elite.attack.to_dict()["damage"],
			CombatConfig.ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS,
			"rank %d damage must stay unchanged" % rank
		)

	# Natural rank 1, 2 and 3 elites in Main award 3, 4 and 5 kill currency on death,
	# and keep that reward across mid-floor save/reload.
	for pair: Array in [[1, 4, 3], [2, 6, 4], [3, 10, 5]]:
		var target_rank: int = pair[0]
		var depth: int = pair[1]
		var expected_currency: int = pair[2]
		var chosen_seed := -1
		for seed_value in range(1, 101):
			if EnemySpawner.choose_elite_rank(seed_value, depth, 0) == target_rank:
				chosen_seed = seed_value
				break
		assert_ne(chosen_seed, -1, "expected a rank-%d elite seed on floor %d" % [target_rank, depth])
		var fresh := _spawn_main_with_difficulty(chosen_seed, depth, 0)
		var fresh_elite := _elite(fresh)
		assert_not_null(fresh_elite)
		assert_eq(fresh_elite.rank, target_rank)
		assert_eq(fresh_elite.max_hp, CombatConfig.elite_hp_for_rank(target_rank))
		assert_eq(fresh_elite.hp, CombatConfig.elite_hp_for_rank(target_rank))

		var snap := RunSnapshot.capture(fresh)
		var resumed := _spawn_main(100, 1)
		assert_eq(resumed.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
		var restored := _elite(resumed)
		assert_eq(restored.rank, target_rank)
		assert_eq(restored.max_hp, CombatConfig.elite_hp_for_rank(target_rank))
		assert_eq(restored.hp, CombatConfig.elite_hp_for_rank(target_rank))

		# Killing fresh and restored elites awards the exact rank currency (3, 4 or 5).
		var fresh_before: int = fresh.currency.total
		fresh_elite.take_damage(fresh_elite.hp)
		assert_eq(
			fresh.currency.total, fresh_before + expected_currency,
			"fresh rank %d elite awards %d" % [target_rank, expected_currency]
		)
		var resumed_before: int = resumed.currency.total
		restored.take_damage(restored.hp)
		assert_eq(
			resumed.currency.total, resumed_before + expected_currency,
			"restored rank %d elite awards %d" % [target_rank, expected_currency]
		)

		if target_rank == 3:
			# Over-cap HP for the saved rank is rejected.
			var bad_hp := snap.duplicate(true)
			for row in bad_hp.enemies:
				if row.kind == "elite":
					row.hp = CombatConfig.elite_hp_for_rank(3) + 1
			assert_ne(_spawn_main(100, 1).resume_from(bad_hp), OK)
			# Rank-1 row with rank-2 HP is also rejected.
			var bad_rank1_hp := snap.duplicate(true)
			for row in bad_rank1_hp.enemies:
				if row.kind == "elite":
					row.erase("rank")
					row.hp = CombatConfig.elite_hp_for_rank(2)
			assert_ne(_spawn_main(100, 1).resume_from(bad_rank1_hp), OK)

	# Sanctifying a floor with a higher-rank elite dusts it without awarding currency.
	var sanctify_seed := -1
	for seed_value in range(1, 101):
		if EnemySpawner.choose_elite_rank(seed_value, 10, 0) == 3:
			sanctify_seed = seed_value
			break
	assert_ne(sanctify_seed, -1)
	var sanctify_main := _spawn_main_with_difficulty(sanctify_seed, 10, 0)
	var dusted_elite := _elite(sanctify_main)
	assert_not_null(dusted_elite)
	assert_eq(dusted_elite.rank, 3)
	sanctify_main._dust_normal_enemies()
	assert_does_not_have(sanctify_main.enemies, dusted_elite)
	assert_eq(sanctify_main.currency.total, 0, "sanctifying a rank 3 elite awards no currency")
	dusted_elite.take_damage(dusted_elite.hp)
	assert_eq(sanctify_main.currency.total, 0, "dusted rank 3 elite stays unwatched")


func _spawn_main_with_difficulty(seed_value: int, depth: int, difficulty: int) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	main.streak_difficulty = difficulty
	viewport.add_child(main)
	return main
