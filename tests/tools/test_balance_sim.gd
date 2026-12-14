extends GutTest
## Quick smoke test so the balance report tool doesn't rot.

const BalanceSim := preload("res://scripts/tools/balance_sim.gd")


func test_small_report_has_one_row_per_floor_and_repeats_exactly() -> void:
	var options := BalanceSim.parse_options(["--seeds=2", "--max-turns=100"])
	var report := BalanceSim.build_report(options, 2)
	assert_string_contains(report, "seeds 1 to 2")
	assert_string_contains(report, "not as a verdict")
	var lines := report.split("\n")
	var header := -1
	for i in lines.size():
		if lines[i].begins_with("floor"):
			header = i
	assert_gt(header, -1)
	assert_eq(lines.size(), header + 3, "a header, then one row per floor")
	for floor_index: int in [1, 2]:
		assert_true(lines[header + floor_index].strip_edges().begins_with(str(floor_index)))
	assert_eq(BalanceSim.build_report(options, 2), report, "same options, same report")


func test_options_have_defaults_and_reject_mistakes() -> void:
	assert_eq(BalanceSim.parse_options([]), BalanceSim.DEFAULTS)
	var options := BalanceSim.parse_options(["--seed-start=7", "--upgrades=all"])
	assert_eq(options["seed-start"], 7)
	assert_eq(options["upgrades"], 1)
	for bad: String in ["--seeds=0", "--seeds", "--upgrades=1", "--typo=3"]:
		assert_true(BalanceSim.parse_options([bad]).is_empty(), bad)


func test_floors_spawn_the_same_enemies_as_the_game() -> void:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.floor_index = 6
	add_child_autofree(main)
	var health := PlayerHealth.new()
	var sim := SimulatedFloor.new(
		main.run_seed, 6, health, RunUpgrades.new(health), RunCurrency.new()
	)
	var expected: Array = main.enemies.map(_describe)
	assert_eq(sim.enemies.map(_describe), expected)
	assert_eq(sim.enemies.filter(func(e: DamageableEntity) -> bool: return e is RangedUnit).size(), 2)


func test_buying_takes_the_first_affordable_picks_and_pays_for_them() -> void:
	var currency := RunCurrency.new()
	currency.total = 12
	var upgrades := RunUpgrades.new(PlayerHealth.new())
	var bought := BalanceSim.buy_first_affordable(upgrades, currency)
	assert_eq(bought, [&"keen_edge", &"keen_edge"] as Array[StringName], "4 + 7")
	assert_eq(upgrades.level(&"keen_edge"), 2)
	assert_eq(currency.total, 1)


func _describe(enemy: DamageableEntity) -> String:
	return "%s at %s" % [enemy.get_script().get_global_name(), enemy.cell]
