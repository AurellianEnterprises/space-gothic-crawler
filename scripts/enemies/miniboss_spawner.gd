class_name MinibossSpawner
extends RefCounted
## Picks the Warden's cell on a private "miniboss" stream, so it never changes where
## other enemies spawn.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const NO_CELL := Vector2i(-1, -1)


## A free cell of the upgrade-table room other than its center, or NO_CELL if the floor
## has no Warden or every cell is taken.
static func choose_spawn_cell(
	floor_data: FloorData, run_seed: int, floor_index: int, occupied: Array[Vector2i]
) -> Vector2i:
	if floor_index < CombatConfig.MINIBOSS_FIRST_FLOOR:
		return NO_CELL
	var room := floor_data.upgrade_table_room
	var candidates: Array[Vector2i] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var cell := Vector2i(x, y)
			if (cell != room.get_center() and not occupied.has(cell)
					and floor_data.grid.is_walkable(cell)):
				candidates.append(cell)
	if candidates.is_empty():
		return NO_CELL
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"miniboss")
	service.free()
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## Price of the cheapest upgrade the knight can still buy, or -1 if none remain.
static func cheapest_upgrade_cost(upgrades: RunUpgrades) -> int:
	if upgrades == null:
		return -1
	var cheapest := -1
	for id: StringName in SkillTree.reachable(upgrades.owned_levels()):
		var price := upgrades.cost_of_next(id)
		if price > 0 and (cheapest < 0 or price < cheapest):
			cheapest = price
	return cheapest


## Pre-generation estimate of kill currency obtainable on this floor from its
## planned enemies, excluding the optional currency miniboss and chests.
static func estimated_floor_currency(
	floor_index: int, run_seed: int = 0, difficulty: int = 0
) -> int:
	var plan := EnemySpawner.composition_plan(run_seed, floor_index, difficulty)
	var normal_enemies: int = (
		plan.packs.size() * 2 + plan.ranged_count + plan.grenadier_count
		+ CombatConfig.swarm_group_count_for_floor(floor_index) * CombatConfig.SWARM_GROUP_SIZE
		+ int(plan.carrier)
		+ (1 if floor_index >= CombatConfig.DIAGONAL_SHOOTER_FIRST_FLOOR else 0)
		+ (1 if floor_index >= CombatConfig.SLOW_SWIPE_FIRST_FLOOR else 0)
	)
	var total := normal_enemies * RewardConfig.NORMAL_KILL_CURRENCY
	if plan.elite:
		total += RewardConfig.ELITE_KILL_CURRENCY
	if floor_index >= CombatConfig.MINIBOSS_FIRST_FLOOR:
		total += RewardConfig.MINIBOSS_KILL_CURRENCY
	if floor_index == CombatConfig.BOSS_FLOOR:
		total += RewardConfig.BOSS_KILL_CURRENCY
	return total


static func secret_room_chance(hp: int, maximum: int, carried: bool) -> float:
	if not carried and hp * 4 <= maximum:
		return 1.0
	if not carried and hp * 2 <= maximum:
		return 0.4
	return 0.1


static func secret_guard(
	data: FloorData, player: PlayerState, board: TelegraphBoard, taken: Array[Vector2i]
) -> Miniboss:
	var room := data.secret_room
	var free: Array[Vector2i] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var tile := Vector2i(x, y)
			if tile not in taken and data.grid.get_cell(tile) == GridMapData.Cell.FLOOR:
				free.append(tile)
	if free.size() < 2:
		data.secret_room = Rect2i()
		data.secret_door = NO_CELL
		return null
	data.secret_chest = free[0]
	data.secret_potion = free[1]
	var guard := Miniboss.new(free[0], data.grid, player, board, room)
	guard.guards_secret = true
	return guard


## Adaptive spawn chance for the optional currency miniboss room based on deficit:
## cheapest upgrade price minus (saved currency + estimated floor currency).
static func currency_room_chance(
	cheapest_cost: int, saved_currency: int, floor_currency: int
) -> float:
	if cheapest_cost <= 0:
		return RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE
	var deficit := cheapest_cost - (saved_currency + floor_currency)
	if deficit <= 0:
		return RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE
	if float(deficit) > float(cheapest_cost) * RewardConfig.CURRENCY_MINIBOSS_SEVERE_DEFICIT_RATIO:
		return RewardConfig.CURRENCY_MINIBOSS_SEVERE_CHANCE
	return RewardConfig.CURRENCY_MINIBOSS_MILD_CHANCE


## Called after the normal roster and hazards so neither is displaced.
static func currency_guard(
	data: FloorData, player: PlayerState, board: TelegraphBoard,
	enemies: Array[DamageableEntity], hazards: Array
) -> Miniboss:
	var room := data.currency_room
	if not room.has_area():
		return null
	var occupied: Array[Vector2i] = []
	for enemy in enemies:
		occupied.append(enemy.cell)
	for hazard: Hazard in hazards:
		occupied.append_array(hazard.cells)
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var tile := Vector2i(x, y)
			if occupied.has(tile) or tile == room.get_center():
				continue
			var guard := Miniboss.new(tile, data.grid, player, board, room)
			guard.guards_currency = true
			return guard
	return null
