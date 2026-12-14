class_name PlayerInput
extends Node
## Converts InputMap actions into turn-system actions.
##
## The only place that does so. It can't tell keys, gestures and on-screen
## buttons apart. One press is one action; holding a key doesn't repeat it.

## Pausing isn't a turn, so it's passed on to whoever owns the pause menu.
signal pause_requested

var _player: PlayerState
var _movement: PlayerMovement
var _turns: TurnManager
var _attacks: PlayerAttacks


## Connects to the current floor. Until this is called, only pause works.
func setup(
	player: PlayerState,
	movement: PlayerMovement,
	turns: TurnManager,
	attacks: PlayerAttacks = null
) -> void:
	_player = player
	_movement = movement
	_turns = turns
	_attacks = attacks


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameActions.PAUSE):
		get_viewport().set_input_as_handled()
		pause_requested.emit()
	elif _turns != null and _submit(event):
		get_viewport().set_input_as_handled()


## Returns whether the event was one of our actions, even if the rules rejected it.
func _submit(event: InputEvent) -> bool:
	for action: StringName in GameActions.MOVES:
		if event.is_action_pressed(action):
			_movement.try_move(GameActions.MOVES[action])
			return true
	for action: StringName in GameActions.FACES:
		if event.is_action_pressed(action):
			_movement.try_turn(GameActions.FACES[action])
			return true
	if event.is_action_pressed(GameActions.TURN_LEFT):
		_movement.try_turn(Facing.turned_left(_player.facing))
	elif event.is_action_pressed(GameActions.TURN_RIGHT):
		_movement.try_turn(Facing.turned_right(_player.facing))
	elif event.is_action_pressed(GameActions.MELEE):
		if _attacks != null:
			_attacks.try_melee()
		else:
			_turns.submit_action(TurnAction.melee())
	elif event.is_action_pressed(GameActions.RANGED):
		if _attacks != null:
			_attacks.try_ranged()
		else:
			_turns.submit_action(TurnAction.ranged())
	elif event.is_action_pressed(GameActions.UTILITY):
		_turns.submit_action(TurnAction.utility())
	elif event.is_action_pressed(GameActions.WAIT_INTERACT):
		# Nothing can be interacted with yet, so this is always a wait.
		_turns.submit_action(TurnAction.wait())
	else:
		return false
	return true
