extends GutTest
## Adaptive currency miniboss director: deficit thresholds, RNG compatibility,
## elevated/guaranteed spawn behavior, snapshot persistence, challenge parity,
## and earning the bonus only on defeat.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const MAIN_SCENE := "res://scenes/main.tscn"


func _currency_guard(main: Node2D) -> Miniboss:
	for enemy: DamageableEntity in main.enemies:
		if enemy is Miniboss and enemy.guards_currency:
			return enemy
	var enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.CURRENCY)
	if enc != null and enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(enc, false)
		return enc.enemy
	return null


func _spawn_main(seed_value: int, depth: int = 1, difficulty: int = 0) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	main.streak_difficulty = difficulty
	viewport.add_child(main)
	return main


func _max_all_cheap_upgrades(upgrades: RunUpgrades) -> void:
	# Leave only tier-2 / 10+ cost upgrades reachable so cheapest_upgrade_cost() == 10.
	upgrades.restore_levels({
		&"keen_edge": UpgradeConfig.definitions[&"keen_edge"].max_level,
		&"true_aim": UpgradeConfig.definitions[&"true_aim"].max_level,
		&"extra_heart": UpgradeConfig.definitions[&"extra_heart"].max_level,
		&"quick_shove": UpgradeConfig.definitions[&"quick_shove"].max_level,
	})


func test_director_thresholds_cheapest_cost_and_floor_estimate() -> void:
	assert_eq(RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE, 0.5)
	assert_eq(RewardConfig.CURRENCY_MINIBOSS_MILD_CHANCE, 0.75)
	assert_eq(RewardConfig.CURRENCY_MINIBOSS_SEVERE_CHANCE, 1.0)
	assert_eq(RewardConfig.CURRENCY_MINIBOSS_SEVERE_DEFICIT_RATIO, 0.5)

	# No deficit or no remaining buyable upgrades -> 50% base chance.
	assert_eq(MinibossSpawner.currency_room_chance(-1, 0, 0), 0.5)
	assert_eq(MinibossSpawner.currency_room_chance(0, 0, 0), 0.5)
	assert_eq(MinibossSpawner.currency_room_chance(10, 4, 6), 0.5)
	assert_eq(MinibossSpawner.currency_room_chance(10, 5, 7), 0.5)

	# Mild deficit: 0 < deficit <= 50% of cheapest upgrade price -> 75%.
	assert_eq(MinibossSpawner.currency_room_chance(10, 0, 9), 0.75, "deficit 1 of 10")
	assert_eq(MinibossSpawner.currency_room_chance(10, 2, 3), 0.75, "deficit 5 of 10 (exact half)")
	assert_eq(MinibossSpawner.currency_room_chance(5, 0, 3), 0.75, "deficit 2 of 5")

	# Severe deficit: strictly more than half of cheapest upgrade price -> 100%.
	assert_eq(MinibossSpawner.currency_room_chance(10, 0, 4), 1.0, "deficit 6 of 10")
	assert_eq(MinibossSpawner.currency_room_chance(10, 0, 0), 1.0, "deficit 10 of 10")
	assert_eq(MinibossSpawner.currency_room_chance(5, 0, 2), 1.0, "deficit 3 of 5")

	# Cheapest upgrade cost progresses as cheap picks are bought and hits -1 when all are maxed.
	var upgrades := RunUpgrades.new(PlayerHealth.new())
	assert_eq(MinibossSpawner.cheapest_upgrade_cost(upgrades), 4)
	_max_all_cheap_upgrades(upgrades)
	assert_eq(MinibossSpawner.cheapest_upgrade_cost(upgrades), 10)
	var all_maxed: Dictionary[StringName, int] = {}
	for id: StringName in UpgradeConfig.definitions:
		all_maxed[id] = UpgradeConfig.definitions[id].max_level
	upgrades.restore_levels(all_maxed)
	assert_eq(MinibossSpawner.cheapest_upgrade_cost(upgrades), -1)

	# Floor currency estimate matches planned enemy tiers on floor 1 (4 demons + 1 warden).
	assert_eq(
		MinibossSpawner.estimated_floor_currency(1, 42, 0),
		2 * CombatConfig.demon_pack_count_for_floor(1) * RewardConfig.NORMAL_KILL_CURRENCY
		+ RewardConfig.MINIBOSS_KILL_CURRENCY
	)


func test_no_deficit_matches_legacy_coin_flip_and_is_deterministic() -> void:
	for seed_value in range(1, 61):
		for depth in [1, 4, 10]:
			var service := RngServiceScript.new()
			service.start_run(("%d:%d" % [seed_value, depth]).sha256_buffer().decode_s64(0))
			var legacy_rng := service.stream(&"currency_miniboss")
			var legacy_flip := legacy_rng.randi_range(0, 1) != 0
			service.free()

			var data := FloorGenerator.generate(seed_value, depth)
			var replay := FloorGenerator.generate(
				seed_value, depth, true, RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE
			)
			assert_eq(data.currency_room, replay.currency_room, "seed %d floor %d" % [seed_value, depth])
			assert_eq(data.currency_door, replay.currency_door, "seed %d floor %d" % [seed_value, depth])
			var eligible := FloorGenerator.eligible_currency_rooms(data)
			if not legacy_flip or eligible.is_empty():
				assert_false(data.currency_room.has_area(), "seed %d floor %d" % [seed_value, depth])
			else:
				assert_true(data.currency_room.has_area(), "seed %d floor %d" % [seed_value, depth])


func test_mild_deficit_raises_rate_to_75_percent_and_severe_guarantees_eligible_room() -> void:
	var eligible_total := 0
	var base_hits := 0
	var mild_hits := 0
	var severe_hits := 0
	var ineligible_severe_hits := 0

	for seed_value in range(1, 241):
		var base := FloorGenerator.generate(seed_value, 1, true, RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE)
		var mild := FloorGenerator.generate(seed_value, 1, true, RewardConfig.CURRENCY_MINIBOSS_MILD_CHANCE)
		var severe := FloorGenerator.generate(seed_value, 1, true, RewardConfig.CURRENCY_MINIBOSS_SEVERE_CHANCE)
		var eligible := FloorGenerator.eligible_currency_rooms(base)

		if eligible.is_empty():
			if severe.currency_room.has_area():
				ineligible_severe_hits += 1
			continue

		eligible_total += 1
		if base.currency_room.has_area():
			base_hits += 1
			assert_eq(mild.currency_room, base.currency_room, "mild stays monotonic on seed %d" % seed_value)
			assert_eq(severe.currency_room, base.currency_room, "severe stays monotonic on seed %d" % seed_value)
		if mild.currency_room.has_area():
			mild_hits += 1
			assert_eq(severe.currency_room, mild.currency_room, "severe stays monotonic on seed %d" % seed_value)
		if severe.currency_room.has_area():
			severe_hits += 1

	assert_gt(eligible_total, 150, "enough eligible floors to measure rates")
	assert_eq(ineligible_severe_hits, 0, "severe deficit never invents a room when none is eligible")
	assert_eq(severe_hits, eligible_total, "severe deficit guarantees a room whenever one is eligible")
	var base_rate := float(base_hits) / float(eligible_total)
	var mild_rate := float(mild_hits) / float(eligible_total)
	assert_between(base_rate, 0.38, 0.62, "base rate near 50%")
	assert_between(mild_rate, 0.65, 0.85, "mild rate near 75%")
	assert_gt(mild_hits, base_hits, "mild deficit spawns more currency rooms than base")


func test_main_applies_deficit_persists_in_snapshot_and_requires_kill_for_bonus() -> void:
	# Find a floor-1 seed where base 0.5 omits the room, mild 0.75 spawns it.
	var lifted_seed := -1
	for seed_value in range(1, 200):
		var base := FloorGenerator.generate(seed_value, 1, true, 0.5)
		var mild := FloorGenerator.generate(seed_value, 1, true, 0.75)
		if not base.currency_room.has_area() and mild.currency_room.has_area():
			lifted_seed = seed_value
			break
	assert_ne(lifted_seed, -1, "must find a seed lifted from absent at 50% to present at 75%")

	# Fresh run has no deficit (cheapest 4 <= estimated 7): no currency room on lifted_seed.
	var fresh := _spawn_main(lifted_seed, 1, 0)
	assert_eq(fresh.floor_currency_chance, 0.5)
	assert_false(fresh.floor_data.currency_room.has_area())
	assert_null(_currency_guard(fresh))

	# With cheap upgrades maxed (cheapest 10) and 0 saved currency, floor 1 (estimated 7)
	# has a mild deficit (3 <= 5) -> 75% chance -> spawns the currency miniboss.
	_max_all_cheap_upgrades(fresh.upgrades)
	fresh.currency.set_total(0)
	fresh._enter_floor()
	assert_eq(fresh.floor_currency_chance, 0.75)
	assert_true(fresh.floor_data.currency_room.has_area())
	var guard := _currency_guard(fresh)
	assert_not_null(guard)

	# Snapshot round-trips the elevated chance and currency guard cleanly.
	var snap := RunSnapshot.capture(fresh)
	assert_eq(float(snap["currency_chance"]), 0.75)
	var restored := _spawn_main(1, 1, 0)
	assert_eq(RunSnapshot.restore(restored, JSON.parse_string(JSON.stringify(snap))), OK)
	assert_eq(restored.floor_currency_chance, 0.75)
	assert_eq(restored.floor_data.currency_room, fresh.floor_data.currency_room)
	var restored_guard := _currency_guard(restored)
	assert_not_null(restored_guard)

	# Entering the room or merely damaging the miniboss earns nothing; defeating it pays the bonus.
	restored.player.cell = restored.floor_data.currency_room.get_center()
	assert_eq(restored.currency.total, 0)
	assert_false(restored.currency_reward_granted)
	restored_guard.take_damage(1)
	assert_true(restored_guard.is_alive())
	assert_eq(restored.currency.total, 0)
	assert_false(restored.currency_reward_granted)
	restored_guard.take_damage(99)
	assert_false(restored_guard.is_alive())
	assert_eq(
		restored.currency.total,
		RewardConfig.MINIBOSS_KILL_CURRENCY + RewardConfig.CURRENCY_MINIBOSS_BONUS
	)
	assert_true(restored.currency_reward_granted)


func test_challenge_run_uses_same_adaptive_rule() -> void:
	var lifted_seed := -1
	for seed_value in range(1, 200):
		var base := FloorGenerator.generate(seed_value, 1, true, 0.5)
		var mild := FloorGenerator.generate(seed_value, 1, true, 0.75)
		if not base.currency_room.has_area() and mild.currency_room.has_area():
			lifted_seed = seed_value
			break
	assert_ne(lifted_seed, -1)

	var temp_dir := "user://test_adaptive_challenge_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(temp_dir)
	var screen := SlotScreen.new()
	screen.save_dir = temp_dir
	add_child_autofree(screen)
	await wait_process_frames(1)

	screen.slots.remember_seed(1, lifted_seed)
	screen.open_slot(1, true)
	await wait_process_frames(2)

	var challenge_main: Node2D = screen.main
	assert_true(challenge_main.save_slots.is_challenge)
	assert_eq(challenge_main.floor_currency_chance, 0.5)
	assert_false(challenge_main.floor_data.currency_room.has_area())

	_max_all_cheap_upgrades(challenge_main.upgrades)
	challenge_main.currency.set_total(0)
	challenge_main._enter_floor()
	assert_eq(challenge_main.floor_currency_chance, 0.75)
	assert_true(challenge_main.floor_data.currency_room.has_area())
	assert_not_null(_currency_guard(challenge_main))

	var dir := DirAccess.open(temp_dir)
	if dir != null:
		for file_name: String in dir.get_files():
			DirAccess.remove_absolute(temp_dir.path_join(file_name))
	if DirAccess.dir_exists_absolute(temp_dir):
		DirAccess.remove_absolute(temp_dir)
