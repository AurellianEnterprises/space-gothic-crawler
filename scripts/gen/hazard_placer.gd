class_name HazardPlacer
extends RefCounted
## Places a floor's electric-floor strips on its own "hazards" stream, so rooms, doors
## and every other placement stay the same for a seed.
##
## Strips are 2-3 cells in a straight line inside one room. Never in the start, altar,
## upgrade-table or (floor 10) beacon room, never on the elevator or an occupied cell.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")


static func place(
	data: FloorData, run_seed: int, floor_index: int, occupied: Array[Vector2i] = []
) -> Array[ElectricFloor]:
	var placed: Array[ElectricFloor] = []
	var wanted := HazardConfig.hazards_for_floor(floor_index)
	if wanted <= 0 or data == null or data.rooms.size() <= 1:
		return placed

	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"hazards")
	service.free()

	var blocked: Dictionary[Vector2i, bool] = {data.elevator_cell: true}
	for cell in occupied:
		blocked[cell] = true

	var rooms := eligible_rooms(data, floor_index)
	var unused := rooms.duplicate()
	var period := HazardConfig.electric_period()
	var phase_base := rng.randi_range(0, period - 1)
	for i in wanted:
		var room := _pick_room(data, unused, blocked, rng)
		if room == Rect2i():
			room = _pick_room(data, rooms.duplicate(), blocked, rng)
		if room == Rect2i():
			break
		unused.erase(room)
		var strips := _strips_in(data, room, blocked)
		var strip: Array[Vector2i] = strips[rng.randi_range(0, strips.size() - 1)]
		for cell in strip:
			blocked[cell] = true
		# Consecutive phases keep strips from pulsing together (period >= max strips).
		placed.append(ElectricFloor.new(strip, phase_base + i))
	return placed


## Places single-cell fire vents on a dedicated "fire_vents" stream so existing terrain,
## doors, enemies and electric strips stay identical for a seed.
static func place_fire_vents(
	data: FloorData,
	run_seed: int,
	floor_index: int,
	occupied: Array[Vector2i] = [],
	electric_floors: Array[ElectricFloor] = []
) -> Array[FireVent]:
	var placed: Array[FireVent] = []
	placed.assign(_place_single_cells(data, run_seed, floor_index, occupied, electric_floors,
			HazardConfig.fire_vents_for_floor(floor_index), &"fire_vents", FireVent))
	return placed


static func place_breaches(
	data: FloorData, run_seed: int, floor_index: int, occupied: Array[Vector2i],
	strips: Array[ElectricFloor], vents: Array[FireVent]
) -> Array[VacuumBreach]:
	var blocked := occupied.duplicate()
	# The exit must stay safe during the turn that transitions floors.
	if data != null:
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			blocked.append(data.elevator_cell + step)
	for vent in vents:
		blocked.append_array(vent.cells)
	var placed: Array[VacuumBreach] = []
	placed.assign(_place_single_cells(data, run_seed, floor_index, blocked, strips,
			HazardConfig.breaches_for_floor(floor_index), &"vacuum_breaches", VacuumBreach))
	return placed


static func place_spikes(
	data: FloorData, run_seed: int, floor_index: int, occupied: Array[Vector2i],
	strips: Array[ElectricFloor], vents: Array[FireVent], breaches: Array[VacuumBreach]
) -> Array[SpikeTrap]:
	var blocked := occupied.duplicate()
	for vent in vents:
		blocked.append_array(vent.cells)
	for breach in breaches:
		blocked.append_array(breach.cells)
	var placed: Array[SpikeTrap] = []
	placed.assign(_place_single_cells(data, run_seed, floor_index, blocked, strips,
			HazardConfig.spikes_for_floor(floor_index), &"spikes", SpikeTrap))
	return placed


## Places at most one dormant switch hazard and its console on a dedicated "switch_hazards"
## stream, after every other floor-start placement, so earlier layouts stay identical for a seed.
## `occupied` holds floor-start actor and chest cells; `hazards` the floor's other hazards.
static func place_switch(
	data: FloorData, run_seed: int, floor_index: int, occupied: Array[Vector2i],
	hazards: Array[Hazard]
) -> SwitchHazard:
	if floor_index < HazardConfig.SWITCH_MIN_FLOOR or data == null or data.rooms.size() <= 1:
		return null
	var blocked: Dictionary[Vector2i, bool] = {data.start_cell: true, data.elevator_cell: true}
	for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		blocked[data.elevator_cell + step] = true
	for cell in occupied:
		blocked[cell] = true
	for hazard in hazards:
		for cell in hazard.cells:
			blocked[cell] = true
	var beacon := BossSpawner.beacon_room(data) if floor_index == CombatConfig.BOSS_FLOOR else Rect2i()
	var options: Array[Array] = []
	for room in eligible_rooms(data, floor_index):
		if (beacon.has_area() and room == beacon) or room == data.currency_room:
			continue
		for strip: Array[Vector2i] in _strips_in(data, room, blocked):
			for console in _console_cells(data, room, blocked, strip):
				options.append([strip, console])
	if options.is_empty():
		return null
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"switch_hazards")
	service.free()
	var pick: Array = options[rng.randi_range(0, options.size() - 1)]
	var tiles: Array[Vector2i] = pick[0]
	return SwitchHazard.new(tiles, pick[1])


## Places at most one moving sawblade on a dedicated "sawblades" stream, after the switch hazard,
## so every earlier layout stays identical for a seed. The track is a straight 2-4 cell run of
## open floor either in a large eligible room or in a corridor (floor outside every room).
## The blade never blocks movement, so it can never cut off the elevator.
## `occupied` holds floor-start actor and chest cells; `hazards` the floor's other hazards.
## Potions are not avoided: picking one up changes the saved list, and a blade over one is harmless.
static func place_sawblade(
	data: FloorData, run_seed: int, floor_index: int, occupied: Array[Vector2i],
	hazards: Array[Hazard]
) -> MovingHazard:
	if floor_index < HazardConfig.SAWBLADE_MIN_FLOOR or data == null or data.rooms.size() <= 1:
		return null
	var blocked: Dictionary[Vector2i, bool] = {data.start_cell: true, data.elevator_cell: true}
	for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		blocked[data.elevator_cell + step] = true
	for cell in occupied:
		blocked[cell] = true
	for hazard in hazards:
		for cell in hazard.cells:
			blocked[cell] = true
		if hazard is SwitchHazard:
			blocked[hazard.console] = true
	var beacon := BossSpawner.beacon_room(data) if floor_index == CombatConfig.BOSS_FLOOR else Rect2i()
	var areas: Array[Rect2i] = []
	for room in eligible_rooms(data, floor_index):
		if (beacon.has_area() and room == beacon) or room == data.currency_room:
			continue
		if room.get_area() >= HazardConfig.SAWBLADE_MIN_ROOM_AREA:
			areas.append(room)
	var options: Array[Array] = []
	for y in data.grid.size.y:
		for x in data.grid.size.x:
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				for length in range(HazardConfig.SAWBLADE_MIN_TRACK, HazardConfig.SAWBLADE_MAX_TRACK + 1):
					var track := _sawblade_track(data, Vector2i(x, y), step, length, blocked, areas)
					if not track.is_empty():
						options.append(track)
	if options.is_empty():
		return null
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"sawblades")
	service.free()
	var tiles: Array[Vector2i] = []
	tiles.assign(options[rng.randi_range(0, options.size() - 1)])
	var start := rng.randi_range(0, tiles.size() - 1)
	return MovingHazard.new(tiles, start, 1 if rng.randi_range(0, 1) == 0 else -1)


## A straight run of open floor that lies wholly inside one of `areas` or wholly in corridors,
## or an empty array.
static func _sawblade_track(
	data: FloorData, origin: Vector2i, step: Vector2i, length: int,
	blocked: Dictionary[Vector2i, bool], areas: Array[Rect2i]
) -> Array[Vector2i]:
	var track: Array[Vector2i] = []
	var area := _room_at(data, origin)
	if area.has_area() and not areas.has(area):
		return track
	for n in length:
		var cell := origin + step * n
		if blocked.has(cell) or data.grid.get_cell(cell) != GridMapData.Cell.FLOOR:
			return []
		if _room_at(data, cell) != area:
			return []
		track.append(cell)
	return track


## The room containing `cell`, or an empty rect for corridor cells.
static func _room_at(data: FloorData, cell: Vector2i) -> Rect2i:
	for room in data.rooms:
		if room.has_point(cell):
			return room
	return Rect2i()


## Open floor cells next to either end of the strip, in a fixed order.
static func _console_cells(
	data: FloorData, room: Rect2i, blocked: Dictionary[Vector2i, bool], strip: Array[Vector2i]
) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for end in [strip[0], strip[strip.size() - 1]]:
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var cell: Vector2i = end + step
			if strip.has(cell) or cells.has(cell) or blocked.has(cell) or not room.has_point(cell):
				continue
			if data.grid.get_cell(cell) != GridMapData.Cell.FLOOR:
				continue
			cells.append(cell)
	return cells


static func _place_single_cells(
	data: FloorData, run_seed: int, floor_index: int, occupied: Array[Vector2i],
	electric_floors: Array[ElectricFloor], wanted: int, stream: StringName, kind: GDScript
) -> Array[Hazard]:
	var placed: Array[Hazard] = []
	if wanted <= 0 or data == null or data.rooms.size() <= 1:
		return placed

	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(stream)
	service.free()

	var blocked: Dictionary[Vector2i, bool] = {
		data.start_cell: true,
		data.elevator_cell: true,
	}
	for cell in occupied:
		blocked[cell] = true
	for strip in electric_floors:
		for cell in strip.cells:
			blocked[cell] = true

	var beacon := BossSpawner.beacon_room(data) if floor_index == CombatConfig.BOSS_FLOOR else Rect2i()
	var rooms: Array[Rect2i] = []
	for room in eligible_rooms(data, floor_index):
		if beacon.has_area() and room == beacon:
			continue
		rooms.append(room)
	var unused := rooms.duplicate()
	var period := HazardConfig.fire_vent_period()
	var phase_base := rng.randi_range(0, period - 1)
	for i in wanted:
		var room := _pick_vent_room(data, unused, blocked, rng)
		if room == Rect2i():
			room = _pick_vent_room(data, rooms.duplicate(), blocked, rng)
		if room == Rect2i():
			break
		unused.erase(room)
		var cells := _vent_cells_in(data, room, blocked)
		var cell: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		blocked[cell] = true
		placed.append(kind.new(cell, phase_base + i))
	return placed


## Cells taken at floor start: the initial roster and the demonstration demon. Saves rebuild
## the same list, so placement never depends on where actors moved later.
static func floor_start_occupied(
	enemies: Array[DamageableEntity], demo: DemonstrationDemon, demon_packs: bool = true
) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for enemy in enemies:
		if not enemy is Elite and (demon_packs or not enemy is Grenadier) and not enemy is SlowSwipe:
			cells.append(enemy.cell)
	if demo != null:
		cells.append(demo.cell)
	return cells


static func eligible_rooms(data: FloorData, floor_index: int) -> Array[Rect2i]:
	var rooms: Array[Rect2i] = []
	for index in range(1, data.rooms.size()):
		var room := data.rooms[index]
		if room == data.altar_room or room == data.upgrade_table_room:
			continue
		if floor_index == CombatConfig.BOSS_FLOOR and index == data.rooms.size() - 1:
			continue
		rooms.append(room)
	return rooms


static func _pick_room(
	data: FloorData, candidates: Array[Rect2i], blocked: Dictionary[Vector2i, bool],
	rng: RandomNumberGenerator
) -> Rect2i:
	var open: Array[Rect2i] = []
	for room in candidates:
		if not _strips_in(data, room, blocked).is_empty():
			open.append(room)
	if open.is_empty():
		return Rect2i()
	return open[rng.randi_range(0, open.size() - 1)]


## Every straight 2-3 cell run inside the room avoiding blocked cells, in a fixed order.
static func _strips_in(
	data: FloorData, room: Rect2i, blocked: Dictionary[Vector2i, bool]
) -> Array[Array]:
	var strips: Array[Array] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				for length in range(HazardConfig.STRIP_MIN_LENGTH, HazardConfig.STRIP_MAX_LENGTH + 1):
					var strip: Array[Vector2i] = []
					for n in length:
						var cell := Vector2i(x, y) + step * n
						if not room.has_point(cell) or blocked.has(cell):
							break
						if data.grid.get_cell(cell) != GridMapData.Cell.FLOOR:
							break
						strip.append(cell)
					if strip.size() == length:
						strips.append(strip)
	return strips


static func _pick_vent_room(
	data: FloorData, candidates: Array[Rect2i], blocked: Dictionary[Vector2i, bool],
	rng: RandomNumberGenerator
) -> Rect2i:
	var open: Array[Rect2i] = []
	for room in candidates:
		if not _vent_cells_in(data, room, blocked).is_empty():
			open.append(room)
	if open.is_empty():
		return Rect2i()
	return open[rng.randi_range(0, open.size() - 1)]


static func _vent_cells_in(
	data: FloorData, room: Rect2i, blocked: Dictionary[Vector2i, bool]
) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var cell := Vector2i(x, y)
			if blocked.has(cell):
				continue
			if data.grid.get_cell(cell) != GridMapData.Cell.FLOOR:
				continue
			cells.append(cell)
	return cells
