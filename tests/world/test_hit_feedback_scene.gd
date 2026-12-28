extends GutTest
## Hit feedback (camera shake and vibration) in the real main scene.

var viewport: SubViewport
var main: Node2D
var camera: ScreenShake


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _load_main(floor_index := 1, run_seed := 42) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.run_seed = run_seed
	main.floor_index = floor_index
	viewport.add_child(main)
	camera = main.get_node("World/Knight/Camera")


func _hit(half_hearts: int) -> void:
	main.apply_hit_to_player(half_hearts, main.player.cell + Vector2i.DOWN)


func test_camera_has_the_shake_script_and_feedback_defaults_on() -> void:
	_load_main()
	assert_true(camera is ScreenShake)
	assert_false(camera.reduce_motion)
	assert_true(main.haptics.enabled)
	assert_eq(camera.offset, Vector2.ZERO)


func test_small_hit_shakes_and_pulses_once() -> void:
	_load_main()
	_hit(1)
	assert_eq(camera.shake_count, 1)
	assert_eq(camera.last_strength, FeedbackConfig.HIT_SHAKE_STRENGTH)
	assert_eq(main.haptics.pulse_count, 1)
	assert_eq(main.haptics.last_pulse_ms, FeedbackConfig.HIT_PULSE_MS)


func test_whole_heart_hit_shakes_harder() -> void:
	_load_main()
	_hit(2)
	assert_eq(camera.shake_count, 1)
	assert_eq(camera.last_strength, FeedbackConfig.HEAVY_HIT_SHAKE_STRENGTH)
	assert_eq(main.haptics.pulse_count, 1)
	assert_eq(main.haptics.last_pulse_ms, FeedbackConfig.HEAVY_HIT_PULSE_MS)


func test_blocked_hit_does_neither() -> void:
	_load_main()
	_hit(0)
	assert_eq(camera.shake_count, 0)
	assert_eq(main.haptics.pulse_count, 0)


func test_killing_hit_pulses_but_does_not_shake_over_game_over() -> void:
	_load_main()
	_hit(main.health.half_hearts)
	assert_false(main.health.is_alive())
	assert_eq(camera.shake_count, 0)
	assert_eq(main.haptics.pulse_count, 1)
	_hit(1)
	assert_eq(main.haptics.pulse_count, 1, "hits on a dead knight do nothing")


func test_lethal_hit_after_a_shaking_hit_stops_the_shake() -> void:
	_load_main()
	_hit(1)
	camera.advance(0.05)
	assert_true(camera.is_shaking())
	assert_ne(camera.offset, Vector2.ZERO)
	_hit(main.health.half_hearts)
	assert_false(main.health.is_alive())
	assert_false(camera.is_shaking(), "game over stops the shake")
	assert_eq(camera.offset, Vector2.ZERO)
	camera.advance(0.05)
	assert_eq(camera.offset, Vector2.ZERO, "camera stays at rest behind game over")


func test_restart_stops_a_running_shake() -> void:
	_load_main()
	_hit(1)
	camera.advance(0.05)
	assert_true(camera.is_shaking())
	main.restart()
	assert_false(camera.is_shaking())
	assert_eq(camera.offset, Vector2.ZERO)


func test_hit_shake_returns_camera_to_rest() -> void:
	_load_main()
	_hit(2)
	for i in 60:
		camera.advance(1.0 / 60.0)
	assert_false(camera.is_shaking())
	assert_eq(camera.offset, Vector2.ZERO)


func test_warden_death_shakes_strongly_once() -> void:
	_load_main(1)
	var warden_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if warden_enc != null and warden_enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(warden_enc, false)
	var wardens: Array = main.enemies.filter(func(e: Object) -> bool: return e is Miniboss and not e.guards_currency)
	assert_eq(wardens.size(), 1)
	wardens[0].take_damage(999)
	assert_eq(camera.shake_count, 1)
	assert_eq(camera.last_strength, FeedbackConfig.BIG_KILL_SHAKE_STRENGTH)
	assert_eq(main.haptics.pulse_count, 0, "kills don't vibrate")


func test_boss_death_shakes_strongly_once() -> void:
	_load_main(CombatConfig.BOSS_FLOOR)
	var bosses: Array = main.enemies.filter(func(e: Object) -> bool: return e is FinalBoss)
	assert_eq(bosses.size(), 1)
	bosses[0].take_damage(bosses[0].hp)
	assert_eq(camera.shake_count, 1)
	assert_eq(camera.last_strength, FeedbackConfig.BIG_KILL_SHAKE_STRENGTH)


func test_flags_turn_feedback_off_and_gameplay_is_identical() -> void:
	var results: Array[Dictionary] = []
	for feedback_on: bool in [true, false]:
		_load_main(1, 777)
		camera.reduce_motion = not feedback_on
		main.haptics.enabled = feedback_on
		for _step in 3:
			main.turns.submit_action(TurnAction.wait())
			_hit(1)
			camera.advance(0.05)
		if feedback_on:
			assert_gt(camera.shake_count, 0)
			assert_gt(main.haptics.pulse_count, 0)
		else:
			assert_eq(camera.shake_count, 0, "reduce_motion stops the shake")
			assert_eq(main.haptics.pulse_count, 0, "haptics off stops the pulse")
			assert_eq(camera.offset, Vector2.ZERO)
		results.append(RunSnapshot.capture(main))
	assert_eq(results[0], results[1], "same seed and inputs give the same game")
