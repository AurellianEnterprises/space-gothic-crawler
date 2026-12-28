class_name GameActions
extends RefCounted
## Names of the InputMap actions (defined in project.godot) and how to fire them.

const MOVE_UP := &"move_up"
const MOVE_DOWN := &"move_down"
const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"

## Rotate 90 degrees from the current facing.
const TURN_LEFT := &"turn_left"
const TURN_RIGHT := &"turn_right"

## Turn in place to an absolute direction. A tap fires these; they have no keys.
const FACE_UP := &"face_up"
const FACE_DOWN := &"face_down"
const FACE_LEFT := &"face_left"
const FACE_RIGHT := &"face_right"

const MELEE := &"melee"
const RANGED := &"ranged"
## Swaps the dual-button ranged slot between normal ranged and Charged Shot mode (never a turn).
const RANGED_MODE := &"ranged_mode"
const UTILITY := &"utility"
## Equips the next owned utility in purchase order from the dual-button utility slot (never a turn).
const UTILITY_CYCLE := &"utility_cycle"
const WAIT_INTERACT := &"wait_interact"
const DRINK_POTION := &"drink_potion"
const PAUSE := &"pause"

## Shows or hides the developer overlay. Never a turn.
const TOGGLE_DEBUG := &"toggle_debug"

## Shows or hides the developer table of balance numbers. Never a turn.
const TOGGLE_TUNABLES := &"toggle_tunables"

const MOVES: Dictionary[StringName, Facing.Dir] = {
	MOVE_UP: Facing.Dir.NORTH,
	MOVE_DOWN: Facing.Dir.SOUTH,
	MOVE_LEFT: Facing.Dir.WEST,
	MOVE_RIGHT: Facing.Dir.EAST,
}

const FACES: Dictionary[StringName, Facing.Dir] = {
	FACE_UP: Facing.Dir.NORTH,
	FACE_DOWN: Facing.Dir.SOUTH,
	FACE_LEFT: Facing.Dir.WEST,
	FACE_RIGHT: Facing.Dir.EAST,
}


## Presses and releases an action, so listeners see the same thing as for a key.
static func fire(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
