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
## Emitted whenever a Charged Shot starts or stops being held.
signal charging_changed(active: bool)

var ranged_aiming := false
## True while the knight holds a Charged Shot (needs the charged_shot upgrade). While held,
## turning costs AP as usual and keeps the charge, waiting keeps it, and movement needs Mobile Charge. Melee,
## utility, potion and interaction presses are refused without spending AP.
var charging := false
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


func set_charging(active: bool) -> void:
	if charging == active:
		return
	charging = active
	charging_changed.emit(charging)


## Whether the ranged button charges instead of opening aim mode.
func has_charged_shot() -> bool:
	return (
		_attacks != null and _turns != null and _turns.upgrades != null
		and _turns.upgrades.level(&"charged_shot") > 0
	)


func _charge_blocks_movement() -> bool:
	return charging and (_turns.upgrades == null or _turns.upgrades.level(&"mobile_charge") == 0)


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
	set_charging(false)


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
	if _charge_blocks_movement() or (charging and cell == _player.cell):
		return false
	if cell == _player.cell and own_tile_handler.is_valid() and _turns.is_waiting_for_player():
		if own_tile_handler.call():
			return true
	if ranged_aiming:
		if _attacks == null or not _attacks.get_ranged_cone_cells().has(cell):
			return false
		if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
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
			if _charge_blocks_movement():
				return true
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
	elif charging and (
		event.is_action_pressed(GameActions.MELEE)
		or event.is_action_pressed(GameActions.UTILITY)
		or event.is_action_pressed(GameActions.DRINK_POTION)
	):
		return true
	elif event.is_action_pressed(GameActions.MELEE):
		set_ranged_aiming(false, true)
		if _attacks != null:
			_attacks.try_melee()
		else:
			_turns.submit_action(TurnAction.melee())
	elif event.is_action_pressed(GameActions.RANGED):
		if has_charged_shot():
			_press_charged_shot()
		elif _attacks != null:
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
		if charging:
			_turns.submit_action(TurnAction.wait())
		elif not (_interaction_handler.is_valid() and _interaction_handler.call()):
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


## First press starts the charge for free; the next press releases it along the facing.
func _press_charged_shot() -> void:
	if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
		return
	set_ranged_aiming(false, true)
	if not charging:
		set_charging(true)
		return
	set_charging(false)
	_attacks.try_charged_release()
