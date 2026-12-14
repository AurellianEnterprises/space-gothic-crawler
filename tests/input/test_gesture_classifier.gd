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
	# START is up and to the left of the player, further up than left.
	assert_eq(_swipe(Vector2(InputConfig.TAP_MAX_DISTANCE, 0)), GameActions.FACE_UP)
	assert_eq(_swipe(Vector2(InputConfig.TAP_MAX_DISTANCE + 1, 0)), &"")


func test_tap_faces_the_tapped_side() -> void:
	for action: StringName in FACE_VECTORS:
		assert_eq(_tap(FACE_VECTORS[action] * 300.0), action)
	assert_eq(_tap(Vector2(300, -200)), GameActions.FACE_RIGHT)
	assert_eq(_tap(Vector2(200, -300)), GameActions.FACE_UP)


func test_tap_on_the_player_is_ignored() -> void:
	assert_eq(_tap(Vector2.ZERO), &"")
	assert_eq(_tap(Vector2(InputConfig.TAP_DEAD_ZONE - 1, 0)), &"")
	assert_eq(_tap(Vector2(InputConfig.TAP_DEAD_ZONE, 0)), GameActions.FACE_RIGHT)


func test_swipe_starting_on_the_player_still_moves() -> void:
	assert_eq(
		GestureClassifier.classify(PLAYER, PLAYER + Vector2(0, 200), PLAYER), GameActions.MOVE_DOWN
	)
