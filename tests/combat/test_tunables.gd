extends GutTest
## The balance table lists every config number with its current value and source.

## Constants in the config classes that aren't balance numbers for the game.
const NOT_LISTED: Array[String] = ["DUMMY_HP"]


func _by_source() -> Dictionary[String, Variant]:
	var result: Dictionary[String, Variant] = {}
	for entry in Tunables.entries():
		assert_false(result.has(entry["source"]), "%s is listed once" % entry["source"])
		result[entry["source"]] = entry["value"]
	return result


func test_every_config_number_is_listed_with_its_value() -> void:
	var listed := _by_source()
	for config: Script in [CombatConfig, RewardConfig, UpgradeConfig]:
		var constants := config.get_script_constant_map()
		for constant: String in constants:
			var value: Variant = constants[constant]
			if constant in NOT_LISTED or not typeof(value) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]:
				continue
			var source := "%s: %s" % [config.resource_path.get_file(), constant]
			assert_true(listed.has(source), "add %s to Tunables" % source)
			assert_eq(listed.get(source), value, source)


func test_floor_counts_match_the_count_functions() -> void:
	var listed := _by_source()
	var counts: Array[Callable] = [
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
