extends GutTest
## The balance table lists every config number with its current value and source.

## Constants in the config classes that aren't balance numbers for the game.
const NOT_LISTED: Array[String] = ["DUMMY_HP"]


func after_each() -> void:
	Tunables.reset_all()


func _by_source() -> Dictionary[String, Variant]:
	var result: Dictionary[String, Variant] = {}
	for entry in Tunables.entries():
		assert_false(result.has(entry["source"]), "%s is listed once" % entry["source"])
		result[entry["source"]] = entry["value"]
	return result


func test_every_config_number_is_listed_with_its_value() -> void:
	var listed := _by_source()
	for config: Script in [CombatConfig, RewardConfig, UpgradeConfig]:
		var values := Tunables.config_values(config)
		assert_gt(values.size(), 0, "%s exposes balance values" % config.resource_path.get_file())
		for key: String in values:
			var value: Variant = values[key]
			if key in NOT_LISTED:
				continue
			var source := "%s: %s" % [config.resource_path.get_file(), key]
			assert_true(listed.has(source), "add %s to Tunables" % source)
			assert_eq(listed.get(source), value, source)


func test_floor_counts_match_the_count_functions() -> void:
	var listed := _by_source()
	var counts: Array[Callable] = [
		CombatConfig.demon_pack_count_for_floor,
		CombatConfig.basic_demon_count_for_floor,
		CombatConfig.swarm_group_count_for_floor,
		CombatConfig.ranged_count_for_floor,
		CombatConfig.rush_pack_count_for_floor,
	]
	for count in counts:
		var values: Array = listed["combat_config.gd: %s()" % count.get_method()]
		assert_eq(values.size(), Tunables.LAST_FLOOR)
		for i in values.size():
			assert_eq(values[i], count.call(i + 1), "%s floor %d" % [count.get_method(), i + 1])
	assert_eq(Tunables.LAST_FLOOR, load("res://scripts/world/main.gd").LAST_FLOOR)


func test_every_pick_lists_its_price_curve_amount_and_levels() -> void:
	var listed := _by_source()
	for id in UpgradeConfig.definitions:
		var def := UpgradeConfig.definitions[id]
		var source := "upgrade_config.gd: definitions[%s]." % id
		var prices: Array = listed[source + "base_cost"]
		assert_eq(prices.size(), def.max_level, id)
		for i in prices.size():
			assert_eq(prices[i], def.base_cost + UpgradeConfig.COST_STEP_PER_PURCHASE * i, id)
		assert_eq(listed[source + "amount"], def.amount, id)
		assert_eq(listed[source + "max_level"], def.max_level, id)


func test_groups_are_complete_and_contiguous() -> void:
	var groups: Array[String] = []
	for entry in Tunables.entries():
		if groups.is_empty() or groups.back() != entry["group"]:
			groups.append(entry["group"])
	assert_eq(groups, [
		Tunables.PLAYER, Tunables.ENEMIES, Tunables.MINIBOSS,
		Tunables.REWARDS, Tunables.UPGRADES, Tunables.UTILITY, Tunables.HAZARDS,
	] as Array[String])


func test_query_string_flag_detection() -> void:
	assert_true(Tunables.requested("?tune=1"))
	assert_true(Tunables.requested("tune=1"))
	assert_true(Tunables.requested("?gallery=1&tune=1"))
	assert_true(Tunables.requested("?tune=1&foo=bar"))
	assert_false(Tunables.requested(""))
	assert_false(Tunables.requested("?"))
	assert_false(Tunables.requested("?tune=0"))
	assert_false(Tunables.requested("?tune=true"))
	assert_false(Tunables.requested("?gallery=1"))


func test_live_edits_track_tuned_state_bounds_and_reset() -> void:
	assert_false(Tunables.is_tuned())
	var melee_src := "combat_config.gd: MELEE_DAMAGE"
	var default_melee := CombatConfig.MELEE_DAMAGE
	assert_true(Tunables.step_value(melee_src, 1))
	assert_eq(CombatConfig.MELEE_DAMAGE, default_melee + 1)
	assert_true(Tunables.is_tuned())
	assert_true(Tunables.is_entry_tuned(melee_src))

	# Returning to default clears tuned state immediately.
	assert_true(Tunables.step_value(melee_src, -1))
	assert_eq(CombatConfig.MELEE_DAMAGE, default_melee)
	assert_false(Tunables.is_tuned())

	# Bounds keep positive divisors/HP safe.
	assert_true(Tunables.set_value(melee_src, 0))
	assert_eq(CombatConfig.MELEE_DAMAGE, 1)

	# Float stepping returns cleanly to default without float drift.
	var ratio_src := "combat_config.gd: SANCTIFY_HEAL_RATIO"
	var default_ratio := CombatConfig.SANCTIFY_HEAL_RATIO
	assert_true(Tunables.step_value(ratio_src, 1))
	assert_true(Tunables.is_entry_tuned(ratio_src))
	assert_true(Tunables.step_value(ratio_src, -1))
	assert_almost_eq(CombatConfig.SANCTIFY_HEAL_RATIO, default_ratio, 0.0001)
	assert_false(Tunables.is_entry_tuned(ratio_src))

	# Bool toggle and upgrade definition edits work and reset cleanly.
	var bool_src := "combat_config.gd: SHOVE_CANCELS_WARNING"
	assert_true(Tunables.step_value(bool_src, 1))
	assert_false(CombatConfig.SHOVE_CANCELS_WARNING)
	var cost_src := "upgrade_config.gd: definitions[keen_edge].base_cost"
	var default_cost := UpgradeConfig.definitions[&"keen_edge"].base_cost
	assert_true(Tunables.step_value(cost_src, 1))
	assert_eq(UpgradeConfig.definitions[&"keen_edge"].base_cost, default_cost + 1)

	# Read-only constants ignore edits.
	assert_false(Tunables.step_value("combat_config.gd: BOSS_FLOOR", 1))
	assert_eq(CombatConfig.BOSS_FLOOR, 10)

	# Reset restores everything and clears tuned state.
	Tunables.reset_all()
	assert_eq(CombatConfig.MELEE_DAMAGE, default_melee)
	assert_true(CombatConfig.SHOVE_CANCELS_WARNING)
	assert_eq(UpgradeConfig.definitions[&"keen_edge"].base_cost, default_cost)
	assert_false(Tunables.is_tuned())


func test_with_defaults_temporarily_restores_compiled_values() -> void:
	var default_ap := CombatConfig.PLAYER_ACTION_POINTS
	var default_hearts := CombatConfig.PLAYER_STARTING_MAX_HEARTS
	var default_half_hearts := CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS
	var default_max_level := UpgradeConfig.definitions[&"keen_edge"].max_level

	assert_true(Tunables.set_value("combat_config.gd: PLAYER_ACTION_POINTS", default_ap + 2))
	assert_true(Tunables.set_value("combat_config.gd: PLAYER_STARTING_MAX_HEARTS", default_hearts + 1))
	assert_true(Tunables.set_value("combat_config.gd: PLAYER_STARTING_MAX_HALF_HEARTS", default_half_hearts + 3))
	assert_true(Tunables.set_value("upgrade_config.gd: definitions[keen_edge].max_level", default_max_level + 2))

	var observed: Dictionary = Tunables.with_defaults(func() -> Dictionary:
		# Nested with_defaults runs safely when already at defaults.
		var nested_ap: int = Tunables.with_defaults(func() -> int: return CombatConfig.PLAYER_ACTION_POINTS)
		return {
			"ap": CombatConfig.PLAYER_ACTION_POINTS,
			"nested_ap": nested_ap,
			"hearts": CombatConfig.PLAYER_STARTING_MAX_HEARTS,
			"half_hearts": CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS,
			"max_level": UpgradeConfig.definitions[&"keen_edge"].max_level,
			"tuned": Tunables.is_tuned(),
		}
	)
	assert_eq(observed["ap"], default_ap)
	assert_eq(observed["nested_ap"], default_ap)
	assert_eq(observed["hearts"], default_hearts)
	assert_eq(observed["half_hearts"], default_half_hearts)
	assert_eq(observed["max_level"], default_max_level)
	assert_false(observed["tuned"])

	# Active session values are restored intact afterward.
	assert_true(Tunables.is_tuned())
	assert_eq(CombatConfig.PLAYER_ACTION_POINTS, default_ap + 2)
	assert_eq(CombatConfig.PLAYER_STARTING_MAX_HEARTS, default_hearts + 1)
	assert_eq(CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS, default_half_hearts + 3)
	assert_eq(UpgradeConfig.definitions[&"keen_edge"].max_level, default_max_level + 2)


func test_demon_pack_defaults_and_unlocks() -> void:
	var listed := _by_source()
	assert_eq(listed["combat_config.gd: DEMON_PACK_BASE_COUNT"], 2)
	assert_eq(listed["combat_config.gd: DEMON_PACK_FLOORS_PER_EXTRA"], 2)
	assert_eq(listed["combat_config.gd: RANGED_FIRST_FLOOR"], 2)
	assert_eq(listed["combat_config.gd: RUSH_FIRST_FLOOR"], 3)
	assert_eq(listed["combat_config.gd: GRENADIER_FIRST_FLOOR"], 4)
	assert_eq(listed["combat_config.gd: demon_pack_count_for_floor()"], [2, 2, 3, 3, 4, 4, 5, 5, 6, 6])
