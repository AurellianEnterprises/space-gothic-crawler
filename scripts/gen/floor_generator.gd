class_name FloorGenerator
extends RefCounted

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const PITCH := 9


## Generate any sector independently, without advancing or resetting live run streams.
static func generate(run_seed: int, floor_index: int) -> FloorData:
	assert(floor_index >= 1 and floor_index <= 10)
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"dungeon")
	service.free()

	# Two rooms per row. Each new pair connects to the previous pair on one side.
	var rows := 2 + floori((floor_index - 1) / 3.0)
	var data := FloorData.new()
	data.grid = GridMapData.new(Vector2i(2, rows) * PITCH)
	for row in rows:
		for column in 2:
			var center := Vector2i(column, row) * PITCH + Vector2i(4, 4)
			var radius := Vector2i(rng.randi_range(1, 3), rng.randi_range(1, 3))
			var room := Rect2i(center - radius, radius * 2 + Vector2i.ONE)
			data.rooms.append(room)
			for y in range(room.position.y, room.end.y):
				for x in range(room.position.x, room.end.x):
					data.grid.set_cell(Vector2i(x, y), GridMapData.Cell.FLOOR)
		_connect_rooms(data.grid, data.rooms[-2], data.rooms[-1])
		if row > 0:
			var next := row * 2 + rng.randi_range(0, 1)
			_connect_rooms(data.grid, data.rooms[next - 2], data.rooms[next])

	data.start_cell = data.rooms.front().get_center()
	data.elevator_cell = data.rooms.back().get_center()
	var altar := rng.randi_range(1, data.rooms.size() - 2)
	data.altar_room = data.rooms[altar]
	data.upgrade_table_room = data.rooms[data.rooms.size() - 1 - altar]
	return data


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
