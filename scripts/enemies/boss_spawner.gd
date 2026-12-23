class_name BossSpawner
extends RefCounted
## Picks the final boss's cell on a private "boss" stream, so it never changes where
## other enemies spawn.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const NO_CELL := Vector2i(-1, -1)


## The room holding the elevator, which is the beacon on the last floor.
static func beacon_room(floor_data: FloorData) -> Rect2i:
	for room in floor_data.rooms:
		if room.has_point(floor_data.elevator_cell):
			return room
	return Rect2i()


## Doorway cells directly bordering the beacon room, in deterministic row-major order.
static func beacon_room_doors(floor_data: FloorData) -> Array[Vector2i]:
	var room := beacon_room(floor_data)
	if not room.has_area():
		return []
	var grid := floor_data.grid
	var doors: Array[Vector2i] = []
	for y in range(room.position.y - 1, room.end.y + 1):
		for x in range(room.position.x - 1, room.end.x + 1):
			var cell := Vector2i(x, y)
			if room.has_point(cell):
				continue
			var type := grid.get_cell(cell)
			if (
				type != GridMapData.Cell.DOOR_OPEN
				and type != GridMapData.Cell.DOOR_CLOSED
				and type != GridMapData.Cell.DOOR_BROKEN
			):
				continue
			for dir: Facing.Dir in Facing.Dir.values():
				if room.has_point(cell + Facing.offset(dir)):
					doors.append(cell)
					break
	return doors


## A free cell of the beacon room other than the beacon, or NO_CELL if this isn't the
## boss floor or every cell is taken.
static func choose_spawn_cell(
	floor_data: FloorData, run_seed: int, floor_index: int, occupied: Array[Vector2i]
) -> Vector2i:
	if floor_index != CombatConfig.BOSS_FLOOR:
		return NO_CELL
	var room := beacon_room(floor_data)
	var candidates: Array[Vector2i] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var cell := Vector2i(x, y)
			if (cell != floor_data.elevator_cell and not occupied.has(cell)
					and floor_data.grid.is_walkable(cell)):
				candidates.append(cell)
	if candidates.is_empty():
		return NO_CELL
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"boss")
	service.free()
	return candidates[rng.randi_range(0, candidates.size() - 1)]
