class_name PlayerMovement
extends RefCounted
## Rules for moving and turning the player, resolved through TurnManager.
##
## - A move goes one cell in the given direction and also faces the player that way.
## - Turning in place changes only the facing.
## - Both cost one action point. A blocked move, or a turn to the current facing, is
##   rejected: nothing changes and no turn is spent.
##
## PlayerState is updated before the action is submitted, so every TurnManager
## signal and every actor sees the player's new cell and facing.

## TurnAction payload key holding the Facing.Dir of a MOVE or TURN.
const DIRECTION := &"direction"

var _grid: GridMapData
var _player: PlayerState
var _turns: TurnManager


func _init(grid: GridMapData, player: PlayerState, turns: TurnManager) -> void:
	_grid = grid
	_player = player
	_turns = turns


func can_move(dir: Facing.Dir) -> bool:
	var target := Facing.cell_front(_player.cell, dir)
	if not _grid.is_walkable(target):
		return false
	for actor in _turns.get_actors():
		if actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", target):
			return false
	return true


## Moves one cell and faces that way. Returns false if blocked or mid-turn.
func try_move(dir: Facing.Dir) -> bool:
	if not _turns.is_waiting_for_player() or not can_move(dir):
		return false
	_player.cell = Facing.cell_front(_player.cell, dir)
	_player.facing = dir
	return _turns.submit_action(TurnAction.move({DIRECTION: dir}))


## Turns in place. Returns false if already facing that way or mid-turn.
func try_turn(dir: Facing.Dir) -> bool:
	if not _turns.is_waiting_for_player() or dir == _player.facing:
		return false
	_player.facing = dir
	return _turns.submit_action(TurnAction.turn({DIRECTION: dir}))
