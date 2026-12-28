class_name MinibossEncounter
extends RefCounted
## Tracks one non-final miniboss room encounter (Warden, currency guard, or secret guard):
## unspawned while pending, sealed + fire-telegraphed on knight step-in, and unsealed on death.

enum Kind { WARDEN, CURRENCY, SECRET }
enum State { PENDING, TELEGRAPHING, LOCKED, DEFEATED }

const KIND_NAMES: Dictionary[Kind, String] = {
	Kind.WARDEN: "warden",
	Kind.CURRENCY: "currency",
	Kind.SECRET: "secret",
}

var kind: Kind
var room: Rect2i
var entrances: Array[Vector2i] = []
var planned_cell: Vector2i
var state: State = State.PENDING
var enemy: Miniboss = null
## Planned index in the floor-start roster, used by seed fingerprints to verify layout stability.
var roster_index: int = -1


func _init(
	encounter_kind: Kind,
	encounter_room: Rect2i,
	encounter_entrances: Array[Vector2i],
	spawn_cell: Vector2i,
	initial_state: State = State.PENDING,
	planned_roster_index: int = -1
) -> void:
	kind = encounter_kind
	room = encounter_room
	entrances = encounter_entrances.duplicate()
	planned_cell = spawn_cell
	state = initial_state
	roster_index = planned_roster_index


static func kind_name(encounter_kind: Kind) -> String:
	return KIND_NAMES[encounter_kind]


static func kind_from_name(raw: String) -> int:
	for k: Kind in KIND_NAMES:
		if KIND_NAMES[k] == raw:
			return int(k)
	return -1


static func room_for(encounter_kind: Kind, floor_data: FloorData) -> Rect2i:
	match encounter_kind:
		Kind.WARDEN:
			return floor_data.upgrade_table_room
		Kind.CURRENCY:
			return floor_data.currency_room
		Kind.SECRET:
			return floor_data.secret_room
	return Rect2i()


## Doorway cells directly bordering `target_room`, in deterministic row-major order.
## Includes open, closed and broken doorways.
static func room_doors(grid: GridMapData, target_room: Rect2i) -> Array[Vector2i]:
	if grid == null or not target_room.has_area():
		return []
	var doors: Array[Vector2i] = []
	for y in range(target_room.position.y - 1, target_room.end.y + 1):
		for x in range(target_room.position.x - 1, target_room.end.x + 1):
			var cell := Vector2i(x, y)
			if target_room.has_point(cell):
				continue
			var type := grid.get_cell(cell)
			if (
				type != GridMapData.Cell.DOOR_OPEN
				and type != GridMapData.Cell.DOOR_CLOSED
				and type != GridMapData.Cell.DOOR_BROKEN
			):
				continue
			for dir: Facing.Dir in Facing.Dir.values():
				if target_room.has_point(cell + Facing.offset(dir)):
					doors.append(cell)
					break
	return doors


## Floor tile immediately outside `door` on the hallway side (opposite `target_room`).
static func hallway_tile_for_door(
	grid: GridMapData, target_room: Rect2i, door: Vector2i
) -> Vector2i:
	if grid == null or not target_room.has_area():
		return Vector2i(-1, -1)
	for dir: Facing.Dir in Facing.Dir.values():
		var step := Facing.offset(dir)
		if target_room.has_point(door + step):
			var outside := door - step
			if grid.is_in_bounds(outside) and not target_room.has_point(outside):
				return outside
	return Vector2i(-1, -1)


## Deterministic hallway-side tiles immediately outside every entrance of this encounter.
func hallway_skull_cells(grid: GridMapData) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for door: Vector2i in entrances:
		var outside := hallway_tile_for_door(grid, room, door)
		if outside != Vector2i(-1, -1) and not cells.has(outside):
			cells.append(outside)
	return cells


## Picks `preferred` when it is a free walkable tile inside `target_room`; otherwise picks
## the nearest free walkable room tile by Manhattan distance (row-major tie-break),
## preferring non-center tiles for Warden and currency encounters.
static func choose_spawn_cell_or_fallback(
	encounter_kind: Kind,
	target_room: Rect2i,
	grid: GridMapData,
	preferred: Vector2i,
	occupied: Dictionary
) -> Vector2i:
	if (
		target_room.has_point(preferred)
		and grid.is_walkable(preferred)
		and not occupied.has(preferred)
	):
		return preferred
	var non_center: Array[Vector2i] = []
	var all_free: Array[Vector2i] = []
	var center := target_room.get_center()
	for y in range(target_room.position.y, target_room.end.y):
		for x in range(target_room.position.x, target_room.end.x):
			var tile := Vector2i(x, y)
			if not grid.is_walkable(tile) or occupied.has(tile):
				continue
			all_free.append(tile)
			if tile != center:
				non_center.append(tile)
	var pool := all_free
	if encounter_kind != Kind.SECRET and not non_center.is_empty():
		pool = non_center
	if pool.is_empty():
		return preferred
	var best := pool[0]
	var best_dist := absi(best.x - preferred.x) + absi(best.y - preferred.y)
	for i in range(1, pool.size()):
		var tile := pool[i]
		var dist := absi(tile.x - preferred.x) + absi(tile.y - preferred.y)
		if dist < best_dist:
			best = tile
			best_dist = dist
	return best


func make_miniboss(
	spawn_cell: Vector2i, grid: GridMapData, player: PlayerState, board: TelegraphBoard
) -> Miniboss:
	var guard := Miniboss.new(spawn_cell, grid, player, board, room)
	guard.guards_currency = kind == Kind.CURRENCY
	guard.guards_secret = kind == Kind.SECRET
	return guard
