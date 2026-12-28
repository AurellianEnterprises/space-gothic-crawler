extends GutTest
## Smoke and behavior tests for the balance report tool and SimulatedFloor.

const BalanceSim := preload("res://scripts/tools/balance_sim.gd")


func test_small_report_has_one_row_per_floor_and_repeats_exactly() -> void:
	var options := BalanceSim.parse_options(["--seeds=2", "--max-turns=100"])
	var report := BalanceSim.build_report(options, 2)
	assert_string_contains(report, "seeds 1 to 2")
	assert_string_contains(report, "difficulty 0")
	assert_string_contains(report, "not as a verdict")
	assert_string_contains(report, "Damage by enemy type")
	assert_string_contains(report, "Damage by hazard type")
	var lines := report.split("\n")
	var summary_header := _find_line_starting(lines, "floor  enemies")
	var enemy_header := _find_line_starting(lines, "floor  demon")
	var hazard_header := _find_line_starting(lines, "floor  electric")
	assert_gt(summary_header, -1)
	assert_gt(enemy_header, summary_header + 2)
	assert_gt(hazard_header, enemy_header + 2)
	assert_eq(lines.size(), hazard_header + 3, "a header, then one row per floor in final table")
	for header in [summary_header, enemy_header, hazard_header]:
		for floor_index: int in [1, 2]:
			assert_true(lines[header + floor_index].strip_edges().begins_with(str(floor_index)))
	assert_eq(BalanceSim.build_report(options, 2), report, "same options, same report")


func test_currency_counts_only_enemies_the_knight_killed() -> void:
	var gave_up := _floor_one_row(1)
	assert_eq(gave_up["timed_out"], 1)
	assert_eq(gave_up["currency"], 0, "no kills, no currency")

	var cleared := _floor_one_row(400)
	assert_eq(cleared["cleared"], 1)
	assert_gt(cleared["currency"], 0)

	# One turn short of clearing, the last kill is missing but the earlier ones still count.
	var almost := _floor_one_row(cleared["clear_turns"] - 1)
	assert_eq(almost["timed_out"], 1)
	assert_gt(almost["currency"], 0)
	assert_lt(almost["currency"], cleared["currency"])


func test_report_buys_nothing_when_no_currency_was_earned() -> void:
	var options := BalanceSim.parse_options(["--seeds=1", "--max-turns=1"])
	var lines := BalanceSim.build_report(options, 1).split("\n")
	var summary_header := _find_line_starting(lines, "floor  enemies")
	var row := lines[summary_header + 1].split(" ", false)
	assert_eq(row[-2], "0.0", "currency")
	assert_eq(row[-1], "-", "buys")


func test_options_have_defaults_and_reject_mistakes() -> void:
	assert_eq(BalanceSim.parse_options([]), BalanceSim.DEFAULTS)
	var options := BalanceSim.parse_options(["--seed-start=7", "--difficulty=5", "--upgrades=all"])
	assert_eq(options["seed-start"], 7)
	assert_eq(options["difficulty"], 5)
	assert_eq(options["upgrades"], 1)
	assert_eq(BalanceSim.parse_options(["--difficulty=0"])["difficulty"], 0)
	assert_eq(BalanceSim.parse_options(["--difficulty=7"])["difficulty"], 7)
	for bad: String in [
		"--seeds=0", "--seeds", "--upgrades=1", "--typo=3",
		"--difficulty=-1", "--difficulty=8", "--difficulty=abc",
	]:
		assert_true(BalanceSim.parse_options([bad]).is_empty(), bad)


func _described_with_pending(main: Node2D) -> Array:
	var described: Array = main.enemies.map(_describe)
	var pending: Array[MinibossEncounter] = []
	for enc: MinibossEncounter in main.miniboss_encounters:
		if enc.state == MinibossEncounter.State.PENDING and enc.roster_index >= 0:
			pending.append(enc)
	pending.sort_custom(
		func(a: MinibossEncounter, b: MinibossEncounter) -> bool:
			return a.roster_index < b.roster_index
	)
	for enc: MinibossEncounter in pending:
		described.insert(mini(enc.roster_index, described.size()), "Miniboss at %s" % enc.planned_cell)
	return described


func test_floors_spawn_the_same_enemies_as_the_game() -> void:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.floor_index = 6
	add_child_autofree(main)
	var health := PlayerHealth.new()
	var sim := SimulatedFloor.new(
		main.run_seed, 6, health, RunUpgrades.new(health), RunCurrency.new()
	)
	var expected := _described_with_pending(main)
	assert_eq(sim.enemies.map(_describe), expected)
	assert_eq(sim.enemies.filter(
		func(e: DamageableEntity) -> bool: return e is RangedUnit and not e is DiagonalShooter
	).size(), 2)
	assert_eq(sim.enemies.filter(func(e: DamageableEntity) -> bool: return e is DiagonalShooter).size(), 1)


func test_difficulty_matches_real_game_enemy_composition() -> void:
	var diff_seed := -1
	for candidate in range(1, 30):
		var plan0 := EnemySpawner.composition_plan(candidate, 1, 0)
		var plan7 := EnemySpawner.composition_plan(candidate, 1, 7)
		if plan0 != plan7:
			diff_seed = candidate
			break
	assert_gt(diff_seed, 0, "expected a seed where difficulty 7 alters floor 1 composition")

	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = diff_seed
	main.floor_index = 1
	main.streak_difficulty = 7
	add_child_autofree(main)

	var h0 := PlayerHealth.new()
	var sim0 := SimulatedFloor.new(diff_seed, 1, h0, RunUpgrades.new(h0), RunCurrency.new(), DashAbility.new(), 0)
	var h7 := PlayerHealth.new()
	var sim7 := SimulatedFloor.new(diff_seed, 1, h7, RunUpgrades.new(h7), RunCurrency.new(), DashAbility.new(), 7)

	assert_eq(sim7.enemies.map(_describe), _described_with_pending(main))
	assert_ne(sim7.enemies.map(_describe), sim0.enemies.map(_describe))


func test_sim_uses_two_action_points_with_short_move_and_dash() -> void:
	var saw_partial_ap := false
	var saw_two_ap_dash := false
	for seed_val in range(1, 15):
		var health := PlayerHealth.new()
		var sim := SimulatedFloor.new(seed_val, 1, health, RunUpgrades.new(health), RunCurrency.new())
		assert_eq(sim.action_points(), CombatConfig.PLAYER_ACTION_POINTS)
		for _step in 60:
			var turn_before := sim.turns_taken()
			var ap_before := sim.action_points()
			var pos_before := sim._player.cell
			sim.step_action()
			var moved_dist := NoiseBus.manhattan_distance(pos_before, sim._player.cell)
			if ap_before == 2 and sim.action_points() == 1 and sim.turns_taken() == turn_before:
				saw_partial_ap = true
			if (
				ap_before == 2
				and moved_dist == CombatConfig.PLAYER_DASH_RANGE
				and sim.turns_taken() == turn_before + 1
			):
				saw_two_ap_dash = true
			if saw_partial_ap and saw_two_ap_dash:
				break
		if saw_partial_ap and saw_two_ap_dash:
			break
	assert_true(saw_partial_ap, "bot should take 1-AP actions leaving 1 AP before ending the turn")
	assert_true(saw_two_ap_dash, "bot should take 2-AP 5-tile dashes that spend both AP and end the turn")


func test_sim_applies_noise_and_closed_door_damping() -> void:
	var health := PlayerHealth.new()
	var sim := SimulatedFloor.new(42, 4, health, RunUpgrades.new(health), RunCurrency.new())
	var bus := sim.noise_bus()
	assert_not_null(bus.grid)
	assert_true(sim._attacks.noise_emitted.is_connected(bus.emit_noise))
	assert_true(sim._data.grid.door_broken.is_connected(sim._on_door_broken))
	var elite: Elite = null
	for enemy in sim.enemies:
		if enemy is Elite:
			elite = enemy as Elite
			break
	assert_not_null(elite, "floor 4 should spawn an elite")
	assert_false(elite.awake)

	# Build a local closed-door check directly on the sim's grid and NoiseBus.
	# Since delta.y == 0, every shortest Manhattan path crosses mid.
	var grid := bus.grid
	var origin := elite.cell + Vector2i.LEFT * 3
	if not grid.is_in_bounds(origin):
		origin = elite.cell + Vector2i.RIGHT * 3
	var step := Vector2i(signi(elite.cell.x - origin.x), 0)
	var mid := origin + step
	var prev_cell := grid.get_cell(mid)
	grid.set_cell(mid, GridMapData.Cell.DOOR_CLOSED)
	# Loudness 4 damped by 1 closed door (-2) becomes 2 < distance 3, so elite stays asleep.
	var damped := bus.emit_noise(origin, 4)
	assert_false(damped.has(elite), "closed door must damp noise in the sim")
	assert_false(elite.awake, "closed door must keep elite asleep")
	# Opening the door removes damping: loudness 4 >= distance 3 wakes the elite.
	grid.set_cell(mid, GridMapData.Cell.DOOR_OPEN)
	var undamped := bus.emit_noise(origin, 4)
	assert_true(undamped.has(elite), "opening the door lets noise reach the elite")
	assert_true(elite.awake, "opening the door wakes the elite in the sim")
	grid.set_cell(mid, prev_cell)


func test_report_lists_damage_by_enemy_and_hazard_and_repeats_with_difficulty() -> void:
	var options := BalanceSim.parse_options(["--seeds=3", "--difficulty=5", "--max-turns=150"])
	var report := BalanceSim.build_report(options, 3)
	assert_string_contains(report, "difficulty 5")
	assert_string_contains(report, "potions")
	assert_string_contains(report, "chests")
	for kind in SimulatedFloor.ENEMY_KINDS:
		assert_string_contains(report, String(kind))
	for kind in SimulatedFloor.HAZARD_KINDS:
		assert_string_contains(report, String(kind))
	assert_eq(BalanceSim.build_report(options, 3), report, "same seed and difficulty repeat identically")

	# Verify damage attribution sums to total damage_taken across a run.
	var totals: Array[Dictionary] = [BalanceSim.empty_totals(), BalanceSim.empty_totals()]
	BalanceSim.play_run(42, options, totals)
	for row in totals:
		var summed := 0
		for v: int in row["damage_by_enemy"].values():
			summed += v
		for v: int in row["damage_by_hazard"].values():
			summed += v
		assert_eq(summed, row["half_hearts"], "enemy + hazard damage must equal total half-hearts lost")


func test_buying_takes_the_first_affordable_picks_and_pays_for_them() -> void:
	var currency := RunCurrency.new()
	currency.total = 12
	var upgrades := RunUpgrades.new(PlayerHealth.new())
	var bought := BalanceSim.buy_first_affordable(upgrades, currency)
	assert_eq(bought, [&"keen_edge", &"keen_edge"] as Array[StringName], "4 + 7")
	assert_eq(upgrades.level(&"keen_edge"), 2)
	assert_eq(currency.total, 1)


## Totals for seed 1 on floor 1.
func _floor_one_row(max_turns: int) -> Dictionary:
	var options := BalanceSim.parse_options(["--max-turns=%d" % max_turns])
	var totals: Array[Dictionary] = [BalanceSim.empty_totals()]
	BalanceSim.play_run(1, options, totals)
	return totals[0]


func _describe(enemy: DamageableEntity) -> String:
	return "%s at %s" % [enemy.get_script().get_global_name(), enemy.cell]


func _find_line_starting(lines: PackedStringArray, prefix: String) -> int:
	for i in lines.size():
		if lines[i].begins_with(prefix):
			return i
	return -1


func test_spirit_upgrades_repeat_for_same_seed() -> void:
	var results := []
	for attempt in 2:
		var health := PlayerHealth.new()
		var upgrades := RunUpgrades.new(health)
		upgrades.apply_purchase([&"dash", &"run_and_gun"])
		var sim := SimulatedFloor.new(42, 1, health, upgrades, RunCurrency.new())
		results.append([sim.play(400), sim.turns_taken(), health.half_hearts])
	assert_eq(results[0], results[1])
