class_name Grenadier
extends DamageableEntity
## Ranged lobber enemy with four hazard-matched grenade types (electric, fire,
## vacuum, acid). Throws over cover and enemies up to Manhattan range 5 without
## needing to share a row or column, then spends its next 5 turns surviving.

enum Type { ELECTRIC, FIRE, VACUUM, ACID }

signal woke_up(unit: Grenadier)
signal moved(unit: Grenadier, from_cell: Vector2i, to_cell: Vector2i)
signal acid_spawned(cells: Array[Vector2i])
signal grenade_landed(grenade_type: Type, cells: Array[Vector2i])

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const _NO_CELL := Vector2i(-1, -1)
const _TYPE_NAMES := {
	Type.ELECTRIC: "electric",
	Type.FIRE: "fire",
	Type.VACUUM: "vacuum",
	Type.ACID: "acid",
}

var grenade_type: Type = Type.ELECTRIC
var facing := Facing.Dir.SOUTH
var awake := false
var cooldown := 0
var attack: TelegraphedAttack

var _grid: GridMapData
var _player: PlayerState
var _board: TelegraphBoard
var _turns_ref: WeakRef
var _interrupted := false
var _target_cell := _NO_CELL
var _throw_origin := _NO_CELL
var _due_turn := -1
var _has_acid_seed := false
var _acid_seed := 0


func _delay_grenade() -> void:
	if attack.is_active():
		_due_turn += 1


func _init(
	start: Vector2i,
	grid: GridMapData,
	player: PlayerState,
	board: TelegraphBoard,
	type: Type = Type.ELECTRIC,
	acid_seed: Variant = null
) -> void:
	super(start, CombatConfig.GRENADIER_HP)
	grenade_type = type
	_grid = grid
	_player = player
	_board = board
	if acid_seed is int:
		_has_acid_seed = true
		_acid_seed = acid_seed
	attack = TelegraphedAttack.new(board, self)
	frozen_turn_skipped.connect(_delay_grenade)
	died.connect(_on_died)


static func type_name(type: Type) -> String:
	return _TYPE_NAMES.get(type, "electric")


static func type_from_name(raw: String) -> int:
	for key: Type in _TYPE_NAMES:
		if _TYPE_NAMES[key] == raw:
			return key
	return -1


static func floor_acid_seed(run_seed: int, floor_index: int) -> int:
	return ("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0)


func register_with(turns: TurnManager) -> bool:
	if turns == null:
		return false
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


func blocks_cell(target: Vector2i) -> bool:
	return is_alive() and cell == target


func alert_from_ally() -> void:
	if is_alive() and not awake:
		awake = true
		woke_up.emit(self)


func on_shoved() -> void:
	_interrupted = not awake
	if CombatConfig.SHOVE_CANCELS_WARNING and attack.is_active():
		cancel_grenade()
		_interrupted = true


func cancel_grenade() -> void:
	attack.cancel()
	_target_cell = _NO_CELL
	_throw_origin = _NO_CELL
	_due_turn = -1


## Bresenham sight matching BasicDemon.has_line_of_sight, except throws arc over
## pillars, crates (grid.cover), and other enemies. Walls and closed doors block.
static func has_throw_sight(grid: GridMapData, from: Vector2i, to: Vector2i) -> bool:
	if from == to:
		return true
	var x0 := from.x
	var y0 := from.y
	var x1 := to.x
	var y1 := to.y
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy

	while true:
		var current := Vector2i(x0, y0)
		if current != from and current != to:
			if _blocks_throw_sight(grid, current):
				return false
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy
	return true


static func _blocks_throw_sight(grid: GridMapData, query_cell: Vector2i) -> bool:
	if grid.cover.has(query_cell):
		return false
	var type := grid.get_cell(query_cell)
	return type == GridMapData.Cell.WALL or type == GridMapData.Cell.DOOR_CLOSED


func take_turn(turn: int) -> void:
	if _interrupted:
		_interrupted = false
		return
	if not is_alive() or _grid == null or _player == null:
		return

	if attack.is_active() and turn >= _due_turn:
		_resolve_grenade(turn)
		# Resolving a warning ends the turn (#240): the cooldown still ticks,
		# but the grenadier never moves after its grenade lands.
		if cooldown > 0:
			cooldown -= 1
		return

	if not awake:
		if not has_throw_sight(_grid, cell, _player.cell):
			return
		awake = true
		woke_up.emit(self)

	if cooldown > 0:
		cooldown -= 1
		_step_survival()
		return

	var dist := NoiseBus.manhattan_distance(cell, _player.cell)
	if dist <= 1:
		_step_survival()
		return

	if _can_throw():
		_throw_grenade(turn)
		return

	# Move, then act (#240): a step into range and sight throws this same turn.
	if _step_to_range() and is_alive() and _can_throw():
		_throw_grenade(turn)


## True when no grenade is in flight and the knight is in range and throwing sight.
func _can_throw() -> bool:
	return (
		not attack.is_active()
		and NoiseBus.manhattan_distance(cell, _player.cell) <= CombatConfig.GRENADIER_RANGE
		and has_throw_sight(_grid, cell, _player.cell)
	)


func _throw_grenade(turn: int) -> void:
	var target := _player.cell
	var marked := _target_cells_for(target)
	if marked.is_empty():
		return
	_face_toward(target - cell)
	_target_cell = target
	_throw_origin = cell
	_due_turn = turn + CombatConfig.DEFAULT_WARNING_TURNS
	attack.begin(cell, marked, CombatConfig.GRENADIER_DAMAGE_HALF_HEARTS, turn)
	cooldown = CombatConfig.GRENADIER_COOLDOWN_TURNS


func _resolve_grenade(turn: int) -> void:
	var marked: Array[Vector2i] = _board.warning_cells(attack.get_instance_id())
	var target := _target_cell
	var origin := _throw_origin
	var due := _due_turn
	_target_cell = _NO_CELL
	_throw_origin = _NO_CELL
	_due_turn = -1
	match grenade_type:
		Type.ELECTRIC, Type.FIRE:
			attack.advance(turn, _player.cell)
			grenade_landed.emit(grenade_type, marked)
		Type.VACUUM:
			if _player.cell != target and _can_vacuum_pull(target):
				_player.cell = target
			attack.advance(turn, _player.cell)
			grenade_landed.emit(grenade_type, marked)
		Type.ACID:
			var acid_cells := _choose_acid_cells(marked, target, origin, due)
			attack.cancel()
			if not acid_cells.is_empty():
				acid_spawned.emit(acid_cells)
			grenade_landed.emit(grenade_type, acid_cells)


func _target_cells_for(target: Vector2i) -> Array[Vector2i]:
	match grenade_type:
		Type.ELECTRIC:
			return _electric_strip(target)
		Type.FIRE, Type.VACUUM:
			var single: Array[Vector2i] = [target]
			return single
		Type.ACID:
			return _acid_square(target)
	var fallback: Array[Vector2i] = [target]
	return fallback


func _electric_strip(target: Vector2i) -> Array[Vector2i]:
	var ns: Array[Vector2i] = _strip_along(target, Vector2i.DOWN)
	var ew: Array[Vector2i] = _strip_along(target, Vector2i.RIGHT)
	if ns.size() != ew.size():
		if ns.size() > ew.size():
			return ns
		return ew
	var delta := target - cell
	if absi(delta.y) >= absi(delta.x):
		return ns
	return ew


func _strip_along(target: Vector2i, axis: Vector2i) -> Array[Vector2i]:
	var prev := target - axis
	var next := target + axis
	var prev_open := _grid.is_open(prev)
	var next_open := _grid.is_open(next)
	if prev_open and next_open:
		var centered: Array[Vector2i] = [prev, target, next]
		return centered
	if next_open:
		var next2 := target + axis * 2
		var strip: Array[Vector2i] = [target, next]
		if _grid.is_open(next2):
			strip.append(next2)
		return strip
	if prev_open:
		var prev2 := target - axis * 2
		var strip: Array[Vector2i] = [prev, target]
		if _grid.is_open(prev2):
			strip.push_front(prev2)
		return strip
	var single: Array[Vector2i] = [target]
	return single


func _acid_square(center: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var radius := CombatConfig.GRENADIER_ACID_RADIUS
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var tile := center + Vector2i(dx, dy)
			if _can_hold_acid(tile):
				cells.append(tile)
	return cells


func _can_hold_acid(tile: Vector2i) -> bool:
	return _grid.is_walkable(tile)


func _choose_acid_cells(
	marked: Array[Vector2i], center: Vector2i, origin: Vector2i, due_turn: int
) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	var seen: Dictionary[Vector2i, bool] = {}
	for tile in marked:
		if not seen.has(tile) and _can_hold_acid(tile):
			seen[tile] = true
			candidates.append(tile)
	var count := mini(CombatConfig.GRENADIER_ACID_TILES, candidates.size())
	if count <= 0:
		return []
	var seed_value := _acid_seed
	if not _has_acid_seed:
		var tree := Engine.get_main_loop() as SceneTree
		var autoload := tree.root.get_node_or_null(^"RngService") if tree != null and tree.root != null else null
		seed_value = autoload.get_run_seed() if autoload != null else 0
	var service := RngServiceScript.new()
	service.start_run(
		("%d:%d:%d:%d:%d:%d" % [seed_value, due_turn, origin.x, origin.y, center.x, center.y])
		.sha256_buffer().decode_s64(0)
	)
	var rng := service.stream(&"acid_grenade")
	service.free()
	var chosen: Array[Vector2i] = []
	for i in count:
		var pick := rng.randi_range(i, candidates.size() - 1)
		var tile := candidates[pick]
		candidates[pick] = candidates[i]
		candidates[i] = tile
		chosen.append(tile)
	return chosen


func _can_vacuum_pull(target: Vector2i) -> bool:
	var delta := _player.cell - target
	if delta.x != 0 and delta.y != 0:
		return false
	var dist := absi(delta.x) + absi(delta.y)
	if dist < 1 or dist > CombatConfig.GRENADIER_VACUUM_PULL_RANGE:
		return false
	if not _grid.is_walkable(target) or _is_occupied_by_any_enemy(target):
		return false
	var step := delta.sign()
	for i in range(1, dist):
		if not _grid.is_open(target + step * i):
			return false
	return true


func _step_survival() -> void:
	var actors := _actors()
	var candidates: Array[Vector2i] = []
	for dir: Facing.Dir in Facing.Dir.values():
		var neighbor := cell + Facing.offset(dir)
		if (
			not _grid.is_walkable(neighbor)
			or neighbor == _player.cell
			or _occupied(neighbor, actors)
			or _grid.is_hazard_blocked_for_enemy(neighbor)
		):
			continue
		# Never walk next to the knight on purpose.
		if NoiseBus.manhattan_distance(neighbor, _player.cell) <= 1:
			continue
		candidates.append(neighbor)
	if candidates.is_empty():
		return
	# When adjacent, always step away if any safe neighbor exists.
	if NoiseBus.manhattan_distance(cell, _player.cell) > 1:
		candidates.append(cell)

	var best := candidates[0]
	var best_score := _survival_score(best, actors)
	for i in range(1, candidates.size()):
		var score := _survival_score(candidates[i], actors)
		if _score_greater(score, best_score):
			best = candidates[i]
			best_score = score
	if best != cell:
		_move_to(best)


func _survival_score(tile: Vector2i, actors: Array[Object]) -> Array[int]:
	var dist := NoiseBus.manhattan_distance(tile, _player.cell)
	var not_adjacent := 1 if dist >= 2 else 0
	var safe_dist := 1 if dist >= CombatConfig.GRENADIER_MIN_DISTANCE else 0
	var hidden := 1 if not BasicDemon.has_line_of_sight(_grid, _player.cell, tile) else 0
	var off_axis := 1 if tile.x != _player.cell.x and tile.y != _player.cell.y else 0
	var near_cover := 1 if hidden == 0 and _has_hidden_safe_neighbor(tile, actors) else 0
	return [not_adjacent, safe_dist, hidden, off_axis, near_cover, dist]


func _has_hidden_safe_neighbor(tile: Vector2i, actors: Array[Object]) -> bool:
	for dir: Facing.Dir in Facing.Dir.values():
		var next := tile + Facing.offset(dir)
		if (
			not _grid.is_walkable(next)
			or next == _player.cell
			or _occupied(next, actors)
			or _grid.is_hazard_blocked_for_enemy(next)
		):
			continue
		if NoiseBus.manhattan_distance(next, _player.cell) < CombatConfig.GRENADIER_MIN_DISTANCE:
			continue
		if not BasicDemon.has_line_of_sight(_grid, _player.cell, next):
			return true
	return false


static func _score_greater(a: Array[int], b: Array[int]) -> bool:
	for i in a.size():
		if a[i] != b[i]:
			return a[i] > b[i]
	return false


## Steps 1 tile toward the knight. Returns true only if it actually moved
## (breaking a door or staying put returns false).
func _step_to_range() -> bool:
	var actors := _actors()
	var blocked := func(tile: Vector2i) -> bool:
		return tile != _player.cell and (_occupied(tile, actors) or _grid.is_hazard_blocked_for_enemy(tile))
	var route := DoorBreaking.path(_grid, cell, {_player.cell: true}, blocked)
	if route.is_empty():
		var cross_boss := func(tile: Vector2i) -> bool:
			return tile != _player.cell and (_occupied(tile, actors) or _grid.is_hard_hazard_blocked_for_enemy(tile))
		route = DoorBreaking.path(_grid, cell, {_player.cell: true}, cross_boss)
	if route.is_empty():
		return false
	var next := route[0]
	if _grid.get_cell(next) == GridMapData.Cell.DOOR_CLOSED:
		_face_toward(next - cell)
		DoorBreaking.try_break(_grid, next)
		return false
	if next == _player.cell or NoiseBus.manhattan_distance(next, _player.cell) <= 1:
		return false
	_move_to(next)
	return true


func _move_to(next: Vector2i) -> void:
	var previous := cell
	_face_toward(next - previous)
	cell = next
	moved.emit(self, previous, cell)


func _face_toward(delta: Vector2i) -> void:
	var best_dot := -1
	for dir: Facing.Dir in Facing.Dir.values():
		var step := Facing.offset(dir)
		var dot := step.x * delta.x + step.y * delta.y
		if dot > best_dot:
			best_dot = dot
			facing = dir


func _actors() -> Array[Object]:
	if _turns_ref != null:
		var turns := _turns_ref.get_ref() as TurnManager
		if turns != null:
			return turns.get_actors()
	return []


func _occupied(target: Vector2i, actors: Array[Object]) -> bool:
	for actor in actors:
		if actor != self and actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target):
			return true
	return false


func _is_occupied_by_any_enemy(target: Vector2i) -> bool:
	if is_alive() and cell == target:
		return true
	return _occupied(target, _actors())


func _on_died() -> void:
	_target_cell = _NO_CELL
	_throw_origin = _NO_CELL
	_due_turn = -1
	if _turns_ref != null:
		var turns := _turns_ref.get_ref() as TurnManager
		if turns != null:
			turns.unregister_actor(self)


func to_dict() -> Dictionary:
	var active := attack.is_active()
	return {
		"kind": "grenadier",
		"grenade_type": type_name(grenade_type),
		"cell": [cell.x, cell.y],
		"hp": hp,
		"facing": facing,
		"interrupted": _interrupted,
		"awake": awake,
		"cooldown": cooldown,
		"target": [_target_cell.x, _target_cell.y] if active else [],
		"warning": attack.to_dict(),
	}


func restore_state(data: Dictionary, turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
	_interrupted = data.get("interrupted", false)
	cooldown = int(data.cooldown)
	var parsed_type := type_from_name(String(data.grenade_type))
	if parsed_type >= 0:
		grenade_type = parsed_type as Type
	cancel_grenade()
	var warning: Dictionary = data.warning
	if not warning.is_empty():
		attack.restore_warning(warning, turn)
		_throw_origin = Vector2i(int(warning.origin[0]), int(warning.origin[1]))
		_due_turn = int(warning.due)
		var target: Array = data.target
		_target_cell = Vector2i(int(target[0]), int(target[1]))
