class_name TurnManager
extends RefCounted
## Deterministic, event-driven core of the turn loop.
##
## Implemented as a plain RefCounted class (not an autoload Node) so it has no
## _process or _physics_process callbacks, stays completely idle between player
## inputs, and can be instantiated cleanly per floor/run or in unit tests.
##
## Lifecycle when the last action point is spent:
##   1. Turn counter increments (1, 2, 3, ...).
##   2. turn_started(turn) emits.
##   3. player_acted(action) emits.
##   4. Each registered actor receives take_turn(turn) in registration order.
##   5. actors_finished(turn) emits (e.g. delayed charged shots resolve here).
##   6. Points refill and turn_ended(turn) emits.
##
## Lifecycle for a free action or an action leaving points available:
##   - player_acted(action) emits; the turn counter does not advance,
##     turn_started / turn_ended do not emit, and registered actors do not act.

signal turn_started(turn: int)
signal player_acted(action: TurnAction)
signal turn_end_deferred(turn: int)
signal actors_finished(turn: int)
signal turn_ended(turn: int)

var action_points := CombatConfig.PLAYER_ACTION_POINTS
var upgrades: RunUpgrades
var dash := DashAbility.new()
var attacked_this_turn := false
var pinned := false
var paused := false
## Optional predicate checked after actors finish. When it returns true, submit_action pauses
## before actors_finished/turn_ended (keeping is_waiting_for_player() false) until finish_turn().
var defer_turn_end: Callable
var _turn: int = 0
var _is_resolving: bool = false
var _turn_end_pending: bool = false
var _actors: Array[Object] = []


## Returns the current turn count (0 before the first completed turn).
func get_turn() -> int:
	return _turn


## Restores a completed turn count and the points available for the next input.
func set_turn(turn: int, points: int = CombatConfig.PLAYER_ACTION_POINTS) -> bool:
	if _is_resolving or turn < 0 or points < 1 or points > CombatConfig.PLAYER_ACTION_POINTS:
		return false
	_turn = turn
	pinned = false
	action_points = points
	return true


## Returns true when idle and ready to accept the next player action.
func is_waiting_for_player() -> bool:
	return not paused and not _is_resolving


## Returns true while a turn has run actor turns and is waiting for finish_turn().
func has_pending_turn_end() -> bool:
	return _turn_end_pending


## Completes a deferred turn end: emits actors_finished, refills AP, and emits turn_ended.
func finish_turn() -> bool:
	if not _turn_end_pending:
		return false
	_turn_end_pending = false
	_complete_turn()
	_is_resolving = false
	return true


## Registers an actor implementing take_turn(turn: int).
## Actors execute in deterministic registration order (FIFO).
## Returns false if the actor is null/invalid, lacks take_turn, or is already registered.
func register_actor(actor: Object) -> bool:
	if actor == null or not is_instance_valid(actor):
		return false
	if not actor.has_method(&"take_turn"):
		return false
	if _actors.has(actor):
		return false
	_actors.append(actor)
	return true


## Unregisters an actor. Returns true if it was registered and removed.
func unregister_actor(actor: Object) -> bool:
	var idx := _actors.find(actor)
	if idx == -1:
		return false
	_actors.remove_at(idx)
	return true


## Returns a shallow copy of valid registered actors in turn order.
func get_actors() -> Array[Object]:
	_prune_invalid_actors()
	return _actors.duplicate()


## Accepts one player action at a time and resolves it synchronously.
## Returns false if action is null or another action is currently resolving.
func submit_action(action: TurnAction) -> bool:
	if action == null or not is_waiting_for_player():
		return false

	if attacked_this_turn and action.type not in [TurnAction.Type.MOVE, TurnAction.Type.TURN]:
		return false
	_is_resolving = true
	var cost := action.points_spent(action_points)
	if action.type in [TurnAction.Type.MELEE, TurnAction.Type.RANGED] and cost > 0:
		attacked_this_turn = true
		var ends_turn: bool = action.payload.get(TurnAction.ENDS_TURN, false)
		if not ends_turn and upgrades != null and upgrades.level(&"run_and_gun") > 0:
			cost = 1
	action_points -= cost
	if action_points == 0:
		pinned = false
		_turn += 1
		turn_started.emit(_turn)
		player_acted.emit(action)
		_run_actor_turns(_turn)
		if defer_turn_end.is_valid() and bool(defer_turn_end.call()):
			_turn_end_pending = true
			turn_end_deferred.emit(_turn)
			return true
		_complete_turn()
	else:
		player_acted.emit(action)
	_is_resolving = false
	return true


func _complete_turn() -> void:
	actors_finished.emit(_turn)
	action_points = 1 if pinned else CombatConfig.PLAYER_ACTION_POINTS
	attacked_this_turn = false
	dash.end_turn()
	turn_ended.emit(_turn)


## Resets the turn counter to 0 and clears all registered actors.
## Returns false if called while an action is resolving.
func reset() -> bool:
	if _is_resolving:
		return false
	_turn = 0
	pinned = false
	action_points = CombatConfig.PLAYER_ACTION_POINTS
	dash = DashAbility.new()
	attacked_this_turn = false
	_actors.clear()
	return true


func _run_actor_turns(turn: int) -> void:
	_prune_invalid_actors()
	var snapshot: Array[Object] = _actors.duplicate()
	for actor in snapshot:
		if is_instance_valid(actor) and _actors.has(actor):
			if actor is DamageableEntity and actor.frozen_turns > 0:
				actor.frozen_turns -= 1
				actor.frozen_turn_skipped.emit()
				continue
			actor.call(&"take_turn", turn)
	_prune_invalid_actors()


func _prune_invalid_actors() -> void:
	for i in range(_actors.size() - 1, -1, -1):
		if not is_instance_valid(_actors[i]):
			_actors.remove_at(i)
