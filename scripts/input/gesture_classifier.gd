class_name GestureClassifier
extends RefCounted
## Decides which InputMap action a finished one-finger touch means.
##
## Pure functions; the thresholds are in InputConfig.


## Returns the action for a touch from start to end, or &"" if it means nothing.
## player_position is the player's center in the same coordinates.
static func classify(start: Vector2, end: Vector2, player_position: Vector2) -> StringName:
	var travel := end - start
	if travel.length() >= InputConfig.SWIPE_MIN_DISTANCE:
		return GameActions.MOVES.find_key(main_direction(travel))
	if travel.length() > InputConfig.TAP_MAX_DISTANCE:
		return &""
	var side := start - player_position
	if side.length() < InputConfig.TAP_DEAD_ZONE:
		return &""
	return GameActions.FACES.find_key(main_direction(side))


## Cardinal direction along the longer axis. An exact diagonal counts as horizontal.
static func main_direction(vector: Vector2) -> Facing.Dir:
	if absf(vector.x) >= absf(vector.y):
		return Facing.Dir.EAST if vector.x > 0.0 else Facing.Dir.WEST
	return Facing.Dir.SOUTH if vector.y > 0.0 else Facing.Dir.NORTH
