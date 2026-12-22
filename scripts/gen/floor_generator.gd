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
static func generate(
	run_seed: int,
	floor_index: int,
	with_cover: bool = true,
	currency_chance: float = RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE,
	room_mix: bool = true,
	secret_chance: float = 0.0
) -> FloorData:
	assert(floor_index >= 1 and floor_index <= 10)
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"dungeon")

	# Two rooms per row. Each new pair connects to the previous pair on one side.
	var rows := 3 + floori((floor_index - 1) / 3.0)
	var data := FloorData.new()
	data.room_mix = room_mix
	data.grid = GridMapData.new(Vector2i(COLUMNS, rows) * PITCH)
	var width_bag: Array[int] = []
	var height_bag: Array[int] = []
	for row in rows:
		for column in COLUMNS:
			var center := Vector2i(column, row) * PITCH + Vector2i(MAX_ROOM_RADIUS + 1, MAX_ROOM_RADIUS + 1)
			var radius: Vector2i
			if room_mix:
				var avoid: Array[Vector2i] = []
				if column > 0:
					avoid.append(data.rooms[-1].size)
				if row > 0:
					avoid.append(data.rooms[-COLUMNS].size)
				radius = _mixed_radius(rng, width_bag, height_bag, avoid)
			else:
				# Saves from before #229 rebuild their floor with the original independent rolls.
				radius = Vector2i(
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
	_choose_currency_room(data, service.stream(&"currency_miniboss"), currency_chance)
	if with_cover and floor_index >= 3:
		_place_cover(data, floor_index, service.stream(&"cover"))
	if floor_index >= 3 and secret_chance > 0.0:
		_choose_secret_room(data, service.stream(&"secret_miniboss"), secret_chance)
	service.free()
	return data


## Draws a room radius from shuffled bags holding every allowed radius equally often,
## so each floor shows small, medium and large sides. Prefers a width and height pair
## whose room size differs from the already placed neighbors in `avoid`.
static func _mixed_radius(
	rng: RandomNumberGenerator, width_bag: Array[int], height_bag: Array[int], avoid: Array[Vector2i]
) -> Vector2i:
	if width_bag.is_empty():
		_refill_bag(rng, width_bag)
	if height_bag.is_empty():
		_refill_bag(rng, height_bag)
	var options := _radius_options(width_bag, height_bag, avoid)
	if options.is_empty():
		# Only matching sizes are left; top up so a different size becomes available.
		_refill_bag(rng, width_bag)
		_refill_bag(rng, height_bag)
		options = _radius_options(width_bag, height_bag, avoid)
	var pick := options[rng.randi_range(0, options.size() - 1)]
	var radius := Vector2i(width_bag[pick.x], height_bag[pick.y])
	width_bag.remove_at(pick.x)
	height_bag.remove_at(pick.y)
	return radius


## Bag index pairs whose room size is not in `avoid`.
static func _radius_options(
	width_bag: Array[int], height_bag: Array[int], avoid: Array[Vector2i]
) -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	for i in width_bag.size():
		for j in height_bag.size():
			var size := Vector2i(width_bag[i], height_bag[j]) * 2 + Vector2i.ONE
			if not size in avoid:
				options.append(Vector2i(i, j))
	return options


## Appends two shuffled copies of every allowed radius, using the seeded stream.
static func _refill_bag(rng: RandomNumberGenerator, bag: Array[int]) -> void:
	var fresh: Array[int] = []
	for copy in 2:
		for radius in range(MIN_ROOM_RADIUS, MAX_ROOM_RADIUS + 1):
			fresh.append(radius)
	for i in range(fresh.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held := fresh[i]
		fresh[i] = fresh[j]
		fresh[j] = held
	bag.append_array(fresh)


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


## Returns dead-end rooms off the required route eligible to hold a currency miniboss.
static func eligible_currency_rooms(data: FloorData) -> Array[Rect2i]:
	return _currency_room_candidates(data)["rooms"]


## Only dead ends off the required route are optional. Generated corridors
## always meet a room at the midpoint of one side.
static func _choose_currency_room(
	data: FloorData,
	rng: RandomNumberGenerator,
	currency_chance: float = RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE
) -> void:
	if not _roll_currency_chance(rng, currency_chance):
		return
	var found := _currency_room_candidates(data)
	var candidates: Array[Rect2i] = found["rooms"]
	var doors: Array[Vector2i] = found["doors"]
	if not candidates.is_empty():
		var pick := rng.randi_range(0, candidates.size() - 1)
		data.currency_room = candidates[pick]
		data.currency_door = doors[pick]


static func _choose_secret_room(data: FloorData, rng: RandomNumberGenerator, chance: float) -> void:
	if rng.randi_range(0, 99) >= roundi(chance * 100):
		return
	var found := _currency_room_candidates(data)
	var rooms: Array[Rect2i] = found.rooms
	var doors: Array[Vector2i] = found.doors
	var used := rooms.find(data.currency_room)
	if used >= 0:
		rooms.remove_at(used)
		doors.remove_at(used)
	if not rooms.is_empty():
		var pick := rng.randi_range(0, rooms.size() - 1)
		data.secret_room = rooms[pick]
		data.secret_door = doors[pick]


static func _roll_currency_chance(rng: RandomNumberGenerator, chance: float) -> bool:
	# Uses one draw on the stream; bit 0 matches randi_range(0, 1) so chance == 0.5
	# reproduces the exact legacy 50% coin flip while staying monotonic for higher chances.
	var raw := rng.randi()
	var bit := raw & 1
	var frac := float(raw >> 1) / 2147483648.0
	var roll := (frac * 0.5) if bit == 1 else (0.5 + frac * 0.5)
	return roll < chance


static func _currency_room_candidates(data: FloorData) -> Dictionary:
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
	return {"rooms": candidates, "doors": doors}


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
