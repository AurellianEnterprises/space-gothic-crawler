class_name Tunables
extends RefCounted
## Read-only list of every balance number and where to edit it.
##
## Values are read from the config classes each time, never copied here. When a config class
## gets a new balance constant, list its name below (a test fails until it is).

const LAST_FLOOR := 10

const PLAYER := "Player"
const ENEMIES := "Enemies"
const MINIBOSS := "Miniboss and boss"
const REWARDS := "Rewards"
const UPGRADES := "Upgrades"
const UTILITY := "Utility"
const HAZARDS := "Hazards"

## Group -> constant names in CombatConfig.
const _COMBAT: Dictionary[String, Array] = {
	PLAYER: [
		&"PLAYER_ACTION_POINTS",
		&"PLAYER_SHORT_MOVE_RANGE",
		&"PLAYER_DASH_RANGE",
		&"PLAYER_STARTING_MAX_HEARTS",
		&"PLAYER_STARTING_MAX_HALF_HEARTS",
		&"HALF_HEARTS_PER_HEART",
		&"SANCTIFY_HEAL_RATIO",
		&"POTION_HEAL_HALF_HEARTS",
		&"DIRECTIONAL_DEFENSE_FRONTAL_DAMAGE_HALF_HEARTS",
		&"MELEE_DAMAGE",
		&"RANGED_DAMAGE_DIVISOR",
		&"RANGED_DAMAGE",
		&"RANGED_CONE_RANGE",
		&"RANGED_CONE_HALF_ANGLE_DEG",
		&"RANGED_NOISE_LOUDNESS",
		&"DOOR_TOGGLE_NOISE",
	],
	ENEMIES: [
		&"MAX_STREAK_DIFFICULTY",
		&"EARLY_SAFE_MAX_FLOOR",
		&"STREAK_EARLY_CHANCE_STEP",
		&"STREAK_EARLY_CHANCE_MAX",
		&"STREAK_EXTRA_RANGED_CHANCE_STEP",
		&"STREAK_EXTRA_RUSH_CHANCE_STEP",
		&"DOOR_BREAK_NOISE",
		&"CLOSED_DOOR_NOISE_REDUCTION",
		&"ELITE_FIRST_FLOOR",
		&"ELITE_HP",
		&"SLOW_SWIPE_FIRST_FLOOR",
		&"SLOW_SWIPE_HP",
		&"SLOW_SWIPE_RESISTANCE",
		&"SLOW_SWIPE_DAMAGE_HALF_HEARTS",
		&"SLOW_SWIPE_MOVE_EVERY_N_TURNS",
		&"RANGED_UNIT_NOISE_HEARING_BONUS",
		&"CARRIER_FIRST_FLOOR",
		&"CARRIER_HP",
		&"CARRIER_BURST_HALF_HEARTS",
		&"DEFAULT_WARNING_TURNS",
		&"BASIC_DEMON_HP",
		&"NORMAL_DEMON_DAMAGE_HALF_HEARTS",
		&"BASIC_DEMON_BASE_COUNT",
		&"BASIC_DEMON_FLOORS_PER_EXTRA",
		&"HERD_MAX_EXTRA_STEPS",
		&"SWARM_UNIT_HP",
		&"SWARM_UNIT_DAMAGE_HALF_HEARTS",
		&"SWARM_GROUP_SIZE",
		&"SWARM_FIRST_FLOOR",
		&"SWARM_BASE_GROUP_COUNT",
		&"SWARM_FLOORS_PER_EXTRA_GROUP",
		&"RANGED_UNIT_HP",
		&"RANGED_UNIT_DAMAGE_HALF_HEARTS",
		&"RANGED_UNIT_RANGE",
		&"RANGED_UNIT_MIN_DISTANCE",
		&"RANGED_FIRST_FLOOR",
		&"RANGED_FLOORS_PER_EXTRA",
		&"DIAGONAL_SHOOTER_HP",
		&"DIAGONAL_SHOOTER_DAMAGE_HALF_HEARTS",
		&"DIAGONAL_SHOOTER_RANGE",
		&"DIAGONAL_SHOOTER_FIRST_FLOOR",
		&"GRENADIER_HP",
		&"GRENADIER_DAMAGE_HALF_HEARTS",
		&"GRENADIER_RANGE",
		&"GRENADIER_MIN_DISTANCE",
		&"GRENADIER_COOLDOWN_TURNS",
		&"GRENADIER_FIRST_FLOOR",
		&"GRENADIER_FLOORS_PER_EXTRA",
		&"GRENADIER_VACUUM_PULL_RANGE",
		&"GRENADIER_ACID_RADIUS",
		&"GRENADIER_ACID_TILES",
		&"RUSH_CRAWLER_HP",
		&"RUSH_CRAWLER_DAMAGE_HALF_HEARTS",
		&"RUSH_JUMP_GAP",
		&"RUSH_PACK_SIZE",
		&"RUSH_FIRST_FLOOR",
	],
	MINIBOSS: [
		&"MINIBOSS_HP",
		&"ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS",
		&"MINIBOSS_MOVE_EVERY_N_TURNS",
		&"MINIBOSS_FIRST_FLOOR",
		&"BOSS_HP",
		&"BOSS_FLOOR",
		&"BOSS_LANE_RANGE",
		&"BOSS_LANE_MIN_RANGE",
		&"BOSS_ARC_DAMAGE_HALF_HEARTS",
		&"BOSS_LANE_DAMAGE_HALF_HEARTS",
	],
	HAZARDS: [
		&"ACID_TURNS",
		&"HAZARD_OFF_TURNS",
		&"HAZARD_WARN_TURNS",
		&"HAZARD_ON_TURNS",
		&"HAZARD_DAMAGE_HALF_HEARTS",
		&"HAZARD_ENEMY_DAMAGE",
	],
	UTILITY: [
		&"SHOVE_DISTANCE",
		&"SHOVE_COOLDOWN_TURNS",
		&"SHOVE_CANCELS_WARNING",
		&"DASH_COOLDOWN_TURNS",
	],
}

const _REWARDS: Array[StringName] = [
	&"NORMAL_KILL_CURRENCY",
	&"CHEST_KILL_CURRENCY",
	&"ELITE_KILL_CURRENCY",
	&"MINIBOSS_KILL_CURRENCY",
	&"CURRENCY_MINIBOSS_BONUS",
	&"CURRENCY_MINIBOSS_BASE_CHANCE",
	&"CURRENCY_MINIBOSS_MILD_CHANCE",
	&"CURRENCY_MINIBOSS_SEVERE_CHANCE",
	&"CURRENCY_MINIBOSS_SEVERE_DEFICIT_RATIO",
	&"BOSS_KILL_CURRENCY",
]


## Rows of {group, name, value, source}, with each group's rows together. `value` is a number,
## a bool, or an array holding one number per floor or per upgrade level.
static func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	_add_constants(rows, PLAYER, CombatConfig, _COMBAT[PLAYER])
	_add_constants(rows, ENEMIES, CombatConfig, _COMBAT[ENEMIES])
	_add_counts(rows, "Basic demons", CombatConfig.basic_demon_count_for_floor)
	_add_counts(rows, "Swarm groups", CombatConfig.swarm_group_count_for_floor)
	_add_counts(rows, "Ranged units", CombatConfig.ranged_count_for_floor)
	_add_counts(rows, "Grenadiers", CombatConfig.grenadier_count_for_floor)
	_add_counts(rows, "Rush packs", CombatConfig.rush_pack_count_for_floor)
	_add_constants(rows, MINIBOSS, CombatConfig, _COMBAT[MINIBOSS])
	_add_constants(rows, REWARDS, RewardConfig, _REWARDS)
	_add_constants(rows, UPGRADES, UpgradeConfig, [&"COST_STEP_PER_PURCHASE"])
	_add_picks(rows)
	_add_constants(rows, UTILITY, CombatConfig, _COMBAT[UTILITY])
	_add_constants(rows, HAZARDS, CombatConfig, _COMBAT[HAZARDS])
	return rows


static func _add_constants(
	rows: Array[Dictionary], group: String, config: Script, names: Array
) -> void:
	var constants := config.get_script_constant_map()
	for constant: StringName in names:
		_add(
			rows, group, String(constant).capitalize(), constants[constant],
			"%s: %s" % [config.resource_path.get_file(), constant]
		)


static func _add_counts(rows: Array[Dictionary], title: String, count_for_floor: Callable) -> void:
	var counts: Array[int] = []
	for floor_index in range(1, LAST_FLOOR + 1):
		counts.append(count_for_floor.call(floor_index))
	_add(
		rows, ENEMIES, "%s, floors 1-%d" % [title, LAST_FLOOR], counts,
		"combat_config.gd: %s()" % count_for_floor.get_method()
	)


static func _add_picks(rows: Array[Dictionary]) -> void:
	# An empty run gives the real price of each level.
	var fresh := RunUpgrades.new(PlayerHealth.new())
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		var prices: Array[int] = []
		for pending in def.max_level:
			prices.append(fresh.cost_of_next(def.id, pending))
		var source := "upgrade_config.gd: definitions[%s]." % def.id
		_add(rows, UPGRADES, "%s, price per level" % def.name, prices, source + "base_cost")
		_add(rows, UPGRADES, "%s, amount per level" % def.name, def.amount, source + "amount")
		_add(rows, UPGRADES, "%s, levels" % def.name, def.max_level, source + "max_level")


static func _add(
	rows: Array[Dictionary], group: String, title: String, value: Variant, source: String
) -> void:
	rows.append({"group": group, "name": title, "value": value, "source": source})
