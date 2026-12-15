class_name RunSnapshot
extends RefCounted
## Captures and restores a run's long-lived state at the start of a floor as JSON-safe data.
##
## Terrain and floor spawns are never stored; restore rebuilds them deterministically from
## (run_seed, floor_index). Bad or incompatible data is rejected before mutating Main.

const FORMAT_VERSION := 1
const _MAX_JSON_SAFE_INT := 9007199254740992.0
const _VALID_UTILITIES: Array[StringName] = [&"shove", &"dash"]


## Returns a plain JSON-safe Dictionary describing the active run in `main`.
static func capture(main: Node) -> Dictionary:
	if main == null:
		return {}

	var sanctified: Array = []
	for depth: int in main.sanctification.sanctified_floors():
		sanctified.append(depth)

	var upgrades_dict: Dictionary = {}
	var owned: Dictionary[StringName, int] = main.upgrades.owned_levels()
	var upgrade_names: Array[String] = []
	for id: StringName in owned:
		if owned[id] > 0:
			upgrade_names.append(String(id))
	upgrade_names.sort()
	for name: String in upgrade_names:
		upgrades_dict[name] = owned[StringName(name)]

	var utility_id := "shove"
	var utility_cooldown := 0
	if main.utility != null:
		utility_cooldown = main.utility.cooldown_remaining
		if main.utility.ability != null:
			utility_id = String(main.utility.ability.id)

	return {
		"format_version": FORMAT_VERSION,
		"run_seed": int(main.run_seed),
		"floor_index": int(main.floor_index),
		"turn": main.turns.get_turn(),
		"health": {
			"current": main.health.half_hearts,
			"max": main.health.max_half_hearts,
			"directional_defense": main.health.directional_defense,
		},
		"currency": main.currency.total,
		"sanctified_floors": sanctified,
		"upgrades": upgrades_dict,
		"utility": {
			"id": utility_id,
			"cooldown": utility_cooldown,
		},
		"boss_defeated": bool(main.is_boss_defeated),
		"run_won": bool(main.is_run_won),
	}


## Validates `data` without touching any scene. Returns OK or ERR_INVALID_DATA.
static func validate(data: Variant) -> Error:
	return _parse(data)["error"]


## Validates `data` and restores `main` to the start of the saved floor.
## Returns OK on success, or an error without modifying `main`.
static func restore(main: Node, data: Variant) -> Error:
	if main == null or not main.has_method(&"apply_run_snapshot"):
		return ERR_INVALID_PARAMETER
	var parsed := _parse(data)
	if parsed["error"] != OK:
		return parsed["error"]
	main.call(&"apply_run_snapshot", parsed["state"])
	return OK


static func _parse(data: Variant) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return _fail()
	var dict: Dictionary = data

	for key: String in [
		"format_version",
		"run_seed",
		"floor_index",
		"turn",
		"health",
		"currency",
		"sanctified_floors",
		"upgrades",
		"utility",
		"boss_defeated",
		"run_won",
	]:
		if not dict.has(key):
			return _fail()

	if not _is_int(dict["format_version"]) or int(dict["format_version"]) != FORMAT_VERSION:
		return _fail()
	if not _is_int(dict["run_seed"]):
		return _fail()
	if not _is_int(dict["floor_index"]):
		return _fail()
	var floor_index := int(dict["floor_index"])
	if floor_index < 1 or floor_index > CombatConfig.BOSS_FLOOR:
		return _fail()

	if not _is_int(dict["turn"]):
		return _fail()
	var turn := int(dict["turn"])
	if turn < 0:
		return _fail()

	if typeof(dict["health"]) != TYPE_DICTIONARY:
		return _fail()
	var health_dict: Dictionary = dict["health"]
	if (
		not health_dict.has("current")
		or not health_dict.has("max")
		or not health_dict.has("directional_defense")
	):
		return _fail()
	if not _is_int(health_dict["max"]) or not _is_int(health_dict["current"]):
		return _fail()
	if typeof(health_dict["directional_defense"]) != TYPE_BOOL:
		return _fail()
	var health_max := int(health_dict["max"])
	var health_current := int(health_dict["current"])
	if (
		health_max < CombatConfig.HALF_HEARTS_PER_HEART
		or health_max % CombatConfig.HALF_HEARTS_PER_HEART != 0
		or health_current < 0
		or health_current > health_max
	):
		return _fail()

	if not _is_int(dict["currency"]):
		return _fail()
	var currency_total := int(dict["currency"])
	if currency_total < 0:
		return _fail()

	if typeof(dict["sanctified_floors"]) != TYPE_ARRAY:
		return _fail()
	var sanctified_floors: Array[int] = []
	var seen_floors: Dictionary[int, bool] = {}
	for entry: Variant in dict["sanctified_floors"]:
		if not _is_int(entry):
			return _fail()
		var depth := int(entry)
		if depth < 1 or depth > CombatConfig.BOSS_FLOOR or seen_floors.has(depth):
			return _fail()
		seen_floors[depth] = true
		sanctified_floors.append(depth)
	sanctified_floors.sort()

	if typeof(dict["upgrades"]) != TYPE_DICTIONARY:
		return _fail()
	var upgrades_levels: Dictionary[StringName, int] = {}
	var raw_upgrades: Dictionary = dict["upgrades"]
	for raw_key: Variant in raw_upgrades:
		if typeof(raw_key) != TYPE_STRING and typeof(raw_key) != TYPE_STRING_NAME:
			return _fail()
		var id := StringName(raw_key)
		var def: UpgradeDef = UpgradeConfig.definitions.get(id)
		if def == null:
			return _fail()
		var raw_level: Variant = raw_upgrades[raw_key]
		if not _is_int(raw_level):
			return _fail()
		var lvl := int(raw_level)
		if lvl < 0 or lvl > def.max_level:
			return _fail()
		if lvl > 0:
			upgrades_levels[id] = lvl

	if typeof(dict["utility"]) != TYPE_DICTIONARY:
		return _fail()
	var utility_dict: Dictionary = dict["utility"]
	if not utility_dict.has("id") or not utility_dict.has("cooldown"):
		return _fail()
	var raw_utility_id: Variant = utility_dict["id"]
	if typeof(raw_utility_id) != TYPE_STRING and typeof(raw_utility_id) != TYPE_STRING_NAME:
		return _fail()
	var utility_id := StringName(raw_utility_id)
	if not _VALID_UTILITIES.has(utility_id):
		return _fail()
	if not _is_int(utility_dict["cooldown"]):
		return _fail()
	var utility_cooldown := int(utility_dict["cooldown"])
	if utility_cooldown < 0:
		return _fail()

	if typeof(dict["boss_defeated"]) != TYPE_BOOL or typeof(dict["run_won"]) != TYPE_BOOL:
		return _fail()

	return {
		"error": OK,
		"state": {
			"run_seed": int(dict["run_seed"]),
			"floor_index": floor_index,
			"turn": turn,
			"health_current": health_current,
			"health_max": health_max,
			"directional_defense": bool(health_dict["directional_defense"]),
			"currency": currency_total,
			"sanctified_floors": sanctified_floors,
			"upgrades": upgrades_levels,
			"utility_id": utility_id,
			"utility_cooldown": utility_cooldown,
			"boss_defeated": bool(dict["boss_defeated"]),
			"run_won": bool(dict["run_won"]),
		},
	}


static func _is_int(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		var number: float = value
		return is_finite(number) and floor(number) == number and absf(number) <= _MAX_JSON_SAFE_INT
	return false


static func _fail() -> Dictionary:
	return {"error": ERR_INVALID_DATA}
