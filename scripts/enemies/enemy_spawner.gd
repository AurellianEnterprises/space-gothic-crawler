class_name EnemySpawner
extends RefCounted
## Builds a floor roster from private seed streams. The standalone demon,
## ranged, rush and grenadier paths reproduce pre-pack saves only.

enum Pack { BASIC, RANGED, RUSH_RANGED, GRENADE, RUSH_GRENADE }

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
	var plan := _spawn_counts(run_seed, floor_index, difficulty, false)
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"demon_templates")
	service.free()
	var templates := [Pack.BASIC]
	if plan.ranged_count > 0:
		templates.append(Pack.RANGED)
		if plan.rush_packs > 0:
			templates.append(Pack.RUSH_RANGED)
	if plan.grenadier_count > 0:
		templates.append(Pack.GRENADE)
		if plan.rush_packs > 0:
			templates.append(Pack.RUSH_GRENADE)

	var count := CombatConfig.demon_pack_count_for_floor(floor_index)
	if plan.extra_pack:
		count += 1
	plan.packs = []
	plan.ranged_count = 0
	plan.rush_packs = 0
	plan.grenadier_count = 0
	# Include each unlocked archetype, then roll the remaining packs freely.
	var guaranteed := [Pack.BASIC]
	if Pack.RUSH_RANGED in templates:
		guaranteed.append(Pack.RUSH_RANGED)
	elif Pack.RANGED in templates:
		guaranteed.append(Pack.RANGED)
	if Pack.GRENADE in templates:
		guaranteed.append(Pack.GRENADE)
	for i in count:
		var kind: Pack = (
			guaranteed[i] if i < guaranteed.size()
			else templates[rng.randi_range(0, templates.size() - 1)]
		)
		plan.packs.append(kind)
		plan.ranged_count += int(kind in [Pack.RANGED, Pack.RUSH_RANGED])
		plan.rush_packs += int(kind in [Pack.RUSH_RANGED, Pack.RUSH_GRENADE])
		plan.grenadier_count += int(kind in [Pack.GRENADE, Pack.RUSH_GRENADE])
	return plan


# Old saves need the exact pre-232 difficulty rolls, unlocks and placement order.
@warning_ignore("integer_division")
static func _spawn_counts(run_seed: int, floor_index: int, difficulty: int, legacy: bool) -> Dictionary:
	var ranged_first := 3 if legacy else CombatConfig.RANGED_FIRST_FLOOR
	var rush_first := 4 if legacy else CombatConfig.RUSH_FIRST_FLOOR
	var grenade_first := 5 if legacy else CombatConfig.GRENADIER_FIRST_FLOOR
	var capped := CombatConfig.difficulty_for_streak(difficulty)
	var plan := {
		"extra_pack": false,
		"ranged_count": int(floor_index >= ranged_first),
		"rush_packs": int(floor_index >= rush_first),
		"carrier": floor_index >= CombatConfig.CARRIER_FIRST_FLOOR,
		"elite": floor_index >= CombatConfig.ELITE_FIRST_FLOOR,
		"grenadier_count": int(floor_index >= grenade_first),
	}
	if legacy:
		plan.ranged_count += maxi(0, floor_index - ranged_first) / 3
		plan.grenadier_count += maxi(0, floor_index - grenade_first) / 3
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
		if ranged_roll < CombatConfig.early_spawn_chance(ranged_first, floor_index, capped):
			early_triggered.append(&"ranged")
	elif ranged_roll < float(capped) * CombatConfig.STREAK_EXTRA_RANGED_CHANCE_STEP:
		plan.ranged_count += 1
		plan.extra_pack = true

	if plan.rush_packs == 0:
		if rush_roll < CombatConfig.early_spawn_chance(rush_first, floor_index, capped):
			early_triggered.append(&"rush")
	elif rush_roll < float(capped) * CombatConfig.STREAK_EXTRA_RUSH_CHANCE_STEP:
		plan.rush_packs += 1
		plan.extra_pack = true

	if not plan.elite:
		if elite_roll < CombatConfig.early_spawn_chance(CombatConfig.ELITE_FIRST_FLOOR, floor_index, capped):
			early_triggered.append(&"elite")

	if not plan.carrier:
		if carrier_roll < CombatConfig.early_spawn_chance(CombatConfig.CARRIER_FIRST_FLOOR, floor_index, capped):
			early_triggered.append(&"carrier")

	if not legacy and floor_index <= CombatConfig.EARLY_SAFE_MAX_FLOOR:
		# Every rush template also contains a second dangerous archetype.
		early_triggered.erase(&"rush")
		if plan.ranged_count > 0:
			early_triggered.clear()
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
	var legacy := not floor_data.demon_packs
	var plan := _spawn_counts(run_seed, floor_index, difficulty, true) if legacy else composition_plan(
		run_seed, floor_index, difficulty
	)
	var result: Array[DamageableEntity] = []
	var occupied: Array[Vector2i] = []
	var demons: Array
	if legacy:
		demons = spawn_basic_demons(floor_data, run_seed, floor_index, player)
	else:
		demons = _spawn_packs(floor_data, run_seed, floor_index, player, telegraph_board, plan.packs)
	for demon in demons:
		occupied.append(demon.cell)
		result.append(demon)
	for unit in SwarmSpawner.spawn_swarm_groups(floor_data, run_seed, floor_index, player, null, occupied, demons):
		occupied.append(unit.cell)
		result.append(unit)
	if legacy:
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
	if legacy:
		for crawler in RushCrawlerSpawner.spawn_pack(
			floor_data, run_seed, floor_index, player, telegraph_board, null, occupied, plan.rush_packs
		):
			occupied.append(crawler.cell)
			result.append(crawler)
	var standalone_grenadiers: int = plan.grenadier_count if legacy else 0
	var spawn_swiper := floor_index >= CombatConfig.SLOW_SWIPE_FIRST_FLOOR
	if plan.carrier or plan.elite or standalone_grenadiers > 0 or spawn_swiper:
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
			var rank := choose_elite_rank(run_seed, floor_index, difficulty)
			result.append(Elite.new(elite_cell, floor_data.grid, player, telegraph_board, rank))
		if (standalone_grenadiers > 0 or spawn_swiper) and not candidates.is_empty():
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
			for _i in mini(standalone_grenadiers, candidates.size()):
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


## Rolls an elite's rank (1..Elite.MAX_RANK) from a separate seeded stream so enemy
## placement stays unchanged. Lower ranks keep appearing on deeper floors; floors 1..2
## always stay rank 1 even at max streak difficulty.
static func choose_elite_rank(run_seed: int, floor_index: int, difficulty: int = 0) -> int:
	if floor_index <= CombatConfig.EARLY_SAFE_MAX_FLOOR:
		return 1
	var rank2_floor := CombatConfig.elite_rank_first_floor(2, difficulty)
	if floor_index < rank2_floor:
		return 1
	var rank3_floor := CombatConfig.elite_rank_first_floor(3, difficulty)
	var p3 := (
		0.0 if floor_index < rank3_floor
		else minf(0.20 + float(floor_index - rank3_floor) * 0.08, 0.45)
	)
	var p2_raw := minf(0.35 + float(floor_index - rank2_floor) * 0.06, 0.55)
	var p2 := minf(p2_raw, 0.80 - p3)
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var roll := service.stream(&"elite_rank").randf()
	service.free()
	if roll < p3:
		return 3
	if roll < p3 + p2:
		return 2
	return 1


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
			enemy = Elite.new(cell, grid, player, board, int(row.get("rank", 1)))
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
		"secret_miniboss":
			enemy = Miniboss.new(cell, grid, player, board, floor_data.secret_room)
			enemy.guards_secret = true
		"currency_miniboss":
			enemy = Miniboss.new(cell, grid, player, board, floor_data.currency_room)
			enemy.guards_currency = true
		"miniboss":
			enemy = Miniboss.new(cell, grid, player, board, floor_data.upgrade_table_room)
		"boss":
			enemy = FinalBoss.new(cell, grid, player, board, BossSpawner.beacon_room(floor_data),
					floor_data.elevator_cell)
	enemy.frozen_turns = int(row.get("frozen_turns", 0))
	enemy.call(&"restore_state", row, turn)
	return enemy


static func _spawn_packs(
	data: FloorData, run_seed: int, depth: int, player: PlayerState, board: TelegraphBoard, packs: Array
) -> Array[DamageableEntity]:
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, depth]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"demon_packs")
	var grenades := service.stream(&"grenadiers")
	service.free()
	var free := {}
	for cell in _collect_candidates(data):
		free[cell] = true
	if data.currency_room.has_area():
		free.erase(data.currency_room.get_center())
	var unused := data.rooms.slice(1)
	var used: Array[Rect2i] = []
	var result: Array[DamageableEntity] = []
	for kind: Pack in packs:
		var size := 2 if kind == Pack.BASIC else 3
		var cells: Array[Vector2i] = []
		for rooms in [unused, used]:
			var choices: Array = rooms.duplicate()
			while not choices.is_empty():
				var room: Rect2i = choices.pop_at(rng.randi_range(0, choices.size() - 1))
				cells = _connected_cells(data.grid, room, free, size, rng)
				if not cells.is_empty():
					if room in unused:
						unused.erase(room)
						used.append(room)
					break
			if not cells.is_empty():
				break
		if cells.is_empty():
			continue
		for cell in cells:
			free.erase(cell)
		for i in 2:
			if kind in [Pack.RUSH_RANGED, Pack.RUSH_GRENADE]:
				result.append(RushCrawler.new(cells[i], data.grid, player, board))
			else:
				result.append(BasicDemon.new(cells[i], data.grid, player))
		if kind in [Pack.RANGED, Pack.RUSH_RANGED]:
			result.append(RangedUnit.new(cells[2], data.grid, player, board))
		elif kind in [Pack.GRENADE, Pack.RUSH_GRENADE]:
			var types := Grenadier.Type.values()
			var type: Grenadier.Type = types[grenades.randi_range(0, types.size() - 1)]
			result.append(Grenadier.new(cells[2], data.grid, player, board, type,
					Grenadier.floor_acid_seed(run_seed, depth)))
	return result


# Try other anchors if cover or occupied tiles isolate the first one.
static func _connected_cells(
	grid: GridMapData, room: Rect2i, free: Dictionary, size: int, rng: RandomNumberGenerator
) -> Array[Vector2i]:
	var anchors: Array[Vector2i] = []
	for cell: Vector2i in free:
		if room.has_point(cell):
			anchors.append(cell)
	while anchors.size() >= size:
		var cells: Array[Vector2i] = [anchors.pop_at(rng.randi_range(0, anchors.size() - 1))]
		var head := 0
		while head < cells.size():
			for neighbor in grid.get_neighbors(cells[head]):
				if neighbor in anchors:
					anchors.erase(neighbor)
					cells.append(neighbor)
					if cells.size() == size:
						return cells
			head += 1
	return []
