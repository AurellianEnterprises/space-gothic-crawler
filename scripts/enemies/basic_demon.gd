class_name BasicDemon
extends DamageableEntity
## Basic melee demon enemy (v0).
##
## Starts asleep on its spawned cell and wakes when it has a clear Bresenham
## line of sight to the player (no WALL or DOOR_CLOSED in between). Once awake,
## on each turn it attacks if cardinally adjacent to the player, or otherwise
## follows a shortest BFS path (N, E, S, W order), queueing on excessive detours.
## A step that ends next to the player also attacks in the same turn (#240).
## While it also sees an awake ranged ally, it herds instead: it heads for the
## tile beside the knight on the side away from that ally (see `_herd_route`).

## Emitted once when the demon first spots the player and wakes up.
signal woke_up(demon: BasicDemon)

## Emitted when the demon steps to a new cell.
signal moved(demon: BasicDemon, from_cell: Vector2i, to_cell: Vector2i)

## Emitted when the demon attacks an adjacent player.
## `from_cell` is the demon's cell and `from_direction` is the cardinal side
## of the player the attack came from (e.g. NORTH if the demon is north of the player).
signal attacked_player(
	demon: BasicDemon,
	damage_half_hearts: int,
	from_cell: Vector2i,
	from_direction: Facing.Dir
)

const MAX_DETOUR_CELLS := 2

## Maximum extra steps a herd route may take over the direct route (-1 = no cap).
var herd_max_extra_steps: int = CombatConfig.HERD_MAX_EXTRA_STEPS

var facing: Facing.Dir = Facing.Dir.SOUTH
var _interrupted := false
var awake: bool = false

var _grid: GridMapData
var _player: PlayerState
var _turns_ref: WeakRef


func _init(
	start_cell: Vector2i,
	grid: GridMapData,
	player: PlayerState,
	turns: TurnManager = null,
	starting_hp: int = CombatConfig.BASIC_DEMON_HP,
	start_facing: Facing.Dir = Facing.Dir.SOUTH
) -> void:
	super(start_cell, starting_hp)
	_grid = grid
	_player = player
	facing = start_facing
	if turns != null:
		_turns_ref = weakref(turns)
	died.connect(_on_died)


## Registers this demon as a TurnManager actor and remembers the manager so
## death removes it from the turn order and occupancy checks see peer actors.
func register_with(turns: TurnManager) -> bool:
	if turns == null:
		return false
	_turns_ref = weakref(turns)
	return turns.register_actor(self)


## Live demons occupy their cell and block movement onto it.
func blocks_cell(target_cell: Vector2i) -> bool:
	return is_alive() and cell == target_cell


## AggroSpread hook: an ally that sees the knight alerted us; pursue as if we saw it.
func alert_from_ally() -> void:
	if is_alive() and not awake:
		awake = true
		woke_up.emit(self)


func on_shoved() -> void:
	_interrupted = not awake


## Runs this demon's turn after the player's action.
func take_turn(_turn: int) -> void:
	if _interrupted:
		_interrupted = false
		return
	if not is_alive() or _grid == null or _player == null:
		return
	if not awake:
		if not has_line_of_sight(_grid, cell, _player.cell):
			return
		awake = true
		woke_up.emit(self)

	if _try_attack(_turn):
		return
	if _try_bash_crate():
		return

	var next_cell := _find_next_step()
	if next_cell == cell:
		return
	var from_cell := cell
	facing = _dir_from_offset(next_cell - from_cell)
	if DoorBreaking.try_break(_grid, next_cell):
		return
	cell = next_cell
	moved.emit(self, from_cell, cell)
	# Move, then act (#240): a step that ends next to the knight also hits this turn.
	if is_alive():
		_try_attack(_turn)


## Attacks the knight if it is cardinally adjacent. Returns true if it attacked.
## Subclasses that reuse this movement (Carrier) override it with their own attack.
func _try_attack(_turn: int) -> bool:
	for dir: Facing.Dir in Facing.Dir.values():
		if cell + Facing.offset(dir) == _player.cell:
			facing = dir
			attacked_player.emit(
				self,
				CombatConfig.NORMAL_DEMON_DAMAGE_HALF_HEARTS,
				cell,
				Facing.opposite(dir)
			)
			return true
	return false


## Chase only (#272): bashes a crate on the straight line to the knight instead of
## stepping around it. Returns true if it bashed (the turn is spent).
func _try_bash_crate() -> bool:
	var crate := CrateBashing.crate_toward(_grid, cell, _player.cell)
	if crate == cell:
		return false
	facing = _dir_from_offset(crate - cell)
	CrateBashing.bash(_grid, crate, _crate_bash_damage())
	return true


## Half-hearts this enemy's attack deals; crate bashes deal 1.5x this.
func _crate_bash_damage() -> int:
	return CombatConfig.NORMAL_DEMON_DAMAGE_HALF_HEARTS


## Returns true if a straight Bresenham line between `from` and `to` has no
## WALL or DOOR_CLOSED cell strictly between the endpoints.
static func has_line_of_sight(grid: GridMapData, from: Vector2i, to: Vector2i) -> bool:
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
			if _blocks_sight(grid, current):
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


static func _blocks_sight(grid: GridMapData, query_cell: Vector2i) -> bool:
	var type := grid.get_cell(query_cell)
	return type == GridMapData.Cell.WALL or type == GridMapData.Cell.DOOR_CLOSED


static func _dir_from_offset(delta: Vector2i) -> Facing.Dir:
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == delta:
			return dir
	return Facing.Dir.SOUTH


func _find_next_step() -> Vector2i:
	var direct: Array[Vector2i] = []
	var has_direct := false
	var herd_route := _herd_route()
	if not herd_route.is_empty():
		if herd_max_extra_steps < 0:
			return herd_route[0]
		direct = _bfs_path(false, true)
		has_direct = true
		if direct.is_empty() or herd_route.size() <= direct.size() + herd_max_extra_steps:
			return herd_route[0]
	var avoid_boss_hazards := true
	if not has_direct:
		direct = _bfs_path(false, true)
	if direct.is_empty():
		avoid_boss_hazards = false
		direct = _bfs_path(false, false)
	if direct.is_empty():
		return cell
	for tile in direct:
		if not _is_occupied_by_other_demon(tile):
			continue
		var detour := _bfs_path(true, avoid_boss_hazards)
		if detour.is_empty() or detour.size() > direct.size() + MAX_DETOUR_CELLS:
			# Close the gap on the direct route, then wait behind the blocker.
			return cell if tile == direct[0] else direct[0]
		return detour[0]
	return direct[0]


## Herding (#170): when this demon sees the knight and an awake ranged ally,
## it heads for the tile beside the knight on the side away from that ally,
## so the knight is pushed toward the ally's firing lane. Returns an empty
## array when there is nothing to herd toward, which means "chase as usual".
func _herd_route() -> Array[Vector2i]:
	# Only plain basic demons herd; Carrier and Elite keep their own movement.
	if get_script() != BasicDemon:
		return []
	if not has_line_of_sight(_grid, cell, _player.cell):
		return []
	var ally := _visible_ranged_ally()
	if ally == null:
		return []
	var target := _herd_target(ally.cell)
	if target == _player.cell:
		return []
	var blocked := func(tile: Vector2i) -> bool:
		return (
			tile == _player.cell
			or _is_occupied_by_other_demon(tile)
			or _grid.is_hazard_blocked_for_enemy(tile)
		)
	return DoorBreaking.path(_grid, cell, {target: true}, blocked)


## First awake, living ranged unit (in turn order) this demon can see, or null.
func _visible_ranged_ally() -> RangedUnit:
	var turns := _get_turn_manager()
	if turns == null:
		return null
	for actor in turns.get_actors():
		var ranged := actor as RangedUnit
		if ranged != null and ranged.is_alive() and ranged.awake \
				and has_line_of_sight(_grid, cell, ranged.cell):
			return ranged
	return null


## The free walkable tile next to the knight that lies away from `ranged_cell`
## (first in N, E, S, W order), or the knight's own cell if there is none.
func _herd_target(ranged_cell: Vector2i) -> Vector2i:
	var away := _player.cell - ranged_cell
	for dir: Facing.Dir in Facing.Dir.values():
		var step := Facing.offset(dir)
		if step.x * away.x + step.y * away.y <= 0:
			continue
		var tile := _player.cell + step
		if (
			not _grid.is_walkable(tile)
			or _is_occupied_by_other_demon(tile)
			or _grid.is_hazard_blocked_for_enemy(tile)
		):
			continue
		return tile
	return _player.cell


## Excludes the starting cell and the knight.
func _bfs_path(avoid_demons: bool, avoid_boss_hazards: bool = true) -> Array[Vector2i]:
	var blocked := func(tile: Vector2i) -> bool:
		if tile == _player.cell:
			return false
		var hazard := (
			_grid.is_hazard_blocked_for_enemy(tile)
			if avoid_boss_hazards
			else _grid.is_hard_hazard_blocked_for_enemy(tile)
		)
		if hazard:
			return true
		return avoid_demons and _is_occupied_by_other_demon(tile)
	var route := DoorBreaking.path(_grid, cell, {_player.cell: true}, blocked)
	if not route.is_empty():
		route.pop_back()
	return route


func _is_occupied_by_other_demon(target_cell: Vector2i) -> bool:
	var turns := _get_turn_manager()
	if turns == null:
		return false
	for actor in turns.get_actors():
		if actor != self and actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target_cell):
			return true
	return false


func _get_turn_manager() -> TurnManager:
	if _turns_ref == null:
		return null
	return _turns_ref.get_ref() as TurnManager


func _on_died() -> void:
	var turns := _get_turn_manager()
	if turns != null:
		turns.unregister_actor(self)


func to_dict() -> Dictionary:
	return {
		"kind": "demon", "cell": [cell.x, cell.y], "hp": hp, "facing": facing,
		"interrupted": _interrupted,
		"awake": awake, "warning": {},
	}


func restore_state(data: Dictionary, _turn: int) -> void:
	hp = int(data.hp)
	facing = int(data.facing) as Facing.Dir
	awake = data.awake
	_interrupted = data.get("interrupted", false)
