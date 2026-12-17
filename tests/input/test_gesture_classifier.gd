extends GutTest

const PLAYER := Vector2(540, 960)
const START := Vector2(300, 400)

const MOVE_VECTORS := {
	GameActions.MOVE_UP: Vector2.UP,
	GameActions.MOVE_DOWN: Vector2.DOWN,
	GameActions.MOVE_LEFT: Vector2.LEFT,
	GameActions.MOVE_RIGHT: Vector2.RIGHT,
}
const FACE_VECTORS := {
	GameActions.FACE_UP: Vector2.UP,
	GameActions.FACE_DOWN: Vector2.DOWN,
	GameActions.FACE_LEFT: Vector2.LEFT,
	GameActions.FACE_RIGHT: Vector2.RIGHT,
}


func _swipe(travel: Vector2) -> StringName:
	return GestureClassifier.classify(START, START + travel, PLAYER)


func _tap(from_player: Vector2) -> StringName:
	var point := PLAYER + from_player
	return GestureClassifier.classify(point, point, PLAYER)


func test_swipe_directions() -> void:
	for action: StringName in MOVE_VECTORS:
		assert_eq(_swipe(MOVE_VECTORS[action] * 200.0), action)


func test_slanted_swipe_uses_the_longer_axis() -> void:
	assert_eq(_swipe(Vector2(200, 150)), GameActions.MOVE_RIGHT)
	assert_eq(_swipe(Vector2(-200, 150)), GameActions.MOVE_LEFT)
	assert_eq(_swipe(Vector2(150, -200)), GameActions.MOVE_UP)
	assert_eq(_swipe(Vector2(150, 200)), GameActions.MOVE_DOWN)


func test_exact_diagonal_swipe_is_horizontal() -> void:
	assert_eq(_swipe(Vector2(200, 200)), GameActions.MOVE_RIGHT)
	assert_eq(_swipe(Vector2(-200, -200)), GameActions.MOVE_LEFT)


func test_swipe_threshold() -> void:
	assert_eq(_swipe(Vector2(InputConfig.SWIPE_MIN_DISTANCE, 0)), GameActions.MOVE_RIGHT)
	assert_eq(_swipe(Vector2(InputConfig.SWIPE_MIN_DISTANCE - 1, 0)), &"")


func test_tap_threshold() -> void:
	# Start on the north side of the knight's own tile; small finger drift stays a tap.
	var knight_north := PLAYER + Vector2(0, -35)
	assert_eq(
		GestureClassifier.classify(
			knight_north, knight_north + Vector2(InputConfig.TAP_MAX_DISTANCE, 0), PLAYER
		),
		GameActions.FACE_UP
	)
	assert_eq(
		GestureClassifier.classify(
			knight_north, knight_north + Vector2(InputConfig.TAP_MAX_DISTANCE + 1, 0), PLAYER
		),
		&""
	)


func test_tap_on_knight_tile_faces_the_tapped_side() -> void:
	for action: StringName in FACE_VECTORS:
		assert_eq(_tap(FACE_VECTORS[action] * 35.0), action)
	assert_eq(_tap(Vector2(40, -25)), GameActions.FACE_RIGHT)
	assert_eq(_tap(Vector2(25, -40)), GameActions.FACE_UP)


func test_tap_outside_knight_tile_is_not_a_turn_and_maps_to_grid_cell() -> void:
	var half := GestureClassifier.DEFAULT_TILE_PX * InputConfig.TAP_TURN_HALF_TILE
	assert_true(GestureClassifier.is_on_knight_tile(PLAYER + Vector2(half, 0), PLAYER))
	assert_false(GestureClassifier.is_on_knight_tile(PLAYER + Vector2(half + 1.0, 0), PLAYER))
	for action: StringName in FACE_VECTORS:
		assert_eq(_tap(FACE_VECTORS[action] * (half + 10.0)), &"")
	var transform := Transform2D(0.0, Vector2.ONE * WorldConfig.PIXEL_SCALE, 0.0, Vector2.ZERO)
	assert_eq(GestureClassifier.screen_to_cell(Vector2(300, 180), transform), Vector2i(2, 1))


func test_tap_on_the_player_center_is_ignored() -> void:
	assert_eq(_tap(Vector2.ZERO), &"")
	assert_eq(_tap(Vector2(InputConfig.TAP_DEAD_ZONE - 1, 0)), &"")
	assert_eq(_tap(Vector2(InputConfig.TAP_DEAD_ZONE, 0)), GameActions.FACE_RIGHT)


func test_swipe_starting_on_the_player_still_moves() -> void:
	assert_eq(
		GestureClassifier.classify(PLAYER, PLAYER + Vector2(0, 200), PLAYER), GameActions.MOVE_DOWN
	)
