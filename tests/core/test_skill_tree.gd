extends GutTest
## Skill tree data, prerequisite rules, basket dependencies and the effects that are live.

const TIER_ONE: Array[StringName] = [&"keen_edge", &"true_aim", &"extra_heart", &"quick_shove", &"run_and_gun"]
const BEHAVIOR_PICKS: Array[StringName] = [&"wide_sweep", &"piercing_shot", &"dash"]

var health: PlayerHealth
var upgrades: RunUpgrades
var table: UpgradeTable
var currency: RunCurrency


func before_each() -> void:
	SkillLayout.reset()
	health = PlayerHealth.new()
	upgrades = RunUpgrades.new(health)
	currency = RunCurrency.new()
	currency.total = 100
	_next_table()


func _next_table() -> void:
	table = UpgradeTable.new(upgrades)
	table.unlock()


func _buy(ids: Array[StringName]) -> void:
	for id in ids:
		assert_true(table.add(id), id)
	assert_true(table.confirm(currency))
	_next_table()


func _row_ids() -> Array:
	return table.rows().map(func(row: Dictionary) -> StringName: return row["id"])


func test_tree_matches_the_approved_picks() -> void:
	var blade := UpgradeDef.Branch.BLADE
	var gun := UpgradeDef.Branch.GUN
	var spirit := UpgradeDef.Branch.SPIRIT
	# id: [branch, prerequisites, max level, base cost]
	var expected := {
		&"keen_edge": [blade, [], 2, 4],
		&"wide_sweep": [blade, [&"keen_edge"], 1, 10],
		&"lunge": [blade, [&"wide_sweep"], 1, 12],
		&"true_aim": [gun, [], 2, 4],
		&"piercing_shot": [gun, [&"true_aim"], 1, 10],
		&"charged_shot": [gun, [&"piercing_shot"], 1, 12],
		&"mobile_charge": [gun, [&"charged_shot"], 1, 14],
		&"extra_heart": [spirit, [], 3, 6],
		&"steadfast": [spirit, [&"extra_heart"], 1, 10],
		&"quick_shove": [spirit, [], 2, 5],
		&"run_and_gun": [spirit, [], 1, 10],
		&"freeze": [spirit, [&"dash"], 1, 12],
		&"dash": [spirit, [&"quick_shove"], 1, 10],
	}
	assert_eq(UpgradeConfig.definitions.size(), expected.size())
	var positions := {}
	for id: StringName in expected:
		var def := UpgradeConfig.definitions[id]
		assert_eq(def.id, id)
		assert_eq([def.branch, Array(def.requires), def.max_level, def.base_cost], expected[id], id)
		assert_true(def.implemented, id)
		# Each prerequisite sits one row above the pick that needs it.
		var depth := 0
		var cursor := def
		while not cursor.requires.is_empty():
			depth += 1
			cursor = UpgradeConfig.definitions[cursor.requires[0]]
		assert_eq(def.tree_position.y, depth, id)
		positions[def.tree_position] = true
	assert_eq(positions.size(), expected.size(), "no two picks share a position")


func test_reachable_needs_owned_prerequisites_and_drops_maxed_picks() -> void:
	assert_eq(SkillTree.reachable({}), TIER_ONE)
	var with_heart: Array[StringName] = [
		&"keen_edge", &"true_aim", &"extra_heart", &"steadfast", &"quick_shove", &"run_and_gun"
	]
	assert_eq(SkillTree.reachable({&"extra_heart": 1}), with_heart)
	var maxed: Array[StringName] = [&"wide_sweep", &"true_aim", &"quick_shove", &"run_and_gun"]
	assert_eq(
		SkillTree.reachable({&"extra_heart": 3, &"steadfast": 1, &"keen_edge": 2}), maxed
	)


func test_children_lists_direct_dependants() -> void:
	assert_eq(SkillTree.children(&"keen_edge"), [&"wide_sweep"] as Array[StringName])
	assert_eq(SkillTree.children(&"extra_heart"), [&"steadfast"] as Array[StringName])
	assert_eq(SkillTree.children(&"quick_shove"), [&"dash"] as Array[StringName])
	assert_true(SkillTree.children(&"steadfast").is_empty())
	assert_true(SkillTree.children(&"unknown").is_empty())


func test_prerequisite_can_be_owned_or_in_the_same_basket() -> void:
	assert_false(table.add(&"steadfast"))
	assert_does_not_have(_row_ids(), &"steadfast")
	assert_true(table.add(&"extra_heart"))
	assert_has(_row_ids(), &"steadfast")
	assert_true(table.add(&"steadfast"))
	assert_false(table.add(&"steadfast"), "max level 1")
	assert_eq(table.total_cost(), 16)

	table.cancel()
	assert_false(table.add(&"steadfast"), "a cancelled prerequisite no longer counts")
	_buy([&"extra_heart"])
	assert_true(table.add(&"steadfast"), "owned prerequisite")


func test_removing_a_prerequisite_drops_its_dependants() -> void:
	for id: StringName in [&"extra_heart", &"steadfast", &"keen_edge"]:
		assert_true(table.add(id))
	assert_true(table.remove(&"extra_heart"))
	assert_eq(table.pending_count(&"extra_heart"), 0)
	assert_eq(table.pending_count(&"steadfast"), 0)
	assert_eq(table.pending_count(&"keen_edge"), 1)
	assert_eq(table.total_cost(), 4)
	assert_does_not_have(_row_ids(), &"steadfast")


func test_dependants_stay_while_another_level_supports_them() -> void:
	for id: StringName in [&"extra_heart", &"steadfast", &"extra_heart"]:
		assert_true(table.add(id))
	assert_true(table.remove(&"extra_heart"))
	assert_eq(table.pending_count(&"steadfast"), 1, "one extra heart is still in the basket")

	table.cancel()
	_buy([&"extra_heart"])
	assert_true(table.add(&"extra_heart"))
	assert_true(table.add(&"steadfast"))
	assert_true(table.remove(&"extra_heart"))
	assert_eq(table.pending_count(&"steadfast"), 1, "the owned extra heart supports it")


func test_unimplemented_picks_are_never_offered_or_buyable() -> void:
	_buy([&"keen_edge", &"true_aim", &"quick_shove"])
	for id in BEHAVIOR_PICKS:
		assert_has(_row_ids(), id)
		UpgradeConfig.definitions[id].implemented = false
		assert_false(SkillTree.is_buyable(id, upgrades.owned_levels()), id)
		assert_does_not_have(SkillTree.reachable(upgrades.owned_levels()), id)
		assert_does_not_have(_row_ids(), id)
		assert_false(table.add(id), id)
		UpgradeConfig.definitions[id].implemented = true
	assert_false(SkillTree.is_buyable(&"unknown", {}))


func test_maxed_picks_leave_the_rows_but_pending_ones_stay() -> void:
	assert_true(table.add(&"keen_edge"))
	assert_true(table.add(&"keen_edge"))
	var row: Dictionary = table.rows()[0]
	assert_eq(row["id"], &"keen_edge")
	assert_false(row["can_add"])
	assert_true(row["can_remove"])
	assert_true(table.confirm(currency))
	_next_table()
	assert_does_not_have(_row_ids(), &"keen_edge")


func test_steadfast_weakens_frontal_hits_only() -> void:
	var player := PlayerState.new(Vector2i(3, 3))
	var front := Facing.cell_front(player.cell, player.facing)
	_buy([&"extra_heart"])
	assert_false(health.directional_defense)
	assert_eq(health.take_hit(2, front, player), 2)
	_buy([&"steadfast"])
	assert_true(health.directional_defense)
	assert_eq(health.take_hit(2, front, player), 1)
	var behind := player.cell - Facing.offset(player.facing)
	assert_eq(health.take_hit(2, behind, player), 2)


func test_quick_shove_shortens_the_cooldown_but_never_below_one() -> void:
	assert_eq(upgrades.shove_cooldown_turns(), 3)
	var grid := GridMapData.new(Vector2i(7, 7), GridMapData.Cell.FLOOR)
	var player := PlayerState.new(Vector2i(3, 3))
	var turns := TurnManager.new()
	var enemy := DamageableEntity.new(Vector2i.ZERO)
	var slot := PlayerUtility.new(grid, player, turns, PlayerAttacks.new(grid, player, turns, [enemy]))
	slot.equip(ShoveAbility.new(upgrades))
	# The same equipped shove picks up each purchase.
	for expected: int in [2, 1]:
		_buy([&"quick_shove"])
		enemy.cell = Facing.cell_front(player.cell, player.facing)
		assert_true(slot.try_use())
		assert_eq(slot.cooldown_remaining, expected)
		turns.submit_action(TurnAction.wait())
		assert_eq(slot.cooldown_remaining, expected)
		for _turn in expected:
			enemy.cell = Facing.cell_front(player.cell, player.facing)
			assert_false(slot.try_use())
			turns.submit_action(TurnAction.wait())
		assert_eq(slot.cooldown_remaining, 0)

	var def := UpgradeConfig.definitions[&"quick_shove"]
	var amount := def.amount
	def.amount = 5
	assert_eq(upgrades.shove_cooldown_turns(), 1)
	def.amount = amount


func test_same_actions_give_the_same_result() -> void:
	var results := []
	for _run in 2:
		before_each()
		for id: StringName in [&"extra_heart", &"steadfast", &"quick_shove", &"keen_edge"]:
			table.add(id)
		table.remove(&"extra_heart")
		table.add(&"extra_heart")
		table.confirm(currency)
		_next_table()
		results.append([currency.total, upgrades.owned_levels(), _row_ids(), health.half_hearts])
	assert_eq(results[0], results[1])
	assert_eq(results[0][0], 85, "100 - (5 + 4 + 6)")


func test_run_and_gun_purchase() -> void:
	var pick := UpgradeConfig.definitions[&"run_and_gun"]
	assert_eq(pick.name, "Run and Gun")
	assert_not_null(load(pick.icon_path))
	_buy([&"run_and_gun"])
	assert_eq(currency.total, 90)
	assert_true(upgrades.is_maxed(pick.id))
