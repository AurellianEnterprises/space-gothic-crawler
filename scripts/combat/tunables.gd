class_name Tunables
extends RefCounted
## List of every balance number and where to edit it, with session-only live tuning.
##
## Values are read from the config classes each time, never copied permanently here. When a
## config class gets a new balance value, list its name below (a test fails until it is).

const LAST_FLOOR := 10

const PLAYER := "Player"
const ENEMIES := "Enemies"
const MINIBOSS := "Miniboss and boss"
const REWARDS := "Rewards"
const UPGRADES := "Upgrades"
const UTILITY := "Utility"
const HAZARDS := "Hazards"

const _QUERY_PARAM := "tune=1"

const _READ_ONLY_CONSTANTS: Array[StringName] = [
	&"HALF_HEARTS_PER_HEART",
	&"MAX_STREAK_DIFFICULTY",
	&"BOSS_FLOOR",
	&"CRATE_HP_IN_MELEE_HITS",
]

const _MIN_ONE_EXACT: Array[StringName] = [
	&"PLAYER_ACTION_POINTS",
	&"PLAYER_SHORT_MOVE_RANGE",
	&"PLAYER_DASH_RANGE",
	&"PLAYER_STARTING_MAX_HEARTS",
	&"PLAYER_STARTING_MAX_HALF_HEARTS",
	&"POTION_HEAL_HALF_HEARTS",
	&"MELEE_DAMAGE",
	&"RANGED_DAMAGE",
	&"CHARGED_SHOT_DAMAGE",
	&"RANGED_CONE_RANGE",
	&"CHARGED_CONE_RANGE",
	&"RANGED_UNIT_RANGE",
	&"DIAGONAL_SHOOTER_RANGE",
	&"GRENADIER_RANGE",
	&"BOSS_LANE_RANGE",
	&"BOSS_LANE_MIN_RANGE",
	&"DEFAULT_WARNING_TURNS",
	&"ACID_TURNS",
	&"HAZARD_ON_TURNS",
	&"SHOVE_DISTANCE",
	&"RUSH_JUMP_GAP",
	&"ENEMY_CRATE_DAMAGE_NUMERATOR",
]

## Group -> names in CombatConfig.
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
		&"CHARGED_SHOT_DAMAGE",
		&"RANGED_CONE_RANGE",
		&"RANGED_CONE_HALF_ANGLE_DEG",
		&"CHARGED_CONE_RANGE",
		&"CHARGED_CONE_HALF_ANGLE_DEG",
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
		&"ELITE_RANK2_FIRST_FLOOR",
		&"ELITE_RANK3_FIRST_FLOOR",
		&"ELITE_HP",
		&"ELITE_HP_PER_RANK",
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
		&"DEMON_PACK_BASE_COUNT",
		&"DEMON_PACK_FLOORS_PER_EXTRA",
		&"BASIC_DEMON_HP",
		&"NORMAL_DEMON_DAMAGE_HALF_HEARTS",
		&"BASIC_DEMON_BASE_COUNT",
		&"BASIC_DEMON_FLOORS_PER_EXTRA",
		&"HERD_MAX_EXTRA_STEPS",
		&"SWARM_UNIT_HP",
		&"SWARM_UNIT_DAMAGE_HALF_HEARTS",
		&"SWARM_MOVE_TILES",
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
		&"ENEMY_CRATE_DAMAGE_NUMERATOR",
	],
	MINIBOSS: [
		&"MINIBOSS_HP",
		&"ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS",
		&"MINIBOSS_MOVE_EVERY_N_TURNS",
		&"MINIBOSS_FIRST_FLOOR",
		&"MINIBOSS_VENT_EVERY_N_TURNS",
		&"WARDEN_VENT_HAZARD_TURNS",
		&"BOSS_HP",
		&"BOSS_FLOOR",
		&"BOSS_LANE_RANGE",
		&"BOSS_LANE_MIN_RANGE",
		&"BOSS_ARC_DAMAGE_HALF_HEARTS",
		&"BOSS_LANE_DAMAGE_HALF_HEARTS",
		&"BOSS_LANE_HAZARD_TURNS",
	],
	HAZARDS: [
		&"ACID_TURNS",
		&"HAZARD_OFF_TURNS",
		&"HAZARD_WARN_TURNS",
		&"HAZARD_ON_TURNS",
		&"HAZARD_DAMAGE_HALF_HEARTS",
		&"HAZARD_ENEMY_DAMAGE",
		&"CRATE_HP_IN_MELEE_HITS",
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
	&"CRATE_KILL_CURRENCY",
	&"ELITE_KILL_CURRENCY",
	&"ELITE_RANK2_KILL_CURRENCY",
	&"ELITE_RANK3_KILL_CURRENCY",
	&"MINIBOSS_KILL_CURRENCY",
	&"CURRENCY_MINIBOSS_BONUS",
	&"CURRENCY_MINIBOSS_BASE_CHANCE",
	&"CURRENCY_MINIBOSS_MILD_CHANCE",
	&"CURRENCY_MINIBOSS_SEVERE_CHANCE",
	&"CURRENCY_MINIBOSS_SEVERE_DEFICIT_RATIO",
	&"BOSS_KILL_CURRENCY",
]

const _UPGRADES: Array[StringName] = [
	&"COST_STEP_PER_PURCHASE",
	&"RESPEC_COST",
]

## Default values captured on first access, keyed by source string. Never written to disk.
static var _defaults: Dictionary[String, Variant] = {}
## Editable targets keyed by source string: {target_kind, config/id, field, type, step, min, max}.
static var _targets: Dictionary[String, Dictionary] = {}
## Optional query-string override for tests (e.g. "?tune=1"); null reads browser URL on web.
static var url_search_override: Variant = null


## True when a browser query string asks for the hidden playtest tuning UI (`?tune=1`).
static func requested(search: String) -> bool:
	return _QUERY_PARAM in search.trim_prefix("?").split("&")


## True when running in a web build opened with `?tune=1`.
static func is_url_requested() -> bool:
	if url_search_override != null:
		return requested(str(url_search_override))
	if not OS.has_feature("web"):
		return false
	var search: Variant = JavaScriptBridge.eval("window.location.search")
	return requested(str(search) if search != null else "")


## Rows of {group, name, value, source, editable, kind, tuned, default, edit_value}.
## `value` is a number, a bool, or an array holding one number per floor or per upgrade level.
static func entries() -> Array[Dictionary]:
	_ensure_defaults()
	var rows: Array[Dictionary] = []
	_add_config(rows, PLAYER, CombatConfig, _COMBAT[PLAYER])
	_add_config(rows, ENEMIES, CombatConfig, _COMBAT[ENEMIES])
	_add_counts(rows, "Demon packs", CombatConfig.demon_pack_count_for_floor)
	_add_counts(rows, "Legacy basic demons", CombatConfig.basic_demon_count_for_floor)
	_add_counts(rows, "Swarm groups", CombatConfig.swarm_group_count_for_floor)
	_add_counts(rows, "Legacy Ranged units", CombatConfig.ranged_count_for_floor)
	_add_counts(rows, "Legacy Grenadiers", CombatConfig.grenadier_count_for_floor)
	_add_counts(rows, "Legacy Rush packs", CombatConfig.rush_pack_count_for_floor)
	_add_config(rows, MINIBOSS, CombatConfig, _COMBAT[MINIBOSS])
	_add_config(rows, REWARDS, RewardConfig, _REWARDS)
	_add_config(rows, UPGRADES, UpgradeConfig, _UPGRADES)
	_add_picks(rows)
	_add_config(rows, UTILITY, CombatConfig, _COMBAT[UTILITY])
	_add_config(rows, HAZARDS, CombatConfig, _COMBAT[HAZARDS])
	return rows


## True while any editable balance value differs from its compiled default.
static func is_tuned() -> bool:
	_ensure_defaults()
	for source: String in _targets:
		if is_entry_tuned(source):
			return true
	return false


## True while `source` differs from its compiled default.
static func is_entry_tuned(source: String) -> bool:
	_ensure_defaults()
	if not _targets.has(source):
		return false
	return not _values_equal(current_value(source), _defaults[source])


## Returns the compiled default for an editable source, or null if unknown.
static func default_value(source: String) -> Variant:
	_ensure_defaults()
	return _defaults.get(source, null)


## Returns the live value for an editable source, or null if unknown.
static func current_value(source: String) -> Variant:
	_ensure_defaults()
	if not _targets.has(source):
		return null
	var target: Dictionary = _targets[source]
	if target["target_kind"] == "config":
		return _read_config_value(target["config"], target["field"])
	var def: UpgradeDef = UpgradeConfig.definitions[target["id"]]
	return def.get(target["field"])


## Updates one editable tunable in memory for this session. Returns true on success.
static func set_value(source: String, value: Variant) -> bool:
	_ensure_defaults()
	if not _targets.has(source):
		return false
	var target: Dictionary = _targets[source]
	var coerced: Variant = _coerce(target, value)
	if target["target_kind"] == "config":
		var config: Script = target["config"]
		var field: StringName = target["field"]
		config.set(field, coerced)
		if config == CombatConfig and field == &"PLAYER_STARTING_MAX_HEARTS":
			CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS = int(coerced) * CombatConfig.HALF_HEARTS_PER_HEART
	else:
		var def: UpgradeDef = UpgradeConfig.definitions[target["id"]]
		def.set(target["field"], coerced)
	return true


## Steps an editable tunable by `direction` (+1 or -1), or toggles a bool.
static func step_value(source: String, direction: int) -> bool:
	_ensure_defaults()
	if not _targets.has(source) or direction == 0:
		return false
	var target: Dictionary = _targets[source]
	var cur: Variant = current_value(source)
	match target["type"]:
		TYPE_BOOL:
			return set_value(source, not bool(cur))
		TYPE_INT:
			var step := int(target["step"])
			return set_value(source, int(cur) + step * signi(direction))
		TYPE_FLOAT:
			var step := float(target["step"])
			var next := snappedf(float(cur) + step * float(signi(direction)), 0.0001)
			return set_value(source, next)
	return false


## Resets one editable tunable back to its compiled default.
static func reset_value(source: String) -> bool:
	_ensure_defaults()
	if not _defaults.has(source):
		return false
	return set_value(source, _defaults[source])


## Resets every editable tunable back to its compiled default.
static func reset_all() -> void:
	_ensure_defaults()
	for source: String in _defaults:
		set_value(source, _defaults[source])


## Runs `callback` while all tunables temporarily hold their compiled defaults, then restores
## the active session values. Avoids copying state when untuned.
static func with_defaults(callback: Callable) -> Variant:
	if not is_tuned():
		return callback.call()
	var saved: Dictionary[String, Variant] = {}
	for source: String in _targets:
		saved[source] = current_value(source)
	reset_all()
	var result: Variant = callback.call()
	for source: String in saved:
		set_value(source, saved[source])
	return result


## Lists all balance constants and static variables on a config script (for tests).
static func config_values(config: Script) -> Dictionary[String, Variant]:
	var result: Dictionary[String, Variant] = {}
	var constants := config.get_script_constant_map()
	for constant: String in constants:
		var value: Variant = constants[constant]
		if typeof(value) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]:
			result[constant] = value
	for prop: Dictionary in config.get_property_list():
		var prop_name: String = prop["name"]
		if (prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		if prop_name.begins_with("_"):
			continue
		var value: Variant = config.get(prop_name)
		if typeof(value) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]:
			result[prop_name] = value
	return result


static func _ensure_defaults() -> void:
	if not _defaults.is_empty():
		return
	for group: String in _COMBAT:
		_register_config_targets(CombatConfig, _COMBAT[group])
	_register_config_targets(RewardConfig, _REWARDS)
	_register_config_targets(UpgradeConfig, _UPGRADES)
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		var base := "upgrade_config.gd: definitions[%s]." % def.id
		_register_upgrade_target(base + "base_cost", def.id, &"base_cost", def.base_cost, 0, 999)
		_register_upgrade_target(base + "amount", def.id, &"amount", def.amount, 0, 99)
		_register_upgrade_target(base + "max_level", def.id, &"max_level", def.max_level, 1, 10)


static func _register_config_targets(config: Script, names: Array) -> void:
	var constants := config.get_script_constant_map()
	var file := config.resource_path.get_file()
	for field: StringName in names:
		if field in _READ_ONLY_CONSTANTS or constants.has(field):
			continue
		var source := "%s: %s" % [file, field]
		var value: Variant = config.get(field)
		var value_type := typeof(value)
		_defaults[source] = value
		_targets[source] = {
			"target_kind": "config",
			"config": config,
			"field": field,
			"type": value_type,
			"step": _step_for(field, value_type),
			"min": _min_for(field, value_type),
			"max": _max_for(field, value_type),
		}


static func _register_upgrade_target(
	source: String, id: StringName, field: StringName, value: int, min_val: int, max_val: int
) -> void:
	_defaults[source] = value
	_targets[source] = {
		"target_kind": "upgrade",
		"id": id,
		"field": field,
		"type": TYPE_INT,
		"step": 1,
		"min": min_val,
		"max": max_val,
	}


static func _read_config_value(config: Script, field: StringName) -> Variant:
	var constants := config.get_script_constant_map()
	if constants.has(field):
		return constants[field]
	return config.get(field)


static func _add_config(
	rows: Array[Dictionary], group: String, config: Script, names: Array
) -> void:
	var file := config.resource_path.get_file()
	for field: StringName in names:
		var source := "%s: %s" % [file, field]
		var value: Variant = _read_config_value(config, field)
		_add(rows, group, String(field).capitalize(), value, source, value)


static func _add_counts(rows: Array[Dictionary], title: String, count_for_floor: Callable) -> void:
	var counts: Array[int] = []
	for floor_index in range(1, LAST_FLOOR + 1):
		counts.append(count_for_floor.call(floor_index))
	_add(
		rows, ENEMIES, "%s, floors 1-%d" % [title, LAST_FLOOR], counts,
		"combat_config.gd: %s()" % count_for_floor.get_method(), counts
	)


static func _add_picks(rows: Array[Dictionary]) -> void:
	# An empty run gives the real price of each level.
	var fresh := RunUpgrades.new(PlayerHealth.new())
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		var prices: Array[int] = []
		for pending in def.max_level:
			prices.append(fresh.cost_of_next(def.id, pending))
		var source := "upgrade_config.gd: definitions[%s]." % def.id
		_add(rows, UPGRADES, "%s, price per level" % def.name, prices, source + "base_cost", def.base_cost)
		_add(rows, UPGRADES, "%s, amount per level" % def.name, def.amount, source + "amount", def.amount)
		_add(rows, UPGRADES, "%s, levels" % def.name, def.max_level, source + "max_level", def.max_level)


static func _add(
	rows: Array[Dictionary],
	group: String,
	title: String,
	value: Variant,
	source: String,
	edit_value: Variant
) -> void:
	var editable := _targets.has(source)
	var kind := "readonly"
	if editable:
		match int(_targets[source]["type"]):
			TYPE_BOOL:
				kind = "bool"
			TYPE_FLOAT:
				kind = "float"
			_:
				kind = "int"
	rows.append({
		"group": group,
		"name": title,
		"value": value,
		"source": source,
		"editable": editable,
		"kind": kind,
		"tuned": is_entry_tuned(source) if editable else false,
		"default": _defaults.get(source, value),
		"edit_value": edit_value,
	})


static func _step_for(field: StringName, value_type: int) -> Variant:
	if value_type == TYPE_BOOL:
		return 1
	if field == &"CHARGED_CONE_HALF_ANGLE_DEG":
		return 1.25
	if value_type == TYPE_FLOAT:
		return 0.02 if String(field).begins_with("STREAK_") else 0.05
	if field == &"RANGED_CONE_HALF_ANGLE_DEG":
		return 5
	return 1


static func _min_for(field: StringName, value_type: int) -> Variant:
	if value_type == TYPE_FLOAT:
		return 0.0
	if field == &"HERD_MAX_EXTRA_STEPS":
		return -1
	var text := String(field)
	if (
		field in _MIN_ONE_EXACT
		or text.ends_with("_HP")
		or text.ends_with("_FIRST_FLOOR")
		or text.ends_with("_FLOORS_PER_EXTRA")
		or text.ends_with("_FLOORS_PER_EXTRA_GROUP")
		or text.ends_with("_DIVISOR")
		or text.ends_with("_SIZE")
		or text.ends_with("_MOVE_EVERY_N_TURNS")
		or text.ends_with("_TILES")
	):
		return 1
	return 0


static func _max_for(field: StringName, value_type: int) -> Variant:
	if field == &"CHARGED_CONE_HALF_ANGLE_DEG":
		return 180.0
	if value_type == TYPE_FLOAT:
		return 1.0
	if field == &"RANGED_CONE_HALF_ANGLE_DEG":
		return 180
	var text := String(field)
	if text.ends_with("_FIRST_FLOOR") or field == &"EARLY_SAFE_MAX_FLOOR":
		return LAST_FLOOR
	return 999


static func _coerce(target: Dictionary, value: Variant) -> Variant:
	match int(target["type"]):
		TYPE_BOOL:
			return bool(value)
		TYPE_FLOAT:
			return snappedf(clampf(float(value), float(target["min"]), float(target["max"])), 0.0001)
		_:
			return clampi(int(value), int(target["min"]), int(target["max"]))


static func _values_equal(a: Variant, b: Variant) -> bool:
	if typeof(a) == TYPE_FLOAT or typeof(b) == TYPE_FLOAT:
		return is_equal_approx(float(a), float(b))
	return a == b
