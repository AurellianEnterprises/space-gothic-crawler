class_name FloorGenerator
extends RefCounted

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const PITCH := 12
const COLUMNS := 2
const MIN_ROOM_RADIUS := 2
const MAX_ROOM_RADIUS := 4
## Share of eligible (non-special-room) doorways that start closed.
const DOOR_CLOSED_CHANCE := 1.0 / 3.0


## Generate any sector independently, without advancing or resetting live run streams.
static func generate(run_seed: int, floor_index: int, with_cover: bool = true) -> FloorData:
	assert(floor_index >= 1 and floor_index <= 10)
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"dungeon")

	# Two rooms per row. Each new pair connects to the previous pair on one side.
	var rows := 3 + floori((floor_index - 1) / 3.0)
	var data := FloorData.new()
	data.grid = GridMapData.new(Vector2i(COLUMNS, rows) * PITCH)
	for row in rows:
		for column in COLUMNS:
			var center := Vector2i(column, row) * PITCH + Vector2i(MAX_ROOM_RADIUS + 1, MAX_ROOM_RADIUS + 1)
			var radius := Vector2i(
				rng.randi_range(MIN_ROOM_RADIUS, MAX_ROOM_RADIUS),
				rng.randi_range(MIN_ROOM_RADIUS, MAX_ROOM_RADIUS)
			)
			var room := Rect2i(center - radius, radius * 2 + Vector2i.ONE)
			data.rooms.append(room)
			for y in range(room.position.y, room.end.y):
				for x in range(room.position.x, room.end.x):
					data.grid.set_cell(Vector2i(x, y), GridMapData.Cell.FLOOR)
		_connect_rooms(data.grid, data.rooms[-2], data.rooms[-1])
		if row > 0:
			var next := row * COLUMNS + rng.randi_range(0, COLUMNS - 1)
			_connect_rooms(data.grid, data.rooms[next - COLUMNS], data.rooms[next])

	data.start_cell = data.rooms.front().get_center()
	data.elevator_cell = data.rooms.back().get_center()
	var altar := rng.randi_range(1, data.rooms.size() - 2)
	data.altar_room = data.rooms[altar]
	data.upgrade_table_room = data.rooms[data.rooms.size() - 1 - altar]
	_close_some_doors(data, floor_index, service.stream(&"doors"))
	_choose_currency_room(data, service.stream(&"currency_miniboss"))
	if with_cover and floor_index >= 3:
		_place_cover(data, floor_index, service.stream(&"cover"))
	service.free()
	return data


## Leave the central cross connecting all doorways and the perimeter clear.
## One diagonal obstacle per spacious room leaves every other tile reachable.
static func _place_cover(data: FloorData, depth: int, rng: RandomNumberGenerator) -> void:
	for room in data.rooms:
		if room.size.x < 5 or room.size.y < 5:
			continue
		if room == data.altar_room or room == data.upgrade_table_room \
				or room == data.currency_room or room.has_point(data.start_cell):
			continue
		if depth == CombatConfig.BOSS_FLOOR and room.has_point(data.elevator_cell):
			continue
		var dx := 1 if rng.randi_range(0, 1) else -1
		var dy := 1 if rng.randi_range(0, 1) else -1
		var cell := room.get_center() + Vector2i(dx, dy)
		data.grid.set_cell(cell, GridMapData.Cell.WALL)
		data.grid.cover[cell] = GridMapData.Cover.PILLAR if rng.randi_range(0, 1) else GridMapData.Cover.CRATE


## Only dead ends off the required route are optional. Generated corridors
## always meet a room at the midpoint of one side.
static func _choose_currency_room(data: FloorData, rng: RandomNumberGenerator) -> void:
	if rng.randi_range(0, 1) == 0:
		return
	var candidates: Array[Rect2i] = []
	var doors: Array[Vector2i] = []
	for room in data.rooms:
		if room.has_point(data.start_cell) or room.has_point(data.elevator_cell) \
				or room == data.altar_room or room == data.upgrade_table_room:
			continue
		var entrances: Array[Vector2i] = []
		for dir: Facing.Dir in Facing.Dir.values():
			var step := Facing.offset(dir)
			var tile := room.get_center()
			while room.has_point(tile):
				tile += step
			if data.grid.get_cell(tile) in [GridMapData.Cell.DOOR_OPEN, GridMapData.Cell.DOOR_CLOSED]:
				entrances.append(tile)
		if entrances.size() == 1:
			candidates.append(room)
			doors.append(entrances[0])
	if not candidates.is_empty():
		var pick := rng.randi_range(0, candidates.size() - 1)
		data.currency_room = candidates[pick]
		data.currency_door = doors[pick]


## Closes a deterministic share of doorways on a separate stream so rooms and placements
## stay identical for a seed. Special rooms always keep their doors open.
static func _close_some_doors(
	data: FloorData, floor_index: int, rng: RandomNumberGenerator
) -> void:
	var protected_rooms: Array[Rect2i] = [
		data.rooms.front(),
		data.altar_room,
		data.upgrade_table_room,
	]
	if floor_index == CombatConfig.BOSS_FLOOR:
		protected_rooms.append(data.rooms.back())
	for y in data.grid.size.y:
		for x in data.grid.size.x:
			var cell := Vector2i(x, y)
			if data.grid.get_cell(cell) != GridMapData.Cell.DOOR_OPEN:
				continue
			if _touches_any_room(cell, protected_rooms):
				continue
			if rng.randf() < DOOR_CLOSED_CHANCE:
				data.grid.set_cell(cell, GridMapData.Cell.DOOR_CLOSED)


static func _touches_any_room(cell: Vector2i, rooms: Array[Rect2i]) -> bool:
	for dir: Facing.Dir in Facing.Dir.values():
		var neighbor := cell + Facing.offset(dir)
		for room in rooms:
			if room.has_point(neighbor):
				return true
	return false


## Adjacent centers share an axis. Leave one open door at each corridor end.
static func _connect_rooms(grid: GridMapData, a: Rect2i, b: Rect2i) -> void:
	var step := (b.get_center() - a.get_center()).sign()
	var cell := a.get_center()
	while a.has_point(cell):
		cell += step
	while not b.has_point(cell):
		var doorway := a.has_point(cell - step) or b.has_point(cell + step)
		grid.set_cell(cell, GridMapData.Cell.DOOR_OPEN if doorway else GridMapData.Cell.FLOOR)
		cell += step
