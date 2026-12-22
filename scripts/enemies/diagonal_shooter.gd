class_name DiagonalShooter
extends RangedUnit
## A ranged enemy that fires only along the four diagonals, like a chess bishop.
## It wakes, investigates and patrols like RangedUnit, but aims and positions on
## diagonals and stays off the knight's row and column so a straight shot misses it.

const RngServiceScript := preload("res://scripts/core/rng_service.gd")
const DIAGONALS: Array[Vector2i] = [
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1),
]
## Closest diagonal distance it moves to; it still fires from one step if the knight closes in.
const PREFERRED_MIN_STEPS := 2


func _init(start: Vector2i, grid: GridMapData, player: PlayerState, board: TelegraphBoard) -> void:
	super(start, grid, player, board, CombatConfig.DIAGONAL_SHOOTER_HP)
	attack.style = TelegraphBoard.Style.DIAGONAL


## One diagonal shooter per floor from DIAGONAL_SHOOTER_FIRST_FLOOR, on its own "diagonal"
## stream. Called after the floor's other spawns, hazards and pickups so none of them move.
static func spawn(
	floor_data: FloorData, run_seed: int, floor_index: int, player: PlayerState,
	board: TelegraphBoard, taken: Array[Vector2i]
) -> DiagonalShooter:
	if floor_index < CombatConfig.DIAGONAL_SHOOTER_FIRST_FLOOR:
		return null
	var candidates := EnemySpawner._collect_candidates(floor_data)
	for tile in taken:
		candidates.erase(tile)
	if candidates.is_empty():
		return null
	var service := RngServiceScript.new()
	service.start_run(("%d:%d" % [run_seed, floor_index]).sha256_buffer().decode_s64(0))
	var rng := service.stream(&"diagonal")
	service.free()
	var start := candidates[rng.randi_range(0, candidates.size() - 1)]
	return DiagonalShooter.new(start, floor_data.grid, player, board)


## Every cell already used when a fresh floor finishes placing spawns, hazards and pickups.
static func floor_start_taken(
	player_cell: Vector2i, enemies: Array[DamageableEntity], demo: DemonstrationDemon,
	hazards: Array, chests: Array[TreasureChest], potions: Array[HealingPotion]
) -> Array[Vector2i]:
	var taken: Array[Vector2i] = [player_cell]
	for enemy in enemies:
		taken.append(enemy.cell)
	for hazard: Hazard in hazards:
		taken.append_array(hazard.cells)
	for chest in chests:
		taken.append(chest.cell)
	for potion in potions:
		taken.append(potion.cell)
	if demo != null:
		taken.append(demo.cell)
	return taken


## Cells a shot from origin travels through along a diagonal step. It stops before a wall,
## closed door or cover, before squeezing between two solid corners, and before the first
## enemy (the knight's own cell never stops it).
func lane_from(origin: Vector2i, step: Vector2i, actors: Array[Object]) -> Array[Vector2i]:
	var lane: Array[Vector2i] = []
	var at := origin
	for i in CombatConfig.DIAGONAL_SHOOTER_RANGE:
		var next := at + step
		if not _shot_passes(at, next, actors):
			break
		lane.append(next)
		at = next
	return lane


## True if a shot at `at` can carry on into the diagonal neighbor `next`.
func _shot_passes(at: Vector2i, next: Vector2i, actors: Array[Object]) -> bool:
	if not _grid.is_open(next):
		return false
	if not _grid.is_open(Vector2i(next.x, at.y)) and not _grid.is_open(Vector2i(at.x, next.y)):
		return false
	return next == _player.cell or not _blocked_by_other(next, actors)


## Rechecks the locked lane at impact: an enemy or a closed door that moved into the lane
## after the warning stops the shot there, so only the unobstructed prefix can hit.
func _shot_reaches_player() -> bool:
	var actors := _actors()
	var at := attack.origin()
	for next in attack.lane_cells():
		if not _shot_passes(at, next, actors):
			return false
		if next == _player.cell:
			return true
		at = next
	return false


func _try_fire(turn: int) -> bool:
	var delta := _player.cell - cell
	if delta.x == 0 or absi(delta.x) != absi(delta.y):
		return false
	if absi(delta.x) > CombatConfig.DIAGONAL_SHOOTER_RANGE:
		return false
	var step := delta.sign()
	var lane := lane_from(cell, step, _actors())
	if not lane.has(_player.cell):
		return false
	# Facing has no diagonals; turn toward the vertical half of the shot.
	_face(Vector2i(0, step.y))
	attack.begin(cell, lane, CombatConfig.DIAGONAL_SHOOTER_DAMAGE_HALF_HEARTS, turn)
	return true


## Free cells on the knight's diagonals, within range, that have a clear shot at the knight.
func firing_cells(actors: Array[Object]) -> Dictionary:
	var goals := {}
	for step in DIAGONALS:
		for k in range(PREFERRED_MIN_STEPS, CombatConfig.DIAGONAL_SHOOTER_RANGE + 1):
			var tile: Vector2i = _player.cell + step * k
			if not _grid.is_walkable(tile) or _blocked_by_other(tile, actors):
				continue
			if lane_from(tile, -step, actors).has(_player.cell):
				goals[tile] = true
	return goals


## Walks toward the nearest firing cell, avoiding the knight's row and column when it can.
func _choose_step(distance: int) -> Vector2i:
	var actors := _actors()
	var goals := firing_cells(actors)
	if goals.has(cell):
		return cell
	if goals.is_empty():
		return super(distance)
	var knight := _player.cell
	var route := _route_to_goals(goals, actors, knight, true)
	if route.is_empty():
		route = _route_to_goals(goals, actors, knight, false)
	if route.is_empty():
		return super(distance)
	return route[0]


func _route_to_goals(
	goals: Dictionary, actors: Array[Object], knight: Vector2i, avoid_boss_hazards: bool
) -> Array[Vector2i]:
	var off_lines := func(tile: Vector2i) -> bool:
		var hazard := (
			_grid.is_hazard_blocked_for_enemy(tile)
			if avoid_boss_hazards
			else _grid.is_hard_hazard_blocked_for_enemy(tile)
		)
		return (
			tile.x == knight.x
			or tile.y == knight.y
			or _blocked_by_other(tile, actors)
			or hazard
		)
	var route := DoorBreaking.path(_grid, cell, goals, off_lines)
	if route.is_empty():
		var any_route := func(tile: Vector2i) -> bool:
			var hazard := (
				_grid.is_hazard_blocked_for_enemy(tile)
				if avoid_boss_hazards
				else _grid.is_hard_hazard_blocked_for_enemy(tile)
			)
			return tile == knight or _blocked_by_other(tile, actors) or hazard
		route = DoorBreaking.path(_grid, cell, goals, any_route)
	return route


func _blocked_by_other(tile: Vector2i, actors: Array[Object]) -> bool:
	return tile != cell and _occupied(tile, actors)


func to_dict() -> Dictionary:
	var data := super()
	data.kind = "diagonal"
	return data
