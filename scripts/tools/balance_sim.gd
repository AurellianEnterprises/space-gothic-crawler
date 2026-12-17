extends SceneTree
## Simulated-run report for checking a balance change quickly. Run from the repo root:
##
##   godot --headless --path . -s scripts/tools/balance_sim.gd -- --seeds=50
##
## Options, all after the lone `--`:
##   --seeds=N        How many seeds to play (default 50).
##   --seed-start=N   First seed (default 1).
##   --max-turns=N    Give up on a floor after this many turns (default 400).
##   --upgrades=all   Between floors, buy the first affordable picks with the currency the
##                    knight earned (default none).
##
## Prints one row per floor and writes the same text to build/balance_report.txt. The same
## options always give the same report.
##
## The knight is a very simple bot (see simulated_floor.gd), so the numbers are only a rough
## guide: compare a report from before a change with one from after it. They are not a verdict
## on whether the game is too hard. Every floor starts at full health, even after a death, so
## each row measures its own floor instead of the damage left over from earlier ones.

const REPORT_PATH := "res://build/balance_report.txt"

const DEFAULTS: Dictionary[String, int] = {
	"seeds": 50,
	"seed-start": 1,
	"max-turns": 400,
	"upgrades": 0,
}


func _initialize() -> void:
	var options := parse_options(OS.get_cmdline_user_args())
	if options.is_empty():
		quit(1)
		return
	var report := build_report(options)
	print(report)
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(REPORT_PATH.get_base_dir())
	)
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file == null:
		printerr("Can't write %s: %s" % [REPORT_PATH, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	file.store_string(report + "\n")
	file.close()
	quit()


## Returns every option with its value, or an empty dictionary if an argument is invalid.
static func parse_options(args: PackedStringArray) -> Dictionary[String, int]:
	var options := DEFAULTS.duplicate()
	for arg in args:
		var key := arg.trim_prefix("--").get_slice("=", 0)
		var value := arg.get_slice("=", 1) if arg.contains("=") else ""
		if key == "upgrades" and value in ["all", "none"]:
			options[key] = 1 if value == "all" else 0
		elif (key != "upgrades" and options.has(key) and value.is_valid_int()
				and (key == "seed-start" or value.to_int() > 0)):
			options[key] = value.to_int()
		else:
			printerr("Invalid option: %s. The options are listed in balance_sim.gd." % arg)
			return {}
	return options


## Plays every seed on floors 1 to last_floor and returns the report text.
static func build_report(
	options: Dictionary[String, int], last_floor: int = Tunables.LAST_FLOOR
) -> String:
	var totals: Array[Dictionary] = []
	for i in last_floor:
		totals.append(empty_totals())
	for i in options["seeds"]:
		play_run(options["seed-start"] + i, options, totals)

	var seeds: int = options["seeds"]
	var lines := PackedStringArray([
		"Balance report: seeds %d to %d, up to %d turns per floor, upgrades: %s" % [
			options["seed-start"], options["seed-start"] + seeds - 1, options["max-turns"],
			"all" if options["upgrades"] else "none",
		],
		"The knight is a very simple bot that starts each floor at full health. Use these numbers",
		"as a rough guide for comparing before and after a change, not as a verdict.",
		"",
		"turns: average over cleared floors. gave up: ran out of turns. currency: average earned",
		"from kills, also when the knight dies or gives up. buys: first affordable picks for that",
		"currency at the starting prices.",
		"",
		"floor  enemies  turns  hearts lost  deaths  gave up  currency  buys",
	])
	for i in last_floor:
		var total := totals[i]
		var cleared: int = total["cleared"]
		var currency := float(total["currency"]) / seeds
		lines.append("%5d  %7.1f  %5s  %11.2f  %5.0f%%  %6.0f%%  %8.1f  %s" % [
			i + 1,
			float(total["enemies"]) / seeds,
			"%.1f" % (float(total["clear_turns"]) / cleared) if cleared > 0 else "-",
			float(total["half_hearts"]) / CombatConfig.HALF_HEARTS_PER_HEART / seeds,
			100.0 * total["died"] / seeds,
			100.0 * total["timed_out"] / seeds,
			currency,
			_describe_purchase(floori(currency)),
		])
	return "\n".join(lines)


## One floor's counters, summed over every seed.
static func empty_totals() -> Dictionary:
	return {
		"enemies": 0, "cleared": 0, "clear_turns": 0, "half_hearts": 0,
		"died": 0, "timed_out": 0, "currency": 0,
	}


## Plays one seed through the floors, adding the results to totals.
static func play_run(
	run_seed: int, options: Dictionary[String, int], totals: Array[Dictionary]
) -> void:
	var currency := RunCurrency.new()
	var dash := DashAbility.new()
	var owned: Array[StringName] = []
	for i in totals.size():
		# A new PlayerHealth per floor, because a dead knight can't be healed.
		var health := PlayerHealth.new()
		var upgrades := RunUpgrades.new(health)
		upgrades.apply_purchase(owned)

		var sim := SimulatedFloor.new(run_seed, i + 1, health, upgrades, currency, dash)
		var currency_before := currency.total
		var result := sim.play(options["max-turns"])
		var total := totals[i]
		total["enemies"] += sim.enemies.size()
		total["currency"] += currency.total - currency_before
		total["half_hearts"] += health.max_half_hearts - health.half_hearts
		match result:
			SimulatedFloor.Result.CLEARED:
				total["cleared"] += 1
				total["clear_turns"] += sim.turns_taken()
			SimulatedFloor.Result.DIED:
				total["died"] += 1
			SimulatedFloor.Result.TIMED_OUT:
				total["timed_out"] += 1

		if options["upgrades"]:
			owned.append_array(buy_first_affordable(upgrades, currency))


## Buys picks in UpgradeConfig order until nothing more is affordable. Returns what it bought.
static func buy_first_affordable(
	upgrades: RunUpgrades, currency: RunCurrency
) -> Array[StringName]:
	var table := UpgradeTable.new(upgrades)
	table.unlock()
	var added := true
	while added:
		added = false
		for row in table.rows():
			if row["can_add"] and table.total_cost() + row["next_cost"] <= currency.total:
				added = table.add(row["id"])
				break
	var basket := table.basket()
	table.confirm(currency)
	return basket


static func _describe_purchase(amount: int) -> String:
	var currency := RunCurrency.new()
	currency.total = amount
	var upgrades := RunUpgrades.new(PlayerHealth.new())
	buy_first_affordable(upgrades, currency)
	var names := PackedStringArray()
	var levels := upgrades.owned_levels()
	for id in levels:
		names.append("%s x%d" % [UpgradeConfig.definitions[id].name, levels[id]])
	return ", ".join(names) if not names.is_empty() else "-"
