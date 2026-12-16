class_name ChestPlacer
extends RefCounted
## Places at most one treasure chest on a dedicated "chests" stream so rooms,
## doors, enemies and hazards stay identical for a seed.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const SPAWN_CHANCE := 0.5


static func place(
	data: FloorData,
	run_seed: int,
	floor_index: int,
	enemies: Array[DamageableEntity] = [],
	demo: DemonstrationDemon = null,
	hazards: Array = []
) -> Array[TreasureChest]:
	var placed: Array[TreasureChest] = []
	if data == null or data.grid == null or data.rooms.size() <= 1:
		return placed

	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"chests")
	service.free()

	if rng.randf() >= SPAWN_CHANCE:
		return placed

	var blocked: Dictionary[Vector2i, bool] = {
		data.start_cell: true,
		data.elevator_cell: true,
	}
	if data.altar_room.has_area():
		blocked[data.altar_room.get_center()] = true
	if data.upgrade_table_room.has_area():
		blocked[data.upgrade_table_room.get_center()] = true
	for enemy in enemies:
		blocked[enemy.cell] = true
	if demo != null:
		blocked[demo.cell] = true
	for hazard: Hazard in hazards:
		for cell in hazard.cells:
			blocked[cell] = true

	var candidates: Array[Vector2i] = []
	for room in HazardPlacer.eligible_rooms(data, floor_index):
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var cell := Vector2i(x, y)
				if blocked.has(cell):
					continue
				if data.grid.get_cell(cell) != GridMapData.Cell.FLOOR:
					continue
				candidates.append(cell)

	if candidates.is_empty():
		return placed
	var pick := candidates[rng.randi_range(0, candidates.size() - 1)]
	placed.append(TreasureChest.new(pick))
	return placed
