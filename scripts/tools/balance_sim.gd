extends SceneTree
## Simulated-run report for checking a balance change quickly. Run from the repo root:
##
##   godot_console --headless --path . -s scripts/tools/balance_sim.gd -- --seeds=50
##
## Options, all after the lone `--`:
##   --seeds=N        How many seeds to play (default 50).
##   --seed-start=N   First seed (default 1).
##   --max-turns=N    Give up on a floor after this many turns (default 400).
##   --difficulty=N   Streak difficulty 0..7 (default 0).
##   --upgrades=all   Between floors, buy the first affordable picks with the currency the
##                    knight earned (default none).
##
## Prints per-floor summary, enemy-damage and hazard-damage tables and writes the same text
## to build/balance_report.txt. The same options always give the same report.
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
	"difficulty": 0,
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
		elif key == "difficulty" and value.is_valid_int():
			var level := value.to_int()
			if level < 0 or level > CombatConfig.MAX_STREAK_DIFFICULTY:
				printerr("Invalid option: %s. Difficulty must be 0..%d." % [arg, CombatConfig.MAX_STREAK_DIFFICULTY])
				return {}
			options[key] = level
		elif (key != "upgrades" and key != "difficulty" and options.has(key) and value.is_valid_int()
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
	var difficulty: int = options.get("difficulty", 0)
	var lines := PackedStringArray([
		"Balance report: seeds %d to %d, difficulty %d, up to %d turns per floor, upgrades: %s" % [
			options["seed-start"], options["seed-start"] + seeds - 1, difficulty,
			options["max-turns"], "all" if options["upgrades"] else "none",
		],
		"The knight is a very simple bot that starts each floor at full health. Use these numbers",
		"as a rough guide for comparing before and after a change, not as a verdict.",
		"",
		"turns: average over cleared floors. gave up: ran out of turns. potions/chests: average",
		"used or opened per run. currency: average earned from kills and chests, also when the",
		"knight dies or gives up. buys: first affordable picks at starting prices.",
		"",
		"floor  enemies  turns  hearts lost  deaths  gave up  potions  chests  currency  buys",
	])
	for i in last_floor:
		var total := totals[i]
		var cleared: int = total["cleared"]
		var currency := float(total["currency"]) / seeds
		lines.append("%5d  %7.1f  %5s  %11.2f  %5.0f%%  %6.0f%%  %7.2f  %6.2f  %8.1f  %s" % [
			i + 1,
			float(total["enemies"]) / seeds,
			"%.1f" % (float(total["clear_turns"]) / cleared) if cleared > 0 else "-",
			float(total["half_hearts"]) / CombatConfig.HALF_HEARTS_PER_HEART / seeds,
			100.0 * total["died"] / seeds,
			100.0 * total["timed_out"] / seeds,
			float(total["potions_drunk"]) / seeds,
			float(total["chests_opened"]) / seeds,
			currency,
			_describe_purchase(floori(currency)),
		])
	lines.append("")
	lines.append("Damage by enemy type (avg half-hearts per run):")
	_append_damage_table(lines, totals, seeds, SimulatedFloor.ENEMY_KINDS, "damage_by_enemy")
	lines.append("")
	lines.append("Damage by hazard type (avg half-hearts per run):")
	_append_damage_table(lines, totals, seeds, SimulatedFloor.HAZARD_KINDS, "damage_by_hazard")
	return "\n".join(lines)


static func _append_damage_table(
	lines: PackedStringArray,
	totals: Array[Dictionary],
	seeds: int,
	kinds: Array[StringName],
	bucket_key: String
) -> void:
	var widths: Array[int] = []
	var header := PackedStringArray(["floor"])
	for kind in kinds:
		var label := String(kind)
		var width := maxi(label.length(), 4)
		widths.append(width)
		header.append(label.lpad(width))
	lines.append("  ".join(header))
	for i in totals.size():
		var bucket: Dictionary = totals[i][bucket_key]
		var cols := PackedStringArray(["%5d" % (i + 1)])
		for k in kinds.size():
			var avg := float(bucket.get(kinds[k], 0)) / seeds
			cols.append(("%.2f" % avg).lpad(widths[k]))
		lines.append("  ".join(cols))


## One floor's counters, summed over every seed.
static func empty_totals() -> Dictionary:
	var by_enemy: Dictionary[StringName, int] = {}
	for kind in SimulatedFloor.ENEMY_KINDS:
		by_enemy[kind] = 0
	var by_hazard: Dictionary[StringName, int] = {}
	for kind in SimulatedFloor.HAZARD_KINDS:
		by_hazard[kind] = 0
	return {
		"enemies": 0, "cleared": 0, "clear_turns": 0, "half_hearts": 0,
		"died": 0, "timed_out": 0, "currency": 0,
		"potions_drunk": 0, "chests_opened": 0,
		"damage_by_enemy": by_enemy, "damage_by_hazard": by_hazard,
	}


## Plays one seed through the floors, adding the results to totals.
static func play_run(
	run_seed: int, options: Dictionary[String, int], totals: Array[Dictionary]
) -> void:
	var currency := RunCurrency.new()
	var dash := DashAbility.new()
	var difficulty: int = options.get("difficulty", 0)
	var owned: Array[StringName] = []
	var has_potion := false
	for i in totals.size():
		# A new PlayerHealth per floor, because a dead knight can't be healed.
		var health := PlayerHealth.new()
		var upgrades := RunUpgrades.new(health)
		upgrades.apply_purchase(owned)

		var sim := SimulatedFloor.new(
			run_seed, i + 1, health, upgrades, currency, dash, difficulty, has_potion
		)
		var currency_before := currency.total
		var result := sim.play(options["max-turns"])
		has_potion = sim.has_potion if result != SimulatedFloor.Result.DIED else false
		var total := totals[i]
		total["enemies"] += sim.enemies.size()
		total["currency"] += currency.total - currency_before
		total["half_hearts"] += sim.damage_taken
		total["potions_drunk"] += sim.potions_drunk
		total["chests_opened"] += sim.chests_opened
		var enemy_totals: Dictionary = total["damage_by_enemy"]
		for kind: StringName in sim.damage_by_enemy:
			enemy_totals[kind] = int(enemy_totals.get(kind, 0)) + int(sim.damage_by_enemy[kind])
		var hazard_totals: Dictionary = total["damage_by_hazard"]
		for kind: StringName in sim.damage_by_hazard:
			hazard_totals[kind] = int(hazard_totals.get(kind, 0)) + int(sim.damage_by_hazard[kind])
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
