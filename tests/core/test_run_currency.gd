extends GutTest


func test_reward_config_values_for_every_tier() -> void:
	assert_eq(RewardConfig.NORMAL_KILL_CURRENCY, 1)
	assert_eq(RewardConfig.CHEST_KILL_CURRENCY, 2)
	assert_eq(RewardConfig.ELITE_KILL_CURRENCY, 3)
	assert_eq(RewardConfig.ELITE_RANK2_KILL_CURRENCY, 4)
	assert_eq(RewardConfig.ELITE_RANK3_KILL_CURRENCY, 5)
	assert_eq(RewardConfig.MINIBOSS_KILL_CURRENCY, 5)
	assert_eq(RewardConfig.BOSS_KILL_CURRENCY, 10)
	assert_eq(RewardConfig.value_for(RewardConfig.Tier.NORMAL), RewardConfig.NORMAL_KILL_CURRENCY)
	assert_eq(RewardConfig.value_for(RewardConfig.Tier.ELITE), RewardConfig.ELITE_KILL_CURRENCY)
	assert_eq(RewardConfig.value_for(RewardConfig.Tier.MINIBOSS), RewardConfig.MINIBOSS_KILL_CURRENCY)
	assert_eq(RewardConfig.value_for(RewardConfig.Tier.BOSS), RewardConfig.BOSS_KILL_CURRENCY)
	assert_eq(RewardConfig.elite_value_for_rank(0), RewardConfig.ELITE_KILL_CURRENCY)
	assert_eq(RewardConfig.elite_value_for_rank(1), RewardConfig.ELITE_KILL_CURRENCY)
	assert_eq(RewardConfig.elite_value_for_rank(2), RewardConfig.ELITE_RANK2_KILL_CURRENCY)
	assert_eq(RewardConfig.elite_value_for_rank(3), RewardConfig.ELITE_RANK3_KILL_CURRENCY)
	assert_eq(RewardConfig.elite_value_for_rank(4), RewardConfig.ELITE_RANK3_KILL_CURRENCY)


func test_elite_kills_award_currency_by_rank_and_unwatched_elites_award_nothing() -> void:
	var data := FloorGenerator.generate(42, 4)
	var player := PlayerState.new(data.start_cell)
	var board := TelegraphBoard.new()
	var currency := RunCurrency.new()
	var expected_total := 0
	for pair: Array in [[1, 3], [2, 4], [3, 5]]:
		var rank: int = pair[0]
		var expected_award: int = pair[1]
		var elite := Elite.new(data.start_cell, data.grid, player, board, rank)
		assert_true(currency.watch(elite, RewardConfig.Tier.ELITE))
		elite.take_damage(elite.hp)
		expected_total += expected_award
		assert_eq(currency.total, expected_total, "rank %d elite awards %d" % [rank, expected_award])

	# Unwatched (e.g. sanctified or removed) higher-rank elites still award nothing.
	for rank: int in [2, 3]:
		var dusted := Elite.new(data.start_cell, data.grid, player, board, rank)
		assert_true(currency.watch(dusted, RewardConfig.Tier.ELITE))
		currency.unwatch(dusted)
		dusted.take_damage(dusted.hp)
		assert_eq(currency.total, expected_total, "unwatched rank %d elite awards nothing" % rank)


func test_normal_kill_awards_configured_value_and_partial_damage_awards_nothing() -> void:
	var currency := RunCurrency.new()
	watch_signals(currency)
	var enemy := DamageableEntity.new(Vector2i(2, 2), CombatConfig.BASIC_DEMON_HP)

	assert_true(currency.watch(enemy, RewardConfig.Tier.NORMAL))
	assert_eq(currency.total, 0)

	enemy.take_damage(1)
	assert_eq(currency.total, 0)
	assert_signal_not_emitted(currency, "total_changed")

	enemy.take_damage(enemy.hp)
	assert_eq(currency.total, RewardConfig.value_for(RewardConfig.Tier.NORMAL))
	assert_signal_emit_count(currency, "total_changed", 1)
	assert_eq(get_signal_parameters(currency, "total_changed"), [1])


func test_higher_tiers_read_values_from_reward_config() -> void:
	var currency := RunCurrency.new()
	var expected := 0
	for tier: RewardConfig.Tier in [
		RewardConfig.Tier.NORMAL,
		RewardConfig.Tier.ELITE,
		RewardConfig.Tier.MINIBOSS,
		RewardConfig.Tier.BOSS,
	]:
		var enemy := DamageableEntity.new(Vector2i.ZERO, 1)
		assert_true(currency.watch(enemy, tier))
		enemy.take_damage(1)
		expected += RewardConfig.value_for(tier)
		assert_eq(currency.total, expected)


func test_entity_awards_currency_only_once_and_ignores_invalid_watches() -> void:
	var currency := RunCurrency.new()
	watch_signals(currency)
	var enemy := DamageableEntity.new(Vector2i(1, 1), 2)

	assert_false(currency.watch(null, RewardConfig.Tier.NORMAL))
	assert_true(currency.watch(enemy, RewardConfig.Tier.NORMAL))
	assert_false(currency.watch(enemy, RewardConfig.Tier.BOSS), "duplicate watch is ignored")

	enemy.take_damage(2)
	assert_eq(currency.total, RewardConfig.value_for(RewardConfig.Tier.NORMAL))
	assert_signal_emit_count(currency, "total_changed", 1)

	# Extra damage, manual repeat signal or re-watching a dead entity award nothing.
	enemy.take_damage(2)
	enemy.died.emit()
	assert_false(currency.watch(enemy, RewardConfig.Tier.NORMAL))
	assert_eq(currency.total, RewardConfig.value_for(RewardConfig.Tier.NORMAL))
	assert_signal_emit_count(currency, "total_changed", 1)


func test_removing_or_unwatching_without_died_awards_nothing() -> void:
	var currency := RunCurrency.new()
	watch_signals(currency)

	# 1. Watched entity discarded without dying (e.g. despawned): no currency and no leak.
	var weak_discarded := _watch_and_discard(currency)
	assert_null(weak_discarded.get_ref(), "RunCurrency does not keep discarded enemies alive")
	assert_eq(currency.total, 0)
	assert_signal_not_emitted(currency, "total_changed")

	# 2. Explicitly unwatched entity (e.g. dusted by sanctification): never awards currency.
	var dusted := DamageableEntity.new(Vector2i(3, 3), 2)
	assert_true(currency.watch(dusted, RewardConfig.Tier.NORMAL))
	currency.unwatch(dusted)
	dusted.take_damage(2)
	assert_eq(currency.total, 0)
	assert_signal_not_emitted(currency, "total_changed")


func test_reset_zeros_total_and_disconnects_live_entities() -> void:
	var currency := RunCurrency.new()
	watch_signals(currency)

	var killed := DamageableEntity.new(Vector2i(1, 1), 1)
	var survivor := DamageableEntity.new(Vector2i(2, 2), 1)
	assert_true(currency.watch(killed, RewardConfig.Tier.NORMAL))
	assert_true(currency.watch(survivor, RewardConfig.Tier.ELITE))

	killed.take_damage(1)
	assert_eq(currency.total, 1)
	assert_signal_emit_count(currency, "total_changed", 1)

	currency.reset()
	assert_eq(currency.total, 0)
	assert_signal_emit_count(currency, "total_changed", 2)
	assert_eq(get_signal_parameters(currency, "total_changed", 1), [0])

	# Resetting again when already zero is a no-op.
	currency.reset()
	assert_signal_emit_count(currency, "total_changed", 2)

	# Survivors from before reset no longer award currency if killed later.
	survivor.take_damage(1)
	assert_eq(currency.total, 0)
	assert_signal_emit_count(currency, "total_changed", 2)


func _watch_and_discard(currency: RunCurrency) -> WeakRef:
	var entity := DamageableEntity.new(Vector2i(4, 4), 2)
	currency.watch(entity, RewardConfig.Tier.NORMAL)
	return weakref(entity)


func test_add_increases_total_for_positive_amounts_only() -> void:
	var currency := RunCurrency.new()
	watch_signals(currency)
	assert_false(currency.add(0))
	assert_false(currency.add(-2))
	assert_eq(currency.total, 0)
	assert_signal_not_emitted(currency, "total_changed")

	assert_true(currency.add(RewardConfig.CHEST_KILL_CURRENCY))
	assert_eq(currency.total, 2)
	assert_signal_emit_count(currency, "total_changed", 1)
	assert_eq(get_signal_parameters(currency, "total_changed"), [2])
