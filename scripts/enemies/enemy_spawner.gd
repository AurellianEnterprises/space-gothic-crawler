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


## Also used to reproduce the altar corner blocked at floor entry, before any actors move.
static func initial_roster(
	floor_data: FloorData, run_seed: int, floor_index: int, player: PlayerState,
	telegraph_board: TelegraphBoard
) -> Array[DamageableEntity]:
	var result: Array[DamageableEntity] = []
	var occupied: Array[Vector2i] = []
	for demon in EnemySpawner.spawn_basic_demons(floor_data, run_seed, floor_index, player, null):
		occupied.append(demon.cell)
		result.append(demon)
	for unit in SwarmSpawner.spawn_swarm_groups(floor_data, run_seed, floor_index, player, null, occupied):
		occupied.append(unit.cell)
		result.append(unit)
	for cell in RangedUnitSpawner.choose_spawn_cells(floor_data, run_seed, floor_index, occupied):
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
		floor_data, run_seed, floor_index, player, telegraph_board, null, occupied
	):
		occupied.append(crawler.cell)
		result.append(crawler)
	if floor_index >= mini(CombatConfig.ELITE_FIRST_FLOOR, CombatConfig.CARRIER_FIRST_FLOOR):
		var candidates := _collect_candidates(floor_data)
		var beacon := BossSpawner.beacon_room(floor_data)
		for i in range(candidates.size() - 1, -1, -1):
			var cell := candidates[i]
			if occupied.has(cell) or floor_data.altar_room.has_point(cell) \
					or floor_data.upgrade_table_room.has_point(cell) or beacon.has_point(cell):
				candidates.remove_at(i)
		var service := RngServiceScript.new()
		service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
		var carrier: Carrier
		if floor_index >= CombatConfig.CARRIER_FIRST_FLOOR and not candidates.is_empty():
			var pick := service.stream(&"carrier").randi_range(0, candidates.size() - 1)
			var spawn: Vector2i = candidates.pop_at(pick)
			occupied.append(spawn)
			carrier = Carrier.new(spawn, floor_data.grid, player, telegraph_board)
		# Reserve hazards first so older saves reproduce the same layout.
		var strips := HazardPlacer.place(floor_data, run_seed, floor_index, occupied)
		for strip in strips:
			for tile in strip.cells:
				candidates.erase(tile)
		for vent in HazardPlacer.place_fire_vents(floor_data, run_seed, floor_index, occupied, strips):
			candidates.erase(vent.cells[0])
		if floor_index >= CombatConfig.ELITE_FIRST_FLOOR and not candidates.is_empty():
			var index := service.stream(&"elite").randi_range(0, candidates.size() - 1)
			result.append(Elite.new(candidates[index], floor_data.grid, player, telegraph_board))
		if carrier != null:
			result.append(carrier)
		service.free()
	return result


static func from_dict(
	row: Dictionary, floor_data: FloorData, player: PlayerState, board: TelegraphBoard, turn: int
) -> DamageableEntity:
	var cell := Vector2i(row.cell[0], row.cell[1])
	var grid := floor_data.grid
	var enemy: DamageableEntity
	match row.kind:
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
		"miniboss":
			enemy = Miniboss.new(cell, grid, player, board, floor_data.upgrade_table_room)
		"boss":
			enemy = FinalBoss.new(cell, grid, player, board, BossSpawner.beacon_room(floor_data),
					floor_data.elevator_cell)
	enemy.call(&"restore_state", row, turn)
	return enemy
