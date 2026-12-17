class_name EnemySpawner
extends RefCounted
## Deterministically chooses spawn cells and constructs a floor's basic demons.
##
## Uses a private RngService instance seeded from (run_seed, floor_index) on the
## "enemies" stream, matching FloorGenerator so spawning does not depend on call
## order or alter active run streams.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")


## Returns distinct walkable room cells outside the start room and away from
## landmarks. If fewer valid cells exist than the floor's target count, returns
## as many as fit.
static func choose_spawn_cells(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int
) -> Array[Vector2i]:
	var candidates := _collect_candidates(floor_data)
	var desired := CombatConfig.basic_demon_count_for_floor(floor_index)
	var count := mini(desired, candidates.size())
	if count <= 0:
		return []

	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"enemies")
	service.free()

	var chosen: Array[Vector2i] = []
	for i in count:
		var pick := rng.randi_range(i, candidates.size() - 1)
		var cell := candidates[pick]
		candidates[pick] = candidates[i]
		candidates[i] = cell
		chosen.append(cell)
	return chosen


## Spawns the floor's basic demons (not yet registered with TurnManager).
static func spawn_basic_demons(
	floor_data: FloorData,
	run_seed: int,
	floor_index: int,
	player: PlayerState,
	turns: TurnManager = null
) -> Array[BasicDemon]:
	var demons: Array[BasicDemon] = []
	for spawn_cell in choose_spawn_cells(floor_data, run_seed, floor_index):
		demons.append(BasicDemon.new(spawn_cell, floor_data.grid, player, turns))
	return demons


static func _collect_candidates(floor_data: FloorData) -> Array[Vector2i]:
	if floor_data == null or floor_data.grid == null or floor_data.rooms.size() <= 1:
		return []

	var forbidden: Dictionary[Vector2i, bool] = {
		floor_data.start_cell: true,
		floor_data.elevator_cell: true,
	}
	if floor_data.altar_room.has_area():
		forbidden[floor_data.altar_room.get_center()] = true
	if floor_data.upgrade_table_room.has_area():
		forbidden[floor_data.upgrade_table_room.get_center()] = true

	var seen: Dictionary[Vector2i, bool] = {}
	var candidates: Array[Vector2i] = []
	# Skip rooms[0] (the start room).
	for room_idx in range(1, floor_data.rooms.size()):
		var room := floor_data.rooms[room_idx]
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var cell := Vector2i(x, y)
				if forbidden.has(cell) or seen.has(cell):
					continue
				if floor_data.grid.is_walkable(cell):
					seen[cell] = true
					candidates.append(cell)
	return candidates


## Deterministically plans dangerous-archetype counts for (run_seed, floor_index, difficulty).
## Difficulty 0 keeps the base per-floor rules unchanged; floors 1..2 never enable more than
## one dangerous archetype (ranged, rush, carrier, elite) at a time.
static func composition_plan(run_seed: int, floor_index: int, difficulty: int = 0) -> Dictionary:
	var capped := CombatConfig.difficulty_for_streak(difficulty)
	var plan := {
		"ranged_count": CombatConfig.ranged_count_for_floor(floor_index),
		"rush_packs": CombatConfig.rush_pack_count_for_floor(floor_index),
		"carrier": floor_index >= CombatConfig.CARRIER_FIRST_FLOOR,
		"elite": floor_index >= CombatConfig.ELITE_FIRST_FLOOR,
		"grenadier_count": CombatConfig.grenadier_count_for_floor(floor_index),
	}
	if capped <= 0:
		return plan

	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"difficulty")
	service.free()

	var ranged_roll := rng.randf()
	var rush_roll := rng.randf()
	var elite_roll := rng.randf()
	var carrier_roll := rng.randf()
	var early_pick_roll := rng.randf()

	var early_triggered: Array[StringName] = []
	if plan.ranged_count == 0:
		if ranged_roll < CombatConfig.early_spawn_chance(CombatConfig.RANGED_FIRST_FLOOR, floor_index, capped):
			early_triggered.append(&"ranged")
	elif ranged_roll < float(capped) * CombatConfig.STREAK_EXTRA_RANGED_CHANCE_STEP:
		plan.ranged_count += 1

	if plan.rush_packs == 0:
		if rush_roll < CombatConfig.early_spawn_chance(CombatConfig.RUSH_FIRST_FLOOR, floor_index, capped):
			early_triggered.append(&"rush")
	elif rush_roll < float(capped) * CombatConfig.STREAK_EXTRA_RUSH_CHANCE_STEP:
		plan.rush_packs += 1

	if not plan.elite:
		if elite_roll < CombatConfig.early_spawn_chance(CombatConfig.ELITE_FIRST_FLOOR, floor_index, capped):
			early_triggered.append(&"elite")

	if not plan.carrier:
		if carrier_roll < CombatConfig.early_spawn_chance(CombatConfig.CARRIER_FIRST_FLOOR, floor_index, capped):
			early_triggered.append(&"carrier")

	if floor_index <= CombatConfig.EARLY_SAFE_MAX_FLOOR and early_triggered.size() > 1:
		var chosen_idx := mini(int(early_pick_roll * early_triggered.size()), early_triggered.size() - 1)
		early_triggered = [early_triggered[chosen_idx]]

	for kind: StringName in early_triggered:
		match kind:
			&"ranged":
				plan.ranged_count = 1
			&"rush":
				plan.rush_packs = 1
			&"elite":
				plan.elite = true
			&"carrier":
				plan.carrier = true

	return plan


## Also used to reproduce the altar corner blocked at floor entry, before any actors move.
static func initial_roster(
	floor_data: FloorData, run_seed: int, floor_index: int, player: PlayerState,
	telegraph_board: TelegraphBoard, difficulty: int = 0
) -> Array[DamageableEntity]:
	var plan := composition_plan(run_seed, floor_index, difficulty)
	var result: Array[DamageableEntity] = []
	var occupied: Array[Vector2i] = []
	for demon in EnemySpawner.spawn_basic_demons(floor_data, run_seed, floor_index, player, null):
		occupied.append(demon.cell)
		result.append(demon)
	for unit in SwarmSpawner.spawn_swarm_groups(floor_data, run_seed, floor_index, player, null, occupied):
		occupied.append(unit.cell)
		result.append(unit)
	for cell in RangedUnitSpawner.choose_spawn_cells(
		floor_data, run_seed, floor_index, occupied, plan.ranged_count
	):
		var ranged := RangedUnit.new(cell, floor_data.grid, player, telegraph_board)
		occupied.append(cell)
		result.append(ranged)
	var warden_cell := MinibossSpawner.choose_spawn_cell(floor_data, run_seed, floor_index, occupied)
	var no_warden := warden_cell == MinibossSpawner.NO_CELL
	if not no_warden:
		var warden := Miniboss.new(
			warden_cell, floor_data.grid, player, telegraph_board, floor_data.upgrade_table_room
		)
		result.append(warden)
		occupied.append(warden_cell)
	var boss_cell := BossSpawner.choose_spawn_cell(floor_data, run_seed, floor_index, occupied)

	if boss_cell != BossSpawner.NO_CELL:
		var boss := FinalBoss.new(
			boss_cell, floor_data.grid, player, telegraph_board,
			BossSpawner.beacon_room(floor_data), floor_data.elevator_cell
		)
		result.append(boss)
		occupied.append(boss_cell)
	for crawler in RushCrawlerSpawner.spawn_pack(
		floor_data, run_seed, floor_index, player, telegraph_board, null, occupied, plan.rush_packs
	):
		occupied.append(crawler.cell)
		result.append(crawler)
	var spawn_swiper := floor_index >= CombatConfig.SLOW_SWIPE_FIRST_FLOOR
	if plan.carrier or plan.elite or plan.grenadier_count > 0 or spawn_swiper:
		var candidates := _special_enemy_candidates(floor_data, floor_index, occupied)
		var service := RngServiceScript.new()
		service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
		var carrier: Carrier
		if plan.carrier and not candidates.is_empty():
			var pick := service.stream(&"carrier").randi_range(0, candidates.size() - 1)
			var spawn: Vector2i = candidates.pop_at(pick)
			occupied.append(spawn)
			carrier = Carrier.new(spawn, floor_data.grid, player, telegraph_board)
		# Reserve hazards first so older saves reproduce the same layout.
		var strips := HazardPlacer.place(floor_data, run_seed, floor_index, occupied)
		for strip in strips:
			for tile in strip.cells:
				candidates.erase(tile)
		var vents := HazardPlacer.place_fire_vents(floor_data, run_seed, floor_index, occupied, strips)
		for vent in vents:
			candidates.erase(vent.cells[0])
		if plan.elite and not candidates.is_empty():
			var index := service.stream(&"elite").randi_range(0, candidates.size() - 1)
			var elite_cell: Vector2i = candidates.pop_at(index)
			result.append(Elite.new(elite_cell, floor_data.grid, player, telegraph_board))
		if (plan.grenadier_count > 0 or spawn_swiper) and not candidates.is_empty():
			var breaches := HazardPlacer.place_breaches(
				floor_data, run_seed, floor_index, occupied, strips, vents
			)
			for breach in breaches:
				candidates.erase(breach.cells[0])
			for spike in HazardPlacer.place_spikes(
				floor_data, run_seed, floor_index, occupied, strips, vents, breaches
			):
				candidates.erase(spike.cells[0])
			var grenadier_rng := service.stream(&"grenadiers")
			var acid_seed := Grenadier.floor_acid_seed(run_seed, floor_index)
			var types := Grenadier.Type.values()
			for _i in mini(plan.grenadier_count, candidates.size()):
				var pick := grenadier_rng.randi_range(0, candidates.size() - 1)
				var spawn_cell: Vector2i = candidates.pop_at(pick)
				var g_type: Grenadier.Type = types[grenadier_rng.randi_range(0, types.size() - 1)]
				result.append(Grenadier.new(
					spawn_cell, floor_data.grid, player, telegraph_board, g_type, acid_seed
				))
		if spawn_swiper and not candidates.is_empty():
			var pick := service.stream(&"slow_swipe").randi_range(0, candidates.size() - 1)
			result.append(SlowSwipe.new(candidates[pick], floor_data.grid, player))
		if carrier != null:
			result.append(carrier)
		service.free()
	return result


## Collects free cells outside start, altar, upgrade-table and beacon rooms. On 4-room early
## floors (floors 1..3) where no non-special rooms exist, falls back to the elevator room
## (still excluding elevator_cell via _collect_candidates).
static func _special_enemy_candidates(
	floor_data: FloorData, floor_index: int, occupied: Array[Vector2i]
) -> Array[Vector2i]:
	var all_candidates := _collect_candidates(floor_data)
	var beacon := BossSpawner.beacon_room(floor_data)
	var candidates: Array[Vector2i] = []
	for cell in all_candidates:
		if occupied.has(cell) or floor_data.altar_room.has_point(cell) \
				or floor_data.upgrade_table_room.has_point(cell) or beacon.has_point(cell):
			continue
		candidates.append(cell)
	if not candidates.is_empty() or floor_index == CombatConfig.BOSS_FLOOR:
		return candidates
	for cell in all_candidates:
		if occupied.has(cell) or floor_data.altar_room.has_point(cell) \
				or floor_data.upgrade_table_room.has_point(cell):
			continue
		candidates.append(cell)
	return candidates


static func from_dict(
	row: Dictionary,
	floor_data: FloorData,
	player: PlayerState,
	board: TelegraphBoard,
	turn: int,
	run_seed: int = 0,
	floor_index: int = 0
) -> DamageableEntity:
	var cell := Vector2i(row.cell[0], row.cell[1])
	var grid := floor_data.grid
	var enemy: DamageableEntity
	match row.kind:
		"slow_swipe":
			enemy = SlowSwipe.new(cell, grid, player)
		"elite":
			enemy = Elite.new(cell, grid, player, board)
		"carrier":
			enemy = Carrier.new(cell, grid, player, board)
		"demon":
			enemy = BasicDemon.new(cell, grid, player)
		"swarm":
			enemy = SwarmUnit.new(cell, grid, player)
		"rush":
			enemy = RushCrawler.new(cell, grid, player, board)
		"ranged":
			enemy = RangedUnit.new(cell, grid, player, board)
		"diagonal":
			enemy = DiagonalShooter.new(cell, grid, player, board)
		"grenadier":
			var g_type := Grenadier.type_from_name(String(row.grenade_type))
			var acid_seed := Grenadier.floor_acid_seed(run_seed, floor_index)
			enemy = Grenadier.new(cell, grid, player, board, g_type as Grenadier.Type, acid_seed)
		"currency_miniboss":
			enemy = Miniboss.new(cell, grid, player, board, floor_data.currency_room)
			enemy.guards_currency = true
		"miniboss":
			enemy = Miniboss.new(cell, grid, player, board, floor_data.upgrade_table_room)
		"boss":
			enemy = FinalBoss.new(cell, grid, player, board, BossSpawner.beacon_room(floor_data),
					floor_data.elevator_cell)
	enemy.call(&"restore_state", row, turn)
	return enemy
