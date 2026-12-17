class_name PlayerMovement
extends RefCounted
## Rules for moving and turning the player, resolved through TurnManager.
##
## - A 1-tile move or short move (up to PLAYER_SHORT_MOVE_RANGE walkable steps) costs 1 AP.
## - A standard dash (up to PLAYER_DASH_RANGE walkable steps) costs 2 AP and ends the turn.
## - Turning in place changes only the facing and costs 1 AP.
## - Blocked or unreachable moves, or a turn to the current facing, are rejected:
##   nothing changes and no AP is spent.
##
## PlayerState is updated step by step before the action is submitted, so an optional
## step handler can resolve hazards/pickups on every tile crossed and every TurnManager
## signal and actor sees the player's final cell and facing.

signal discounted_dash(origin: Vector2i, destination: Vector2i)

## TurnAction payload key holding the Facing.Dir of a MOVE or TURN.
const DIRECTION := &"direction"
## TurnAction payload key holding the Array[Vector2i] of cells entered during a MOVE.
const PATH := &"path"

var _grid: GridMapData
var _player: PlayerState
var _turns: TurnManager
var _step_handler: Callable


func _init(
	grid: GridMapData,
	player: PlayerState,
	turns: TurnManager,
	step_handler: Callable = Callable()
) -> void:
	_grid = grid
	_player = player
	_turns = turns
	_step_handler = step_handler


## Sets an optional callback called with each entered cell during a move.
## Returning false stops movement early (for death, elevator entry, or hazard pull).
func set_step_handler(handler: Callable) -> void:
	_step_handler = handler


func can_move(dir: Facing.Dir) -> bool:
	var target := Facing.cell_front(_player.cell, dir)
	return _can_enter(target, _turns.get_actors())


## Moves one cell and faces that way. Returns false if blocked or mid-turn.
func try_move(dir: Facing.Dir) -> bool:
	if not _turns.is_waiting_for_player() or not can_move(dir):
		return false
	return _execute_path([Facing.cell_front(_player.cell, dir)], false)


## Returns reachable tiles split into 1-AP short-move tiles and dash tiles,
## both ordered deterministically by BFS in N, E, S, W order.
func reachable_cells() -> Dictionary:
	var short_move: Array[Vector2i] = []
	var dash: Array[Vector2i] = []
	if _turns.action_points <= 0:
		return {"short_move": short_move, "dash": dash}
	var reach := _compute_reach()
	var dist: Dictionary = reach["dist"]
	for cell: Vector2i in reach["order"]:
		var steps: int = dist[cell]
		if steps <= CombatConfig.PLAYER_SHORT_MOVE_RANGE:
			short_move.append(cell)
		else:
			dash.append(cell)
	return {"short_move": short_move, "dash": dash}


## Shortest walkable path (excluding start cell) to target within current AP, or empty.
func find_path(target: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if _turns.action_points <= 0 or target == _player.cell:
		return path
	var reach := _compute_reach()
	var dist: Dictionary = reach["dist"]
	if not dist.has(target):
		return path
	var parent: Dictionary = reach["parent"]
	var cursor := target
	while cursor != _player.cell:
		path.append(cursor)
		cursor = parent[cursor]
	path.reverse()
	return path


func can_move_to(target: Vector2i) -> bool:
	return not find_path(target).is_empty()


## Moves along the shortest walkable path to target. Costs 1 AP for short-move range
## and normally 2 AP for dash range. Returns false if unreachable or mid-turn.
func try_move_to(target: Vector2i) -> bool:
	if not _turns.is_waiting_for_player():
		return false
	var path := find_path(target)
	if path.is_empty():
		return false
	var is_dash := path.size() > CombatConfig.PLAYER_SHORT_MOVE_RANGE
	if is_dash and _turns.dash.ready(_turns.upgrades):
		_turns.dash.consume()
		return _execute_path(path, false, true)
	return _execute_path(path, is_dash)


## Turns in place. Returns false if already facing that way or mid-turn.
func try_turn(dir: Facing.Dir) -> bool:
	if not _turns.is_waiting_for_player() or dir == _player.facing:
		return false
	_player.facing = dir
	return _turns.submit_action(TurnAction.turn({DIRECTION: dir}))


func _can_enter(cell: Vector2i, actors: Array[Object]) -> bool:
	if not _grid.is_walkable(cell) or _grid.cover.has(cell):
		return false
	for actor in actors:
		if actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", cell):
			return false
	return true


func _max_steps_for_ap() -> int:
	if _turns.action_points >= CombatConfig.PLAYER_ACTION_POINTS or _turns.dash.ready(_turns.upgrades):
		return maxi(CombatConfig.PLAYER_SHORT_MOVE_RANGE, CombatConfig.PLAYER_DASH_RANGE)
	return CombatConfig.PLAYER_SHORT_MOVE_RANGE


func _compute_reach() -> Dictionary:
	var origin := _player.cell
	var max_steps := _max_steps_for_ap()
	var actors := _turns.get_actors()
	var dist: Dictionary[Vector2i, int] = {origin: 0}
	var parent: Dictionary[Vector2i, Vector2i] = {}
	var order: Array[Vector2i] = []
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		var steps := dist[current]
		if steps >= max_steps:
			continue
		for dir: Facing.Dir in Facing.Dir.values():
			var next := current + Facing.offset(dir)
			if dist.has(next) or not _can_enter(next, actors):
				continue
			dist[next] = steps + 1
			parent[next] = current
			order.append(next)
			queue.append(next)
	return {"dist": dist, "parent": parent, "order": order}


func _execute_path(path: Array[Vector2i], ends_turn: bool, discounted := false) -> bool:
	var origin := _player.cell
	var walked: Array[Vector2i] = []
	var last_dir := _player.facing
	for next_cell in path:
		last_dir = Facing.toward(next_cell - _player.cell, last_dir)
		_player.cell = next_cell
		_player.facing = last_dir
		walked.append(next_cell)
		if _step_handler.is_valid() and not bool(_step_handler.call(next_cell)):
			break
	if discounted:
		discounted_dash.emit(origin, _player.cell)
	var payload := {DIRECTION: last_dir, PATH: walked}
	if ends_turn:
		payload[TurnAction.ENDS_TURN] = true
	return _turns.submit_action(TurnAction.move(payload))
