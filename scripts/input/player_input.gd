class_name PlayerInput
extends Node
## Converts InputMap actions into turn-system actions.
##
## The only place that does so. It can't tell keys, gestures and on-screen
## buttons apart. One press is one action; holding a key doesn't repeat it.

## Pausing isn't a turn, so it's passed on to whoever owns the pause menu.
signal pause_requested
## Emitted whenever ranged aim mode is toggled on or off (free, spends 0 AP).
signal ranged_aiming_changed(active: bool)
## Emitted when ranged aim mode is explicitly toggled by the player (not cleared automatically).
signal ranged_aiming_toggled(active: bool)
## Emitted whenever the dual-button ranged slot swaps between normal and charged mode.
signal charged_mode_changed(active: bool)
## Emitted when the player presses the utility back button while it is their turn.
signal utility_cycle_requested

var ranged_aiming := false
## Active mode in the dual-button ranged slot once the charged_shot upgrade is owned.
## False = normal ranged shot, true = delayed Charged Shot.
var charged_mode := false
var _tap_moving := false

var _player: PlayerState
var _movement: PlayerMovement
var _turns: TurnManager
var _attacks: PlayerAttacks
var _utility: PlayerUtility
var _interaction_handler: Callable
var _potion_handler: Callable
var own_tile_handler: Callable


func set_utility(utility: PlayerUtility) -> void:
	_utility = utility


func set_ranged_aiming(active: bool, silent: bool = false) -> void:
	if ranged_aiming == active:
		return
	ranged_aiming = active
	ranged_aiming_changed.emit(ranged_aiming)
	if not silent:
		ranged_aiming_toggled.emit(ranged_aiming)


func set_charged_mode(active: bool) -> void:
	var target := active and has_charged_shot()
	if charged_mode == target:
		return
	charged_mode = target
	charged_mode_changed.emit(charged_mode)


## Swaps the dual-button ranged slot between normal and charged mode without spending AP,
## starting a charge, or entering aim mode.
func toggle_charged_mode() -> void:
	if not has_charged_shot() or not _turns.is_waiting_for_player():
		return
	if ranged_aiming:
		set_ranged_aiming(false, true)
	set_charged_mode(not charged_mode)


## Asks for the next owned utility without spending AP, using a utility or ending the turn.
func request_utility_cycle() -> void:
	if _turns == null or not _turns.is_waiting_for_player():
		return
	utility_cycle_requested.emit()


## Whether the knight currently owns the Charged Shot upgrade.
func has_charged_shot() -> bool:
	return (
		_attacks != null and _turns != null and _turns.upgrades != null
		and _turns.upgrades.level(&"charged_shot") > 0
	)


## True while aiming in charged mode (blue cone + steady gun muzzle glow).
func is_charged_aiming() -> bool:
	return ranged_aiming and charged_mode and has_charged_shot()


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
	set_ranged_aiming(false, true)
	if not has_charged_shot():
		set_charged_mode(false)


## Sets what wait/interact tries before waiting. The handler takes no arguments and
## returns whether it used the press; if it didn't, the knight waits.
func set_interaction_handler(handler: Callable) -> void:
	_interaction_handler = handler


## Sets what pressing drink_potion runs.
func set_potion_handler(handler: Callable) -> void:
	_potion_handler = handler


## Handles a grid tile tap or click translated by TouchGestures (gameplay never reads touch events).
func try_tap_cell(cell: Vector2i) -> bool:
	if not is_processing_unhandled_input() or _turns == null:
		return false
	if cell == _player.cell and own_tile_handler.is_valid() and _turns.is_waiting_for_player():
		if own_tile_handler.call():
			return true
	if ranged_aiming:
		if _attacks == null:
			return false
		if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
			return false
		if is_charged_aiming():
			if not _attacks.get_charged_cone_cells().has(cell):
				return false
			set_ranged_aiming(false, true)
			return _attacks.try_charged_shot_at(cell)
		if not _attacks.get_ranged_cone_cells().has(cell):
			return false
		set_ranged_aiming(false, true)
		return _attacks.try_ranged_at(cell)
	if _movement == null:
		return false
	_tap_moving = true
	var moved := _movement.try_move_to(cell)
	_tap_moving = false
	return moved


## True while a tapped tile is being moved to, so listeners can tell it from a key move.
func is_tap_moving() -> bool:
	return _tap_moving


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
			set_ranged_aiming(false, true)
			_movement.try_move(GameActions.MOVES[action])
			return true
	for action: StringName in GameActions.FACES:
		if event.is_action_pressed(action):
			set_ranged_aiming(false, true)
			_movement.try_turn(GameActions.FACES[action])
			return true
	if event.is_action_pressed(GameActions.TURN_LEFT):
		set_ranged_aiming(false, true)
		_movement.try_turn(Facing.turned_left(_player.facing))
	elif event.is_action_pressed(GameActions.TURN_RIGHT):
		set_ranged_aiming(false, true)
		_movement.try_turn(Facing.turned_right(_player.facing))
	elif event.is_action_pressed(GameActions.MELEE):
		set_ranged_aiming(false, true)
		if _attacks != null:
			_attacks.try_melee()
		else:
			_turns.submit_action(TurnAction.melee())
	elif event.is_action_pressed(GameActions.RANGED_MODE):
		toggle_charged_mode()
	elif event.is_action_pressed(GameActions.UTILITY_CYCLE):
		request_utility_cycle()
	elif event.is_action_pressed(GameActions.RANGED):
		if _attacks != null:
			if ranged_aiming:
				set_ranged_aiming(false)
			elif not _turns.attacked_this_turn and _turns.is_waiting_for_player():
				set_ranged_aiming(true)
		else:
			_turns.submit_action(TurnAction.ranged())
	elif event.is_action_pressed(GameActions.UTILITY):
		set_ranged_aiming(false, true)
		if _utility != null:
			_utility.try_use()
		else:
			_turns.submit_action(TurnAction.utility())
	elif event.is_action_pressed(GameActions.WAIT_INTERACT):
		if _turns.attacked_this_turn:
			return true
		set_ranged_aiming(false, true)
		if not (_interaction_handler.is_valid() and _interaction_handler.call()):
			_turns.submit_action(TurnAction.wait())
	elif event.is_action_pressed(GameActions.DRINK_POTION):
		if _turns.attacked_this_turn:
			return true
		set_ranged_aiming(false, true)
		if _potion_handler.is_valid():
			_potion_handler.call()
	else:
		return false
	return true
