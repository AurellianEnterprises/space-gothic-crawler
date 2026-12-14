class_name TurnAction
extends RefCounted
## Structured data describing a single player action for TurnManager.
##
## Gameplay and input layers pass TurnAction instances instead of raw strings or
## input events. Action turn cost defaults follow docs/design/GAME_DESIGN.md and
## can be overridden explicitly (for example, marking a free interaction).

enum Type {
	MOVE,
	TURN,
	WAIT,
	MELEE,
	RANGED,
	UTILITY,
	INTERACT,
}

## Category of player action.
var type: Type = Type.WAIT

## Whether resolving this action advances the turn counter and runs actor turns.
var consumes_turn: bool = true

## Optional action-specific data (e.g. direction, target), copied on construction.
var payload: Dictionary = {}


func _init(
	action_type: Type = Type.WAIT,
	action_payload: Dictionary = {},
	costs_turn: Variant = null
) -> void:
	type = action_type
	payload = action_payload.duplicate()
	if costs_turn == null:
		consumes_turn = default_consumes_turn(action_type)
	else:
		consumes_turn = bool(costs_turn)


## Default turn cost per action type from docs/design/GAME_DESIGN.md:
## MOVE, TURN, WAIT, MELEE, RANGED and UTILITY consume a turn;
## INTERACT (such as opening or closing a door) is free by default.
static func default_consumes_turn(action_type: Type) -> bool:
	return action_type != Type.INTERACT


static func move(action_payload: Dictionary = {}) -> TurnAction:
	return TurnAction.new(Type.MOVE, action_payload, true)


static func turn(action_payload: Dictionary = {}) -> TurnAction:
	return TurnAction.new(Type.TURN, action_payload, true)


static func wait() -> TurnAction:
	return TurnAction.new(Type.WAIT, {}, true)


static func melee(action_payload: Dictionary = {}) -> TurnAction:
	return TurnAction.new(Type.MELEE, action_payload, true)


static func ranged(action_payload: Dictionary = {}) -> TurnAction:
	return TurnAction.new(Type.RANGED, action_payload, true)


static func utility(action_payload: Dictionary = {}) -> TurnAction:
	return TurnAction.new(Type.UTILITY, action_payload, true)


static func interact(action_payload: Dictionary = {}, costs_turn: bool = false) -> TurnAction:
	return TurnAction.new(Type.INTERACT, action_payload, costs_turn)


## Creates a free (zero-turn) action of any type.
static func free_action(action_type: Type, action_payload: Dictionary = {}) -> TurnAction:
	return TurnAction.new(action_type, action_payload, false)
