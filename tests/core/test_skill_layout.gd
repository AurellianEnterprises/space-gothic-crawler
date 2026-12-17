extends GutTest
## Skill tree shuffle (#198): same-seed layouts, branch and tier limits, slot-based
## prerequisites, shared layout for the tree view and upgrade table, and old saves.

const MAIN_SCENE := "res://scenes/main.tscn"


func after_each() -> void:
	SkillLayout.reset()


func _layout_for(run_seed: int) -> Dictionary[StringName, Vector2i]:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%s" % [run_seed, SkillLayout.STREAM]).sha256_buffer().decode_s64(0)
	return SkillLayout.shuffled(rng)


func test_same_seed_same_layout_and_some_seeds_differ() -> void:
	assert_eq(_layout_for(7), _layout_for(7))
	var layouts := {}
	for run_seed in range(1, 40):
		layouts[str(_layout_for(run_seed))] = true
	assert_gt(layouts.size(), 1, "different seeds should give more than one layout")


func test_swaps_stay_within_branch_and_tier() -> void:
	for run_seed in range(1, 60):
		var layout := _layout_for(run_seed)
		assert_true(SkillLayout.is_valid(layout))
		for id: StringName in layout:
			var def: UpgradeDef = UpgradeConfig.definitions[id]
			var other := _default_occupant(layout[id])
			assert_eq(UpgradeConfig.definitions[other].branch, def.branch, "%s crossed branches" % id)
			assert_eq(layout[id].y, def.tree_position.y, "%s changed tier" % id)


func test_is_valid_rejects_cross_tier_and_cross_branch_layouts() -> void:
	var cross_tier := SkillLayout.current()
	cross_tier[&"extra_heart"] = UpgradeConfig.definitions[&"steadfast"].tree_position
	cross_tier[&"steadfast"] = UpgradeConfig.definitions[&"extra_heart"].tree_position
	assert_false(SkillLayout.is_valid(cross_tier))
	var cross_branch := SkillLayout.current()
	cross_branch[&"keen_edge"] = UpgradeConfig.definitions[&"true_aim"].tree_position
	cross_branch[&"true_aim"] = UpgradeConfig.definitions[&"keen_edge"].tree_position
	assert_false(SkillLayout.is_valid(cross_branch))


func test_every_prerequisite_is_reachable_and_one_tier_above() -> void:
	for run_seed in range(1, 60):
		SkillLayout.apply(_layout_for(run_seed))
		var owned: Dictionary[StringName, int] = {}
		# Buying everything reachable, tier by tier, must reach every implemented pick.
		for _round in 10:
			for id in SkillTree.reachable(owned):
				owned[id] = owned.get(id, 0) + 1
		for def: UpgradeDef in UpgradeConfig.definitions.values():
			if def.implemented:
				assert_true(owned.has(def.id), "seed %d: %s unreachable" % [run_seed, def.id])
			for required in SkillLayout.requires_of(def.id):
				assert_eq(
					SkillLayout.position_of(required).y, SkillLayout.position_of(def.id).y - 1,
					"seed %d: %s must sit one tier above %s" % [run_seed, required, def.id]
				)


func test_prerequisites_follow_slots() -> void:
	var layout := SkillLayout.current()
	layout[&"extra_heart"] = UpgradeConfig.definitions[&"run_and_gun"].tree_position
	layout[&"run_and_gun"] = UpgradeConfig.definitions[&"extra_heart"].tree_position
	layout[&"steadfast"] = UpgradeConfig.definitions[&"dash"].tree_position
	layout[&"dash"] = UpgradeConfig.definitions[&"steadfast"].tree_position
	SkillLayout.apply(layout)
	# Dash now sits in Steadfast's old slot, which hangs from the slot Run and Gun moved into.
	assert_eq(SkillLayout.requires_of(&"dash"), [&"run_and_gun"] as Array[StringName])
	assert_eq(SkillLayout.requires_of(&"steadfast"), [&"quick_shove"] as Array[StringName])
	assert_eq(SkillLayout.requires_of(&"extra_heart"), [] as Array[StringName])
	assert_false(SkillTree.is_buyable(&"dash", {&"extra_heart": 1}))
	assert_true(SkillTree.is_buyable(&"dash", {&"run_and_gun": 1}))


func test_main_tree_view_and_upgrade_table_share_the_run_layout() -> void:
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = 4242
	add_child_autofree(main)
	var expected := _layout_for(4242)
	assert_eq(SkillLayout.current(), expected, "Main applies the seeded shuffle")
	var tree := SkillTreeView.new()
	add_child_autofree(tree)
	tree.refresh()
	for edge in tree.get_edges():
		assert_true(SkillLayout.requires_of(edge["to"]).has(edge["from"]))
	var table := UpgradeTable.new(main.upgrades)
	table.unlock()
	var row_ids: Array[StringName] = []
	for row in table.rows():
		row_ids.append(row["id"])
	assert_eq(row_ids, SkillTree.reachable(main.upgrades.owned_levels()))


func test_snapshot_saves_layout_and_old_saves_load_default() -> void:
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = 4242
	add_child_autofree(main)
	var shuffled := SkillLayout.current()
	var snapshot := RunSnapshot.capture(main)
	assert_true(snapshot.has("skill_layout"))

	SkillLayout.reset()
	assert_eq(main.resume_from(snapshot), OK)
	assert_eq(SkillLayout.current(), shuffled, "resume restores the saved layout")

	var old_save := snapshot.duplicate(true)
	old_save.erase("skill_layout")
	assert_eq(main.resume_from(old_save), OK)
	var defaults: Dictionary[StringName, Vector2i] = {}
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		defaults[def.id] = def.tree_position
	assert_eq(SkillLayout.current(), defaults, "old saves use the default layout")

	var bad := snapshot.duplicate(true)
	bad["skill_layout"]["keen_edge"] = [0, 1]
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)


func _default_occupant(slot: Vector2i) -> StringName:
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		if def.tree_position == slot:
			return def.id
	return &""
