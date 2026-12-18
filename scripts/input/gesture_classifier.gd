class_name GestureClassifier
extends RefCounted
## Decides which InputMap action a finished one-finger touch means.
##
## Pure functions; the thresholds are in InputConfig.


## Default on-screen width of one grid tile in viewport units.
const DEFAULT_TILE_PX := float(WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE)


## True when start and end stay within the tap travel limit.
static func is_tap(start: Vector2, end: Vector2) -> bool:
	return (end - start).length() <= InputConfig.TAP_MAX_DISTANCE


## True when point falls inside the knight's own tap-to-turn tile zone.
static func is_on_knight_tile(
	point: Vector2, player_position: Vector2, tile_px: float = DEFAULT_TILE_PX
) -> bool:
	var side := point - player_position
	var half := tile_px * InputConfig.TAP_TURN_HALF_TILE
	return absf(side.x) <= half and absf(side.y) <= half


## Converts a canvas/viewport tap coordinate into a dungeon grid cell.
static func screen_to_cell(point: Vector2, world_transform: Transform2D) -> Vector2i:
	var local := world_transform.affine_inverse() * point
	return Vector2i(
		floori(local.x / WorldConfig.TILE_SIZE),
		floori(local.y / WorldConfig.TILE_SIZE)
	)


## Returns the action for a touch from start to end, or &"" if it means nothing
## (or if it is a tap outside the knight's own tile, handled as a tile tap).
## A swipe anywhere turns the knight to face the swipe direction; it never moves.
## player_position is the player's center in the same coordinates.
static func classify(
	start: Vector2,
	end: Vector2,
	player_position: Vector2,
	tile_px: float = DEFAULT_TILE_PX
) -> StringName:
	var travel := end - start
	if travel.length() >= InputConfig.SWIPE_MIN_DISTANCE:
		return GameActions.FACES.find_key(main_direction(travel))
	if travel.length() > InputConfig.TAP_MAX_DISTANCE:
		return &""
	if not is_on_knight_tile(start, player_position, tile_px):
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
