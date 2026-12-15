extends GutTest
## ScreenShake on its own: decaying wobble, exact return to rest, reduce_motion.

var camera: ScreenShake


func before_each() -> void:
	camera = ScreenShake.new()
	add_child_autofree(camera)


func _run_out(seconds: float, step := 1.0 / 60.0) -> Array[Vector2]:
	var offsets: Array[Vector2] = []
	var elapsed := 0.0
	while elapsed < seconds + step:
		camera.advance(step)
		offsets.append(camera.offset)
		elapsed += step
	return offsets


func test_shake_moves_the_camera_and_ends_at_the_exact_rest_offset() -> void:
	camera.offset = Vector2(3.5, -1.25)
	assert_true(camera.shake(4.0, 0.3))
	assert_true(camera.is_shaking())
	var offsets := _run_out(0.3)
	assert_true(offsets.any(func(o: Vector2) -> bool: return o != Vector2(3.5, -1.25)), "it moved")
	for o in offsets:
		assert_lte(o.distance_to(Vector2(3.5, -1.25)), 4.0 * sqrt(2.0) + 0.001)
	assert_false(camera.is_shaking())
	assert_eq(camera.offset, Vector2(3.5, -1.25))
	assert_false(camera.is_processing(), "nothing runs once the shake is over")


func test_overlapping_shakes_still_end_at_rest() -> void:
	camera.shake(2.0, 0.2)
	camera.advance(0.05)
	camera.shake(6.0, 0.4)
	camera.advance(0.1)
	camera.shake(1.0, 0.1)
	_run_out(0.4)
	assert_eq(camera.offset, Vector2.ZERO)


func test_same_shake_gives_same_offsets() -> void:
	camera.shake(4.0, 0.3)
	var first := _run_out(0.3)
	camera.shake(4.0, 0.3)
	assert_eq(_run_out(0.3), first, "fixed pattern, no randomness")


func test_reduce_motion_blocks_and_stops_shaking() -> void:
	camera.shake(4.0, 0.3)
	camera.advance(0.05)
	camera.reduce_motion = true
	assert_eq(camera.offset, Vector2.ZERO, "turning it on mid-shake snaps back")
	assert_false(camera.shake(4.0, 0.3))
	camera.advance(0.05)
	assert_eq(camera.offset, Vector2.ZERO)


func test_zero_strength_or_duration_does_nothing() -> void:
	assert_false(camera.shake(0.0, 0.3))
	assert_false(camera.shake(4.0, 0.0))
	assert_false(camera.is_shaking())
