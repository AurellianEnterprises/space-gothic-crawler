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
