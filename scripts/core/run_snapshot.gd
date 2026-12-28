class_name RunSnapshot
extends RefCounted
## Captures and restores a run between turns as JSON-safe data.
##
## Terrain and initial spawns are never stored; restore rebuilds them deterministically from
## (run_seed, floor_index). Bad or incompatible data is rejected before mutating Main.

const FORMAT_VERSION := 2
const _MAX_JSON_SAFE_INT := 9007199254740992.0
const _VALID_UTILITIES: Array[StringName] = [&"shove", &"dash", &"freeze", &"lunge"]
## Skill tree picks added after `skill_layout` started being saved. Older saves lack them,
## so they load at their default slot instead of failing validation.
const PICKS_ADDED_AFTER_LAYOUT: Array[StringName] = [&"freeze", &"charged_shot", &"mobile_charge", &"lunge"]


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
	# Owned utilities in purchase order, so the cycle and back button survive save/load.
	var utility_order: Array = []
	for id: StringName in main.utility_cycle.order:
		utility_order.append(String(id))

	var groups := {}
	var enemies := []
	for enemy: DamageableEntity in main.enemies:
		if not enemy.is_alive():
			continue
		var row: Dictionary = enemy.call(&"to_dict")
		if enemy.frozen_turns > 0:
			row.frozen_turns = enemy.frozen_turns
		row.tier = main._enemy_tiers[enemy]
		if main.sanctification.is_sanctified(main.floor_index) and main._is_normal(enemy):
			continue
		row.group = enemy.assign_group_id(groups) if enemy is SwarmUnit else -1
		enemies.append(row)

	var pools := []
	var boss_hazards := []
	for hazard: Hazard in main.hazard_field.hazards:
		if hazard is AcidPool:
			var tile := hazard.cells[0]
			var entry := {"cell": [tile.x, tile.y], "remaining": hazard.remaining}
			if main.hazard_field.was_step_hit(hazard, tile):
				entry["step_hit"] = true
			pools.append(entry)
		elif hazard is BossHazard:
			var cells := []
			for tile in hazard.cells:
				cells.append([tile.x, tile.y])
			var entry := {
				"kind": BossHazard.kind_name(hazard.kind),
				"cells": cells,
				"remaining": hazard.remaining,
			}
			var step_hit: Variant = main.hazard_field.step_hit_cell(hazard)
			if step_hit is Vector2i:
				entry["step_hit"] = [step_hit.x, step_hit.y]
			boss_hazards.append(entry)

	var doors := _capture_doors(main.floor_data.grid)
	var chests := []
	for chest: TreasureChest in main.chests:
		chests.append(chest.to_dict())
	var potions := []
	for potion: HealingPotion in main.potions:
		potions.append([potion.cell.x, potion.cell.y])

	# Cycling hazards are rebuilt from the seed; only their place in the cycle is stored, in order.
	var electric_phases := []
	var fire_vent_phases := []
	var breach_phases := []
	var spike_cells := []
	var switch_state := {}
	var sawblade_state := {}
	for hazard: Hazard in main.hazard_field.hazards:
		if hazard is ElectricFloor:
			electric_phases.append(hazard.tick())
		elif hazard is FireVent:
			fire_vent_phases.append(hazard.tick())
		elif hazard is VacuumBreach:
			breach_phases.append(hazard.tick())
		elif hazard is SpikeTrap:
			spike_cells.append([hazard.cells[0].x, hazard.cells[0].y])
		elif hazard is SwitchHazard:
			switch_state = {"active": hazard.active, "tick": hazard.tick()}
		elif hazard is MovingHazard:
			sawblade_state = {"index": hazard.index, "direction": hazard.direction}

	var snapshot := {
		"cell": [main.player.cell.x, main.player.cell.y],
		"facing": main.player.facing,
		"table_state": main.upgrade_table.state,
		"respec_used": main.upgrade_table.respec_used,
		"miniboss_defeated": main.is_miniboss_defeated,
		"currency_reward_granted": main.currency_reward_granted,
		"currency_chance": main.floor_currency_chance,
		"enemies": enemies,
		"doors": doors,
		"chests": chests,
		"potions": potions,
		"has_potion": bool(main.has_potion),
		"electric_phases": electric_phases,
		"fire_vent_phases": fire_vent_phases,
		"breach_phases": breach_phases,
		"spike_cells": spike_cells,
		"with_cover": not main.floor_data.grid.cover.is_empty() or not main.floor_data.grid.broken_crates.is_empty(),
		"room_mix": main.floor_data.room_mix,
		"demon_packs": main.floor_data.demon_packs,
		"swarm_rooms": main.floor_data.swarm_rooms,
		"format_version": FORMAT_VERSION,
		"run_seed": int(main.run_seed),
		"floor_index": int(main.floor_index),
		"difficulty": int(main.streak_difficulty),
		"turn": main.turns.get_turn(),
		"pinned": main.turns.pinned,
		"action_points": main.turns.action_points,
		"attacked_this_turn": main.turns.attacked_this_turn,
		"dash_cooldown": main.turns.dash.cooldown,
		"dash_used": main.turns.dash.used_this_turn,
		"health": {
			"current": main.health.half_hearts,
			"max": main.health.max_half_hearts,
			"directional_defense": main.health.directional_defense,
		},
		"currency": main.currency.total,
		"sanctified_floors": sanctified,
		"upgrades": upgrades_dict,
		"skill_layout": _layout_to_dict(SkillLayout.current()),
		"utility": {
			"id": utility_id,
			"cooldown": utility_cooldown,
			"used_this_turn": main.utility != null and main.utility.used_this_turn(),
			"order": utility_order,
		},
		"boss_defeated": bool(main.is_boss_defeated),
		"run_won": bool(main.is_run_won),
		"damage_taken": int(main.damage_taken),
		"enemies_killed": int(main.enemies_killed),
		"play_time_seconds": _json_number(float(main.play_time_seconds)),
	}
	if main.offer_resolved:
		snapshot.offer_resolved = true
		snapshot.offer_accepted = main.offer_accepted
	elif main._offering_boss != null:
		snapshot.offer_pending = true
	if not pools.is_empty():
		snapshot.acid_pools = pools
	if not boss_hazards.is_empty():
		snapshot.boss_hazards = boss_hazards
	if not switch_state.is_empty():
		snapshot.switch_hazard = switch_state
	if not sawblade_state.is_empty():
		snapshot.sawblade = sawblade_state
	if main.floor_data.secret_room.has_area():
		var chest_cell: Vector2i = main.floor_data.secret_chest
		var potion_cell: Vector2i = main.floor_data.secret_potion
		snapshot.secret_room = [[chest_cell.x, chest_cell.y], [potion_cell.x, potion_cell.y]]
	var crate_hp := _capture_crate_hp(main.floor_data.grid)
	if not crate_hp.is_empty():
		snapshot.crate_hp = crate_hp
	var broken_crates := _capture_broken_crates(main.floor_data.grid)
	if not broken_crates.is_empty():
		snapshot.broken_crates = broken_crates
	var sealed_doors := _capture_sealed_doors(main.floor_data.grid)
	if not sealed_doors.is_empty():
		snapshot.sealed_doors = sealed_doors
	var pending_minibosses := _capture_pending_minibosses(main)
	if not pending_minibosses.is_empty():
		snapshot.pending_minibosses = pending_minibosses
	var locked_minibosses := _capture_locked_minibosses(main)
	if not locked_minibosses.is_empty():
		snapshot.locked_minibosses = locked_minibosses
	return snapshot


## Pick id -> [x, y], with ids sorted so the same layout always saves the same text.
static func _layout_to_dict(layout: Dictionary[StringName, Vector2i]) -> Dictionary:
	var names: Array[String] = []
	for id: StringName in layout:
		names.append(String(id))
	names.sort()
	var result: Dictionary = {}
	for name: String in names:
		var at: Vector2i = layout[StringName(name)]
		result[name] = [at.x, at.y]
	return result


## The reverse of _layout_to_dict. Returns an empty (invalid) layout for malformed data.
static func _layout_from_dict(raw: Variant) -> Dictionary[StringName, Vector2i]:
	var result: Dictionary[StringName, Vector2i] = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return result
	var raw_dict: Dictionary = raw
	for raw_key: Variant in raw_dict:
		var value: Variant = raw_dict[raw_key]
		if typeof(raw_key) != TYPE_STRING and typeof(raw_key) != TYPE_STRING_NAME:
			return {}
		if typeof(value) != TYPE_ARRAY or value.size() != 2:
			return {}
		if not _is_int(value[0]) or not _is_int(value[1]):
			return {}
		result[StringName(raw_key)] = Vector2i(int(value[0]), int(value[1]))
	return result


## Reads a saved utility purchase order: Shove first, then each owned Freeze/Lunge exactly once.
## Returns an empty array for malformed data or a mismatch with the owned upgrades.
static func _parse_utility_order(raw: Variant, owned: Dictionary) -> Array[StringName]:
	var result: Array[StringName] = []
	if typeof(raw) != TYPE_ARRAY:
		return result
	for entry: Variant in raw:
		if typeof(entry) != TYPE_STRING and typeof(entry) != TYPE_STRING_NAME:
			return []
		var id := StringName(entry)
		if result.has(id) or (id != UtilityCycle.SHOVE and not UtilityCycle.PURCHASABLE.has(id)):
			return []
		result.append(id)
	if result.is_empty() or result[0] != UtilityCycle.SHOVE:
		return []
	for id: StringName in UtilityCycle.PURCHASABLE:
		if result.has(id) != owned.has(id):
			return []
	return result


## Validates `data` without touching any scene. Returns OK or ERR_INVALID_DATA.
static func validate(data: Variant) -> Error:
	return _parse(data)["error"]


## Validates `data` and restores `main` at the saved turn.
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
	return Tunables.with_defaults(_parse_with_defaults.bind(data))


static func _parse_with_defaults(data: Variant) -> Dictionary:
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

	if not _is_int(dict["format_version"]) or int(dict["format_version"]) not in [1, FORMAT_VERSION]:
		return _fail()
	if not _is_int(dict["run_seed"]):
		return _fail()
	if not _is_int(dict["floor_index"]):
		return _fail()
	var floor_index := int(dict["floor_index"])
	if floor_index < 1 or floor_index > CombatConfig.BOSS_FLOOR:
		return _fail()

	var difficulty := 0
	if dict.has("difficulty"):
		if not _is_int(dict["difficulty"]):
			return _fail()
		difficulty = int(dict["difficulty"])
		if difficulty < 0 or difficulty > CombatConfig.MAX_STREAK_DIFFICULTY:
			return _fail()

	var currency_chance := RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE
	if dict.has("currency_chance"):
		var raw_chance: Variant = dict["currency_chance"]
		if (
			(typeof(raw_chance) != TYPE_FLOAT and typeof(raw_chance) != TYPE_INT)
			or not is_finite(float(raw_chance))
		):
			return _fail()
		currency_chance = float(raw_chance)
		if currency_chance < 0.0 or currency_chance > 1.0:
			return _fail()

	if not _is_int(dict["turn"]):
		return _fail()
	var points: Variant = dict.get("action_points", CombatConfig.PLAYER_ACTION_POINTS)
	var pinned: Variant = dict.get("pinned", false)
	if typeof(pinned) != TYPE_BOOL or (pinned and points != 1):
		return _fail()
	if not _is_int(points) or points < 1 or points > CombatConfig.PLAYER_ACTION_POINTS:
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

	# Saves from before the skill tree shuffle have no layout: they keep the default one.
	var skill_layout: Dictionary[StringName, Vector2i] = {}
	if dict.has("skill_layout"):
		skill_layout = _layout_from_dict(dict["skill_layout"])
		# Picks added after layouts were first saved take their default slot in older saves.
		# An owned pick missing from the layout still fails validation below.
		for id: StringName in PICKS_ADDED_AFTER_LAYOUT:
			if not skill_layout.has(id) and not upgrades_levels.has(id):
				skill_layout[id] = UpgradeConfig.definitions[id].tree_position
		if not SkillLayout.is_valid(skill_layout):
			return _fail()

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
	var has_freeze := upgrades_levels.has(&"freeze")
	var has_lunge := upgrades_levels.has(&"lunge")
	if utility_id == &"freeze" and not has_freeze:
		return _fail()
	if utility_id == &"lunge" and not has_lunge:
		return _fail()
	# Shove stays selectable after Freeze or Lunge is bought, so it may be equipped alongside them.
	if utility_id == &"dash" and (has_freeze or has_lunge):
		return _fail()
	var utility_order := UtilityCycle.legacy_order(upgrades_levels)
	if utility_dict.has("order"):
		utility_order = _parse_utility_order(utility_dict["order"], upgrades_levels)
		if utility_order.is_empty():
			return _fail()
	if not _is_int(utility_dict["cooldown"]):
		return _fail()
	var utility_cooldown := int(utility_dict["cooldown"])
	var used: Variant = utility_dict.get("used_this_turn", false)
	if typeof(used) != TYPE_BOOL or utility_cooldown < 0:
		return _fail()

	# Older runs stored the forward hop in the utility slot.
	var legacy_dash := utility_id == &"dash"
	var spirit_fields := ["dash_cooldown", "dash_used", "attacked_this_turn"]
	if not dict.has_all(spirit_fields):
		for key in spirit_fields:
			if dict.has(key):
				return _fail()
		if upgrades_levels.has(&"run_and_gun"):
			return _fail()
	elif legacy_dash:
		return _fail()
	var cooldown: Variant = dict.get("dash_cooldown", utility_cooldown if legacy_dash else 0)
	var dash_used: Variant = dict.get("dash_used", false)
	var attacked: Variant = dict.get("attacked_this_turn", false)
	if not _is_int(cooldown) or cooldown < 0 or cooldown > CombatConfig.DASH_COOLDOWN_TURNS:
		return _fail()
	if typeof(dash_used) != TYPE_BOOL or typeof(attacked) != TYPE_BOOL:
		return _fail()
	if (legacy_dash or cooldown > 0) and not upgrades_levels.has(&"dash"):
		return _fail()
	if dash_used and (points != 1 or used or not upgrades_levels.has(&"dash")
			or cooldown != CombatConfig.DASH_COOLDOWN_TURNS):
		return _fail()
	if attacked and (points != 1 or dash_used or used or not upgrades_levels.has(&"run_and_gun")):
		return _fail()
	if legacy_dash:
		utility_id = &"shove"
		utility_cooldown = 0
		used = false

	if typeof(dict["boss_defeated"]) != TYPE_BOOL or typeof(dict["run_won"]) != TYPE_BOOL:
		return _fail()

	var damage_taken := 0
	if dict.has("damage_taken"):
		if not _is_int(dict["damage_taken"]) or int(dict["damage_taken"]) < 0:
			return _fail()
		damage_taken = int(dict["damage_taken"])

	var enemies_killed := 0
	if dict.has("enemies_killed"):
		if not _is_int(dict["enemies_killed"]) or int(dict["enemies_killed"]) < 0:
			return _fail()
		enemies_killed = int(dict["enemies_killed"])

	var play_time_seconds := 0.0
	if dict.has("play_time_seconds"):
		var raw_time: Variant = dict["play_time_seconds"]
		if (
			(typeof(raw_time) != TYPE_FLOAT and typeof(raw_time) != TYPE_INT)
			or not is_finite(float(raw_time))
		):
			return _fail()
		play_time_seconds = float(raw_time)
		if play_time_seconds < 0.0:
			return _fail()

	var has_potion := false
	if dict.has("has_potion"):
		if typeof(dict["has_potion"]) != TYPE_BOOL:
			return _fail()
		has_potion = bool(dict["has_potion"])

	var state := {
		"run_seed": int(dict["run_seed"]),
		"floor_index": floor_index,
		"difficulty": difficulty,
		"currency_chance": currency_chance,
		"turn": turn,
		"pinned": pinned,
		"action_points": int(points),
		"attacked_this_turn": attacked,
		"dash_cooldown": int(cooldown),
		"dash_used": dash_used,
		"utility_used": used,
		"health_current": health_current,
		"health_max": health_max,
		"directional_defense": bool(health_dict["directional_defense"]),
		"currency": currency_total,
		"sanctified_floors": sanctified_floors,
		"upgrades": upgrades_levels,
		"skill_layout": skill_layout,
		"utility_id": utility_id,
		"utility_order": utility_order,
		"utility_cooldown": utility_cooldown,
		"boss_defeated": bool(dict["boss_defeated"]),
		"run_won": bool(dict["run_won"]),
		"damage_taken": damage_taken,
		"enemies_killed": enemies_killed,
		"play_time_seconds": play_time_seconds,
		"has_potion": has_potion,
	}
	# Legacy optional field from hold-to-charge saves: validate its type and treat as no held charge.
	if not dict.get("charging", false) is bool:
		return _fail()
	for key in ["offer_accepted", "offer_resolved", "offer_pending"]:
		if not dict.get(key, false) is bool:
			return _fail()
		state[key] = dict.get(key, false)
	if state.offer_accepted and not state.offer_resolved:
		return _fail()
	if state.offer_pending and (state.offer_resolved or state.boss_defeated):
		return _fail()
	if (state.offer_pending or state.offer_resolved) and (
		floor_index != CombatConfig.BOSS_FLOOR or not dict.has("enemies")
	):
		return _fail()
	var floor_fields := ["cell", "facing", "table_state", "miniboss_defeated", "enemies"]
	if int(dict.format_version) == 1:
		if dict.has("acid_pools") or dict.has("boss_hazards"):
			return _fail()
		# Preserve the floor-start contract without accepting a mislabelled mid-floor save.
		for field in floor_fields + ["doors", "sealed_doors", "pending_minibosses", "locked_minibosses", "electric_phases", "fire_vent_phases", "breach_phases", "spike_cells", "chests", "potions", "crate_hp", "broken_crates"]:
			if dict.has(field):
				return _fail()
		state.run_won = false
		return {"error": OK, "state": state}
	if not dict.has_all(floor_fields):
		return _fail()
	if not _pose_valid(dict) or not dict.enemies is Array or not dict.miniboss_defeated is bool:
		return _fail()
	if not _is_int(dict.table_state) or not UpgradeTable.State.values().has(int(dict.table_state)):
		return _fail()
	if dict.miniboss_defeated != (int(dict.table_state) != UpgradeTable.State.LOCKED):
		return _fail()
	var respec_used: Variant = dict.get("respec_used", false)
	if not respec_used is bool or (respec_used and not dict.miniboss_defeated):
		return _fail()
	if dict.run_won and not (dict.boss_defeated or state.offer_accepted):
		return _fail()
	if dict.boss_defeated and floor_index != CombatConfig.BOSS_FLOOR:
		return _fail()

	# Validate occupancy against a detached floor, including the original altar blocker and door states.
	var seed_value := int(dict.run_seed)
	# Pre-cover snapshots must regenerate the original spawn and hazard candidates.
	var with_cover: Variant = dict.get("with_cover", false)
	if not with_cover is bool:
		return _fail()
	# Saves from before #229 must regenerate their floor with the original room sizes.
	var room_mix: Variant = dict.get("room_mix", false)
	if not room_mix is bool:
		return _fail()
	# Replay the successful private roll without consulting the knight's current health.
	var terrain := FloorGenerator.generate(
		seed_value, floor_index, with_cover, currency_chance, room_mix,
		1.0 if dict.has("secret_room") else 0.0
	)
	if dict.has("secret_room"):
		var loot: Variant = dict.secret_room
		if not loot is Array or loot.size() != 2 or not _pair(loot[0]) or not _pair(loot[1]):
			return _fail()
		terrain.secret_chest = Vector2i(loot[0][0], loot[0][1])
		terrain.secret_potion = Vector2i(loot[1][0], loot[1][1])
		if terrain.secret_chest == terrain.secret_potion:
			return _fail()
		for tile in [terrain.secret_chest, terrain.secret_potion]:
			if not terrain.secret_room.has_point(tile) or terrain.grid.get_cell(tile) != GridMapData.Cell.FLOOR:
				return _fail()
	if not dict.get("demon_packs", false) is bool:
		return _fail()
	terrain.demon_packs = dict.get("demon_packs", false)
	if not dict.get("swarm_rooms", false) is bool:
		return _fail()
	terrain.swarm_rooms = dict.get("swarm_rooms", false)
	var paid: Variant = dict.get("currency_reward_granted", false)
	if not paid is bool or (paid and not terrain.currency_room.has_area()):
		return _fail()
	if dict.has("doors"):
		if not _apply_doors(dict.doors, terrain.grid):
			return _fail()
	else:
		# Legacy pre-door v2 autosaves expect every generated doorway to be open.
		_open_all_doors(terrain.grid)
	var initial := EnemySpawner.initial_roster(terrain, seed_value, floor_index,
			PlayerState.new(terrain.start_cell), TelegraphBoard.new(), difficulty)
	var demo := DemonstrationDemon.place(terrain, seed_value, floor_index, initial)
	var occupied := HazardPlacer.floor_start_occupied(initial, demo, terrain.demon_packs)
	var electric := HazardPlacer.place(terrain, seed_value, floor_index, occupied)
	if dict.has("electric_phases"):
		if not _apply_electric_phases(dict.electric_phases, electric):
			return _fail()
	var vents := HazardPlacer.place_fire_vents(terrain, seed_value, floor_index, occupied, electric)
	if dict.has("fire_vent_phases"):
		if not _apply_fire_vent_phases(dict.fire_vent_phases, vents):
			return _fail()
	var breaches := HazardPlacer.place_breaches(terrain, seed_value, floor_index, occupied, electric, vents)
	if dict.has("breach_phases"):
		var phases: Variant = dict.breach_phases
		if not phases is Array or phases.size() != breaches.size():
			return _fail()
		for i in breaches.size():
			var tick: Variant = phases[i]
			if not _is_int(tick) or int(tick) < 0 or int(tick) >= breaches[i].period():
				return _fail()
			breaches[i] = VacuumBreach.new(breaches[i].cells[0], int(tick))
	# Older saves keep their current floor spike-free, even after another save.
	var spikes: Array[SpikeTrap] = []
	var saved_spikes: Variant = dict.get("spike_cells", [])
	if not saved_spikes is Array:
		return _fail()
	if not saved_spikes.is_empty():
		spikes = HazardPlacer.place_spikes(
			terrain, seed_value, floor_index, occupied, electric, vents, breaches
		)
		if saved_spikes.size() != spikes.size():
			return _fail()
		for i in spikes.size():
			var coords: Variant = saved_spikes[i]
			if not _pair(coords) or Vector2i(coords[0], coords[1]) != spikes[i].cells[0]:
				return _fail()
	# Legacy v2 saves from before placement keep the floor-start phases.
	if not _apply_crates(dict, terrain.grid):
		return _fail()
	var encounters := _parse_miniboss_encounters(dict, terrain, floor_index, paid)
	if not encounters.ok:
		return _fail()
	if not _apply_sealed_doors(dict, floor_index, state, terrain, encounters.miniboss_doors):
		return _fail()
	var sanctified := seen_floors.has(floor_index)
	if demo != null and sanctified:
		demo.sanctify(terrain.grid)
	var cell := Vector2i(dict.cell[0], dict.cell[1])
	if not terrain.grid.is_walkable(cell) or not _valid_roster(dict, terrain, cell, sanctified, difficulty, encounters):
		return _fail()

	var pools: Variant = dict.get("acid_pools", [])
	if not pools is Array:
		return _fail()
	var seen_pools: Dictionary[Vector2i, bool] = {}
	for pool: Variant in pools:
		if not pool is Dictionary or not _pair(pool.get("cell")):
			return _fail()
		if not _is_int(pool.get("remaining")) or pool.remaining < 1 or pool.remaining > CombatConfig.ACID_TURNS:
			return _fail()
		if typeof(pool.get("step_hit", false)) != TYPE_BOOL:
			return _fail()
		if (
			not CombatConfig.can_spawn_carrier(floor_index, difficulty)
			and CombatConfig.grenadier_count_for_floor(floor_index) <= 0
		):
			return _fail()
		var pool_cell := Vector2i(pool.cell[0], pool.cell[1])
		if seen_pools.has(pool_cell) or terrain.grid.get_cell(pool_cell) == GridMapData.Cell.WALL:
			return _fail()
		seen_pools[pool_cell] = true
	var boss_hazards: Variant = dict.get("boss_hazards", [])
	if not _valid_boss_hazards(boss_hazards, terrain.grid, floor_index):
		return _fail()
	var chests: Variant = dict.get("chests", [])
	if not _valid_chests(chests, terrain, demo, electric, vents, breaches, spikes):
		return _fail()
	var potions: Variant = dict.get("potions", [])
	if not _valid_potions(potions, terrain, demo, electric, vents, breaches, spikes, chests):
		return _fail()
	# The reward chest persists after opening, so exactly one of chest and guard must exist.
	if terrain.secret_room.has_area():
		var guarded: bool = (
			encounters.pending_kinds.has("secret")
			or encounters.spawning_kinds.has("secret")
		)
		for actor: Dictionary in dict.enemies:
			if actor.kind == "secret_miniboss":
				guarded = true
		var rewarded := false
		for entry: Dictionary in chests:
			if Vector2i(entry.cell[0], entry.cell[1]) == terrain.secret_chest:
				rewarded = true
		if guarded == rewarded:
			return _fail()
		if guarded:
			for pair: Array in potions:
				if Vector2i(pair[0], pair[1]) == terrain.secret_potion:
					return _fail()
	# Saves from before switch hazards keep their current floor without one.
	var machinery: SwitchHazard = null
	if dict.has("switch_hazard"):
		var saved: Variant = dict.switch_hazard
		if not saved is Dictionary or not saved.get("active") is bool or not _is_int(saved.get("tick")):
			return _fail()
		var switch_occupied := occupied.duplicate()
		for row: Dictionary in chests:
			var tile := Vector2i(row.cell[0], row.cell[1])
			if tile != terrain.secret_chest:
				switch_occupied.append(tile)
		var others: Array[Hazard] = []
		others.append_array(electric)
		others.append_array(vents)
		others.append_array(breaches)
		others.append_array(spikes)
		machinery = HazardPlacer.place_switch(terrain, seed_value, floor_index, switch_occupied, others)
		var tick := int(saved.tick)
		if machinery == null or tick < 0 or tick >= machinery.period() or (not saved.active and tick != 0):
			return _fail()
		machinery.restore(saved.active, tick)
	# Saves from before sawblades keep their current floor without one.
	var blade: MovingHazard = null
	if dict.has("sawblade"):
		var saved_blade: Variant = dict.sawblade
		if not saved_blade is Dictionary:
			return _fail()
		var index: Variant = saved_blade.get("index")
		var direction: Variant = saved_blade.get("direction")
		if not _is_int(index) or not _is_int(direction) or not int(direction) in [-1, 1]:
			return _fail()
		var blade_occupied := occupied.duplicate()
		for row: Dictionary in chests:
			var tile := Vector2i(row.cell[0], row.cell[1])
			if tile != terrain.secret_chest:
				blade_occupied.append(tile)
		# Block what a fresh floor had at placement time, even if an older save dropped it.
		var placed: Array[Hazard] = []
		placed.append_array(electric)
		placed.append_array(vents)
		placed.append_array(breaches)
		placed.append_array(HazardPlacer.place_spikes(
			terrain, seed_value, floor_index, occupied, electric, vents, breaches
		))
		var seeded_switch := HazardPlacer.place_switch(
			terrain, seed_value, floor_index, blade_occupied, placed
		)
		if seeded_switch != null:
			placed.append(seeded_switch)
		blade = HazardPlacer.place_sawblade(terrain, seed_value, floor_index, blade_occupied, placed)
		if blade == null or int(index) < 0 or int(index) >= blade.track.size():
			return _fail()
		blade.restore(int(index), int(direction))
	state.merge({
		"sawblade": blade,
		"switch_hazard": machinery,
		"acid_pools": pools.duplicate(true),
		"boss_hazards": boss_hazards.duplicate(true),
		"chests": chests.duplicate(true),
		"potions": potions.duplicate(true),
		"floor": terrain,
		"demo": demo,
		"electric_floors": electric,
		"fire_vents": vents,
		"breaches": breaches,
		"spikes": spikes,
		"cell": cell,
		"facing": int(dict.facing),
		"table_state": int(dict.table_state),
		"respec_used": respec_used,
		"miniboss_defeated": dict.miniboss_defeated,
		"currency_reward_granted": paid,
		"pending_minibosses": encounters.pending,
		"locked_minibosses": encounters.locked,
		"enemies": dict.enemies.duplicate(true),
	})
	return {"error": OK, "state": state}


static func _is_int(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		var number: float = value
		return is_finite(number) and floor(number) == number and absf(number) <= _MAX_JSON_SAFE_INT
	return false


static func _json_number(value: float) -> Variant:
	if is_finite(value) and floor(value) == value and absf(value) <= _MAX_JSON_SAFE_INT:
		return int(value)
	return value


static func _fail() -> Dictionary:
	return {"error": ERR_INVALID_DATA}


static func _pair(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _is_int(value[0]) and _is_int(value[1]) \
			and absf(value[0]) <= 2147483647 and absf(value[1]) <= 2147483647


static func _pose_valid(row: Dictionary) -> bool:
	return _pair(row.get("cell")) and _is_int(row.get("facing")) \
			and Facing.Dir.values().has(int(row.facing))


static func _valid_roster(
	data: Dictionary,
	terrain: FloorData,
	player: Vector2i,
	sanctified: bool,
	difficulty: int = 0,
	encounters: Dictionary = {}
) -> bool:
	var grid := terrain.grid
	var occupied := {player: true}
	var max_hp := {
		"demon": CombatConfig.BASIC_DEMON_HP, "swarm": CombatConfig.SWARM_UNIT_HP,
		"rush": CombatConfig.RUSH_CRAWLER_HP, "carrier": CombatConfig.CARRIER_HP,
		"ranged": CombatConfig.RANGED_UNIT_HP, "grenadier": CombatConfig.GRENADIER_HP,
		"miniboss": CombatConfig.MINIBOSS_HP, "diagonal": CombatConfig.DIAGONAL_SHOOTER_HP,
		"currency_miniboss": CombatConfig.MINIBOSS_HP,
		"secret_miniboss": CombatConfig.MINIBOSS_HP,
		"boss": CombatConfig.BOSS_HP, "elite": CombatConfig.ELITE_HP,
		"slow_swipe": CombatConfig.SLOW_SWIPE_HP,
	}
	var elites := 0
	var swipers := 0
	var carriers := 0
	var secret_guards := 0
	var currency_guards := 0
	var wardens := 0
	var bosses := 0
	for row: Variant in data.enemies:
		if not row is Dictionary or not _pose_valid(row) or not row.get("awake") is bool:
			return false
		if not row.get("interrupted", false) is bool:
			return false
		if not row.get("kind") is String or not max_hp.has(row.kind):
			return false
		var frozen: Variant = row.get("frozen_turns", 0)
		if not _is_int(frozen) or frozen < 0 or frozen > FreezeAbility.DURATION:
			return false
		if frozen > 0 and row.kind in ["boss", "miniboss", "currency_miniboss", "secret_miniboss"]:
			return false
		var hp_limit: int = max_hp[row.kind]
		if row.kind == "elite":
			# Optional for saves from before #251; missing means rank 1.
			var rank: Variant = row.get("rank", 1)
			if not _is_int(rank) or int(rank) < 1 or int(rank) > Elite.MAX_RANK:
				return false
			hp_limit = CombatConfig.elite_hp_for_rank(int(rank))
		if not _is_int(row.get("hp")) or row.hp < 1 or row.hp > hp_limit:
			return false
		if not _is_int(row.get("tier")) or not _is_int(row.get("group")):
			return false
		if row.kind == "swarm" and row.group < 0:
			return false
		if row.kind != "swarm" and row.group != -1:
			return false
		var cell := Vector2i(row.cell[0], row.cell[1])
		if occupied.has(cell) or not grid.is_walkable(cell):
			return false
		occupied[cell] = true
		var tier := RewardConfig.Tier.NORMAL
		if row.kind in ["miniboss", "currency_miniboss", "secret_miniboss"]:
			if row.kind == "secret_miniboss":
				secret_guards += 1
				if secret_guards > 1 or not terrain.secret_room.has_point(cell):
					return false
			elif row.kind == "currency_miniboss":
				currency_guards += 1
				if currency_guards > 1 or data.get("currency_reward_granted", false) \
						or not terrain.currency_room.has_point(cell):
					return false
			else:
				wardens += 1
			tier = RewardConfig.Tier.MINIBOSS
			if not _is_int(row.get("next_move_turn")) or row.next_move_turn < 0:
				return false
			if row.has("next_vent_turn"):
				if row.kind != "miniboss" or not _is_int(row.next_vent_turn) or int(row.next_vent_turn) < 0:
					return false
			if row.has("vent_warning"):
				if not row.vent_warning is bool:
					return false
				if row.vent_warning and (
					row.kind != "miniboss"
					or not row.get("warning") is Dictionary
					or row.warning.is_empty()
				):
					return false
		elif row.kind == "boss":
			if row.awake and (data.get("offer_pending", false) or data.get("offer_accepted", false)):
				return false
			bosses += 1
			tier = RewardConfig.Tier.BOSS
		elif row.kind == "elite":
			elites += 1
			tier = RewardConfig.Tier.ELITE
			if sanctified or elites > 1 or not CombatConfig.can_spawn_elite(int(data.floor_index), difficulty):
				return false
			var target: Variant = row.get("investigate")
			if not target is Array or not row.get("patrolling", false) is bool:
				return false
			if row.get("patrolling", false) and target.is_empty():
				return false
			if not target.is_empty():
				if not row.awake or not _pair(target) or not grid.is_in_bounds(Vector2i(target[0], target[1])):
					return false
		elif sanctified:
			return false
		if row.kind == "slow_swipe":
			swipers += 1
			if swipers > 1 or int(data.floor_index) < CombatConfig.SLOW_SWIPE_FIRST_FLOOR:
				return false
			if not _is_int(row.get("next_move_turn")) or row.next_move_turn < 0:
				return false
		if row.kind == "carrier":
			carriers += 1
			if carriers > 1 or not CombatConfig.can_spawn_carrier(int(data.floor_index), difficulty):
				return false
			if not _is_int(row.get("next_move_turn")) or row.next_move_turn < 0:
				return false
		if row.kind == "rush" and not _valid_rush_state(row, grid, cell):
			return false
		if row.kind in ["ranged", "diagonal"] and not _valid_investigation(row, grid):
			return false
		if row.kind == "diagonal" and int(data.floor_index) < CombatConfig.DIAGONAL_SHOOTER_FIRST_FLOOR:
			return false
		if row.kind == "grenadier":
			if int(data.floor_index) < CombatConfig.GRENADIER_FIRST_FLOOR or not _valid_grenadier_state(row, grid):
				return false
		if row.tier != tier or not _valid_warning(row, grid, int(data.turn)):
			return false
	var pending_kinds: Dictionary = encounters.get("pending_kinds", {})
	var spawning_kinds: Dictionary = encounters.get("spawning_kinds", {})
	var locked_kinds: Dictionary = encounters.get("locked_kinds", {})
	# Pending or mid-telegraph encounters cannot simultaneously have a living copy in `enemies`.
	if (pending_kinds.has("warden") or spawning_kinds.has("warden")) and wardens > 0:
		return false
	if (pending_kinds.has("currency") or spawning_kinds.has("currency")) and currency_guards > 0:
		return false
	if (pending_kinds.has("secret") or spawning_kinds.has("secret")) and secret_guards > 0:
		return false
	# Locked encounters that finished telegraphing must have their living miniboss in `enemies`.
	if locked_kinds.has("warden") and not spawning_kinds.has("warden") and wardens == 0:
		return false
	if locked_kinds.has("currency") and not spawning_kinds.has("currency") and currency_guards == 0:
		return false
	if locked_kinds.has("secret") and not spawning_kinds.has("secret") and secret_guards == 0:
		return false
	var total_wardens := wardens + int(pending_kinds.has("warden") or spawning_kinds.has("warden"))
	var boss_alive: bool = data.floor_index == CombatConfig.BOSS_FLOOR and not data.boss_defeated
	return total_wardens == int(not data.miniboss_defeated) and bosses == int(boss_alive)


static func _valid_boss_hazards(raw: Variant, grid: GridMapData, floor_index: int) -> bool:
	if not raw is Array:
		return false
	for entry: Variant in raw:
		if not entry is Dictionary or not entry.get("kind") is String:
			return false
		var kind_int := BossHazard.kind_from_name(String(entry.kind))
		if kind_int < 0:
			return false
		var kind := kind_int as BossHazard.Kind
		if kind == BossHazard.Kind.BOSS_LANE and floor_index != CombatConfig.BOSS_FLOOR:
			return false
		var max_turns := BossHazard.default_turns(kind)
		if not _is_int(entry.get("remaining")) or int(entry.remaining) < 1 or int(entry.remaining) > max_turns:
			return false
		var cells: Variant = entry.get("cells")
		if not cells is Array or cells.is_empty():
			return false
		var seen: Dictionary[Vector2i, bool] = {}
		for pair: Variant in cells:
			if not _pair(pair):
				return false
			var tile := Vector2i(int(pair[0]), int(pair[1]))
			if seen.has(tile) or grid.get_cell(tile) == GridMapData.Cell.WALL:
				return false
			seen[tile] = true
		if entry.has("step_hit"):
			if not _pair(entry.step_hit):
				return false
			var hit_cell := Vector2i(int(entry.step_hit[0]), int(entry.step_hit[1]))
			if not seen.has(hit_cell):
				return false
	return true


static func _valid_warning(row: Dictionary, grid: GridMapData, turn: int) -> bool:
	if not row.get("warning") is Dictionary:
		return false
	var warning: Dictionary = row.warning
	if warning.is_empty():
		return true
	if not row.awake or row.kind in ["demon", "swarm", "rush", "slow_swipe"]:
		return false
	if not _pair(warning.get("origin")) or warning.origin != row.cell:
		return false
	if not _is_int(warning.get("damage")) or warning.damage <= 0:
		return false
	if not _is_int(warning.get("due")) or warning.due <= turn:
		return false
	if not warning.get("cells") is Array or warning.cells.is_empty():
		return false
	for pair: Variant in warning.cells:
		if not _pair(pair) or not grid.is_in_bounds(Vector2i(pair[0], pair[1])):
			return false
	return true


static func _valid_chests(
	raw: Variant,
	terrain: FloorData,
	demo: DemonstrationDemon,
	electric: Array[ElectricFloor],
	vents: Array[FireVent],
	breaches: Array[VacuumBreach],
	spikes: Array[SpikeTrap]
) -> bool:
	if not raw is Array:
		return false
	var forbidden: Dictionary[Vector2i, bool] = {
		terrain.start_cell: true,
		terrain.elevator_cell: true,
	}
	if terrain.altar_room.has_area():
		forbidden[terrain.altar_room.get_center()] = true
	if terrain.upgrade_table_room.has_area():
		forbidden[terrain.upgrade_table_room.get_center()] = true
	if demo != null:
		forbidden[demo.cell] = true
	for strip in electric:
		for tile in strip.cells:
			forbidden[tile] = true
	for vent in vents:
		for tile in vent.cells:
			forbidden[tile] = true
	for spike in spikes:
		forbidden[spike.cells[0]] = true
	for breach in breaches:
		for tile in breach.cells:
			forbidden[tile] = true
	var seen: Dictionary[Vector2i, bool] = {}
	for entry: Variant in raw:
		if not entry is Dictionary or not _pair(entry.get("cell")) or not entry.get("opened") is bool:
			return false
		var tile := Vector2i(entry.cell[0], entry.cell[1])
		if seen.has(tile) or forbidden.has(tile):
			return false
		if terrain.grid.get_cell(tile) != GridMapData.Cell.FLOOR:
			return false
		seen[tile] = true
	return true


static func _valid_potions(
	raw: Variant,
	terrain: FloorData,
	demo: DemonstrationDemon,
	electric: Array[ElectricFloor],
	vents: Array[FireVent],
	breaches: Array[VacuumBreach],
	spikes: Array[SpikeTrap],
	chests: Array
) -> bool:
	if not raw is Array:
		return false
	var forbidden: Dictionary[Vector2i, bool] = {
		terrain.start_cell: true,
		terrain.elevator_cell: true,
	}
	if terrain.altar_room.has_area():
		forbidden[terrain.altar_room.get_center()] = true
	if terrain.upgrade_table_room.has_area():
		forbidden[terrain.upgrade_table_room.get_center()] = true
	if demo != null:
		forbidden[demo.cell] = true
	for strip in electric:
		for tile in strip.cells:
			forbidden[tile] = true
	for vent in vents:
		for tile in vent.cells:
			forbidden[tile] = true
	for spike in spikes:
		forbidden[spike.cells[0]] = true
	for breach in breaches:
		for tile in breach.cells:
			forbidden[tile] = true
	for entry: Dictionary in chests:
		forbidden[Vector2i(entry.cell[0], entry.cell[1])] = true
	var seen: Dictionary[Vector2i, bool] = {}
	for entry: Variant in raw:
		if not _pair(entry):
			return false
		var tile := Vector2i(entry[0], entry[1])
		if seen.has(tile) or forbidden.has(tile):
			return false
		if terrain.grid.get_cell(tile) != GridMapData.Cell.FLOOR:
			return false
		seen[tile] = true
	return true


## Replaces each placed strip with one at the saved tick. One tick per strip, in placement order.
static func _apply_electric_phases(raw: Variant, strips: Array[ElectricFloor]) -> bool:
	if not raw is Array or raw.size() != strips.size():
		return false
	for index in strips.size():
		var tick: Variant = raw[index]
		if not _is_int(tick) or int(tick) < 0 or int(tick) >= strips[index].period():
			return false
	for index in strips.size():
		strips[index] = ElectricFloor.new(strips[index].cells, int(raw[index]))
	return true


## Replaces each placed fire vent with one at the saved tick. One tick per vent, in placement order.
static func _apply_fire_vent_phases(raw: Variant, vents: Array[FireVent]) -> bool:
	if not raw is Array or raw.size() != vents.size():
		return false
	for index in vents.size():
		var tick: Variant = raw[index]
		if not _is_int(tick) or int(tick) < 0 or int(tick) >= vents[index].period():
			return false
	for index in vents.size():
		vents[index] = FireVent.new(vents[index].cells[0], int(raw[index]))
	return true


static func _capture_crate_hp(grid: GridMapData) -> Array:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in grid.crate_hp:
		cells.append(cell)
	cells.sort()
	var result: Array = []
	for cell: Vector2i in cells:
		result.append({"cell": [cell.x, cell.y], "hp": grid.crate_hp[cell]})
	return result


static func _capture_broken_crates(grid: GridMapData) -> Array:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in grid.broken_crates:
		cells.append(cell)
	cells.sort()
	var result: Array = []
	for cell: Vector2i in cells:
		result.append([cell.x, cell.y])
	return result


static func _apply_crates(dict: Dictionary, grid: GridMapData) -> bool:
	var max_hp := CombatConfig.crate_max_half_points()
	var damaged: Dictionary[Vector2i, int] = {}
	var raw_hp: Variant = dict.get("crate_hp", [])
	if not raw_hp is Array:
		return false
	for entry: Variant in raw_hp:
		if not entry is Dictionary or not _pair(entry.get("cell")) or not _is_int(entry.get("hp")):
			return false
		var hp := int(entry.hp)
		if hp < 1 or hp >= max_hp:
			return false
		var cell := Vector2i(entry.cell[0], entry.cell[1])
		if not grid.cover.has(cell) or grid.cover[cell] != GridMapData.Cover.CRATE:
			return false
		if damaged.has(cell):
			return false
		damaged[cell] = hp
	var broken: Dictionary[Vector2i, bool] = {}
	var raw_broken: Variant = dict.get("broken_crates", [])
	if not raw_broken is Array:
		return false
	for entry: Variant in raw_broken:
		if not _pair(entry):
			return false
		var cell := Vector2i(entry[0], entry[1])
		if not grid.cover.has(cell) or grid.cover[cell] != GridMapData.Cover.CRATE:
			return false
		if broken.has(cell) or damaged.has(cell):
			return false
		broken[cell] = true
	for cell: Vector2i in damaged:
		grid.crate_hp[cell] = damaged[cell]
	for cell: Vector2i in broken:
		grid.cover.erase(cell)
		grid.crate_hp.erase(cell)
		grid.broken_crates[cell] = true
		grid.set_cell(cell, GridMapData.Cell.FLOOR)
	return true


static func _capture_doors(grid: GridMapData) -> Array:
	var doors: Array = []
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			var type := grid.get_cell(cell)
			if type == GridMapData.Cell.DOOR_OPEN or type == GridMapData.Cell.DOOR_CLOSED:
				doors.append({"cell": [x, y], "open": type == GridMapData.Cell.DOOR_OPEN})
			elif type == GridMapData.Cell.DOOR_BROKEN:
				doors.append({"cell": [x, y], "open": true, "broken": true})
	return doors


static func _open_all_doors(grid: GridMapData) -> void:
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			if grid.get_cell(cell) == GridMapData.Cell.DOOR_CLOSED:
				grid.set_cell(cell, GridMapData.Cell.DOOR_OPEN)


static func _apply_doors(raw_doors: Variant, grid: GridMapData) -> bool:
	if not raw_doors is Array:
		return false
	var expected: Dictionary[Vector2i, bool] = {}
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			var type := grid.get_cell(cell)
			if type == GridMapData.Cell.DOOR_OPEN or type == GridMapData.Cell.DOOR_CLOSED:
				expected[cell] = true
	var updates: Dictionary[Vector2i, GridMapData.Cell] = {}
	for entry: Variant in raw_doors:
		if not entry is Dictionary:
			return false
		if not _pair(entry.get("cell")) or typeof(entry.get("open")) != TYPE_BOOL:
			return false
		var door_cell := Vector2i(entry.cell[0], entry.cell[1])
		if not expected.has(door_cell) or updates.has(door_cell):
			return false
		var broken: Variant = entry.get("broken", false)
		if typeof(broken) != TYPE_BOOL or (broken and not entry.open):
			return false
		updates[door_cell] = GridMapData.Cell.DOOR_OPEN if entry.open else GridMapData.Cell.DOOR_CLOSED
		if broken:
			updates[door_cell] = GridMapData.Cell.DOOR_BROKEN
	if updates.size() != expected.size():
		return false
	for door_cell: Vector2i in updates:
		grid.set_cell(door_cell, updates[door_cell])
	return true


static func _capture_pending_minibosses(main: Node) -> Array:
	var result: Array = []
	for enc: MinibossEncounter in main.miniboss_encounters:
		if enc.state == MinibossEncounter.State.PENDING:
			result.append({
				"kind": MinibossEncounter.kind_name(enc.kind),
				"cell": [enc.planned_cell.x, enc.planned_cell.y],
			})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.kind) < String(b.kind))
	return result


static func _capture_locked_minibosses(main: Node) -> Array:
	var result: Array = []
	for enc: MinibossEncounter in main.miniboss_encounters:
		if enc.state in [MinibossEncounter.State.LOCKED, MinibossEncounter.State.TELEGRAPHING]:
			var doors := enc.entrances.duplicate()
			doors.sort()
			var serialized_doors: Array = []
			for door: Vector2i in doors:
				serialized_doors.append([door.x, door.y])
			var entry := {
				"kind": MinibossEncounter.kind_name(enc.kind),
				"entrances": serialized_doors,
			}
			if enc.state == MinibossEncounter.State.TELEGRAPHING:
				var active_cell: Vector2i = main.telegraphing_miniboss_cell()
				var cell: Vector2i = (
					active_cell
					if main.is_miniboss_telegraph_active() and enc.room.has_point(active_cell)
					else enc.planned_cell
				)
				entry["cell"] = [cell.x, cell.y]
			result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.kind) < String(b.kind))
	return result


static func _parse_miniboss_encounters(
	dict: Dictionary, terrain: FloorData, floor_index: int, paid: bool
) -> Dictionary:
	var invalid := {"ok": false}
	var raw_pending: Variant = dict.get("pending_minibosses", [])
	var raw_locked: Variant = dict.get("locked_minibosses", [])
	if not raw_pending is Array or not raw_locked is Array:
		return invalid
	var seen_kinds: Dictionary[String, bool] = {}
	var pending_kinds: Dictionary[String, bool] = {}
	var spawning_kinds: Dictionary[String, bool] = {}
	var locked_kinds: Dictionary[String, bool] = {}
	var miniboss_doors: Dictionary[Vector2i, bool] = {}
	var pending: Array = []
	var locked: Array = []

	for entry: Variant in raw_pending:
		if not entry is Dictionary or not entry.get("kind") is String or not _pair(entry.get("cell")):
			return invalid
		var kind_str: String = entry.kind
		var kind_int := MinibossEncounter.kind_from_name(kind_str)
		if kind_int < 0 or seen_kinds.has(kind_str):
			return invalid
		var kind := kind_int as MinibossEncounter.Kind
		if kind == MinibossEncounter.Kind.WARDEN and (dict.miniboss_defeated or floor_index < CombatConfig.MINIBOSS_FIRST_FLOOR):
			return invalid
		if kind == MinibossEncounter.Kind.CURRENCY and paid:
			return invalid
		var room := MinibossEncounter.room_for(kind, terrain)
		var cell := Vector2i(int(entry.cell[0]), int(entry.cell[1]))
		if not room.has_area() or not room.has_point(cell) or terrain.grid.get_cell(cell) == GridMapData.Cell.WALL:
			return invalid
		seen_kinds[kind_str] = true
		pending_kinds[kind_str] = true
		pending.append({"kind": kind_str, "cell": [cell.x, cell.y]})

	for entry: Variant in raw_locked:
		if not entry is Dictionary or not entry.get("kind") is String:
			return invalid
		var kind_str: String = entry.kind
		var kind_int := MinibossEncounter.kind_from_name(kind_str)
		if kind_int < 0 or seen_kinds.has(kind_str):
			return invalid
		var kind := kind_int as MinibossEncounter.Kind
		if kind == MinibossEncounter.Kind.WARDEN and (dict.miniboss_defeated or floor_index < CombatConfig.MINIBOSS_FIRST_FLOOR):
			return invalid
		if kind == MinibossEncounter.Kind.CURRENCY and paid:
			return invalid
		var room := MinibossEncounter.room_for(kind, terrain)
		if not room.has_area():
			return invalid
		var raw_entrances: Variant = entry.get("entrances")
		if not raw_entrances is Array:
			return invalid
		var allowed := MinibossEncounter.room_doors(terrain.grid, room)
		var entry_seen: Dictionary[Vector2i, bool] = {}
		var entrances: Array = []
		for pair: Variant in raw_entrances:
			if not _pair(pair):
				return invalid
			var door := Vector2i(int(pair[0]), int(pair[1]))
			if entry_seen.has(door) or not allowed.has(door):
				return invalid
			if terrain.grid.get_cell(door) != GridMapData.Cell.DOOR_CLOSED:
				return invalid
			entry_seen[door] = true
			miniboss_doors[door] = true
			entrances.append([door.x, door.y])
		var parsed := {"kind": kind_str, "entrances": entrances}
		if entry.has("cell"):
			if not _pair(entry.get("cell")):
				return invalid
			var cell := Vector2i(int(entry.cell[0]), int(entry.cell[1]))
			if not room.has_point(cell) or terrain.grid.get_cell(cell) == GridMapData.Cell.WALL:
				return invalid
			parsed["cell"] = [cell.x, cell.y]
			spawning_kinds[kind_str] = true
		seen_kinds[kind_str] = true
		locked_kinds[kind_str] = true
		locked.append(parsed)

	return {
		"ok": true,
		"pending": pending,
		"locked": locked,
		"pending_kinds": pending_kinds,
		"spawning_kinds": spawning_kinds,
		"locked_kinds": locked_kinds,
		"miniboss_doors": miniboss_doors,
	}


static func _capture_sealed_doors(grid: GridMapData) -> Array:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in grid.sealed_doors:
		cells.append(cell)
	cells.sort()
	var result: Array = []
	for cell: Vector2i in cells:
		result.append([cell.x, cell.y])
	return result


static func _apply_sealed_doors(
	dict: Dictionary,
	floor_index: int,
	state: Dictionary,
	terrain: FloorData,
	miniboss_doors: Dictionary = {}
) -> bool:
	var raw: Variant = dict.get("sealed_doors", [])
	if not raw is Array:
		return false
	if raw.is_empty():
		return miniboss_doors.is_empty()
	var boss_allowed := BossSpawner.beacon_room_doors(terrain)
	var boss_can_seal: bool = (
		floor_index == CombatConfig.BOSS_FLOOR
		and not state.boss_defeated
		and state.offer_resolved
		and not state.offer_accepted
	)
	var seen: Dictionary[Vector2i, GridMapData.SealKind] = {}
	for entry: Variant in raw:
		if not _pair(entry):
			return false
		var door_cell := Vector2i(int(entry[0]), int(entry[1]))
		if seen.has(door_cell):
			return false
		if terrain.grid.get_cell(door_cell) != GridMapData.Cell.DOOR_CLOSED:
			return false
		if miniboss_doors.has(door_cell):
			seen[door_cell] = GridMapData.SealKind.MINIBOSS
		elif boss_can_seal and boss_allowed.has(door_cell):
			seen[door_cell] = GridMapData.SealKind.BOSS
		else:
			return false
	for door_cell: Vector2i in miniboss_doors:
		if not seen.has(door_cell):
			return false
	for door_cell: Vector2i in seen:
		terrain.grid.seal_door(door_cell, seen[door_cell])
	return true


## "investigate" and "patrolling" are optional (older saves). When present,
## "investigate" is [] or an in-bounds cell held by an awake unit, and
## "patrolling" requires an investigation cell.
static func _valid_investigation(row: Dictionary, grid: GridMapData) -> bool:
	var target: Variant = row.get("investigate", [])
	var patrolling: Variant = row.get("patrolling", false)
	if not target is Array or not patrolling is bool:
		return false
	if patrolling and target.is_empty():
		return false
	if target.is_empty():
		return true
	return row.awake and _pair(target) and grid.is_in_bounds(Vector2i(target[0], target[1]))


static func _valid_grenadier_state(row: Dictionary, grid: GridMapData) -> bool:
	if not row.get("grenade_type") is String or Grenadier.type_from_name(row.grenade_type) < 0:
		return false
	if not _is_int(row.get("cooldown")):
		return false
	var cd := int(row.cooldown)
	if cd < 0 or cd > CombatConfig.GRENADIER_COOLDOWN_TURNS:
		return false
	var target: Variant = row.get("target")
	if not target is Array:
		return false
	var warning: Variant = row.get("warning")
	if not warning is Dictionary or warning.is_empty():
		return target.is_empty()
	return _pair(target) and grid.is_in_bounds(Vector2i(target[0], target[1]))


static func _valid_rush_state(row: Dictionary, grid: GridMapData, cell: Vector2i) -> bool:
	if not row.get("paused") is bool or not row.get("jump") is Dictionary:
		return false
	var jump: Dictionary = row.jump
	if not row.paused:
		return jump.is_empty()
	if not row.awake:
		return false
	if not _is_int(jump.get("dir")) or not Facing.Dir.values().has(int(jump.dir)):
		return false
	if not _pair(jump.get("landing")) or not _pair(jump.get("target")):
		return false
	var step := Facing.offset(int(jump.dir) as Facing.Dir)
	var expected_landing := cell + step * CombatConfig.RUSH_JUMP_GAP
	var expected_target := cell + step * (CombatConfig.RUSH_JUMP_GAP + 1)
	if Vector2i(jump.landing[0], jump.landing[1]) != expected_landing:
		return false
	if Vector2i(jump.target[0], jump.target[1]) != expected_target:
		return false
	for i in range(1, CombatConfig.RUSH_JUMP_GAP + 2):
		if not grid.is_in_bounds(cell + step * i):
			return false
	return true
