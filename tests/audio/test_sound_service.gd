extends GutTest
## Unit tests for SoundConfig and SoundService.

const EXPECTED_IDS: Array[StringName] = [
	&"melee",
	&"shot",
	&"shove",
	&"player_hit",
	&"enemy_hit",
	&"enemy_death",
	&"warning",
	&"sanctify",
	&"upgrade_bought",
	&"elevator",
	&"boss_defeated",
	&"victory",
	&"game_over",
	&"potion",
	&"door_open",
	&"door_close",
	&"door_break",
	&"grenade_blast",
	&"chest_open",
	&"hazard_hit",
	&"aim_toggle",
	&"enemy_wake",
	&"acid_place",
	&"acid_expire",
	&"sawblade_move",
	&"boss_door_seal",
	&"hazard_warn",
	&"hazard_on",
	&"crate_break",
	&"charge_release",
	&"crate_hit",
	&"miniboss_spawn",
]


func _make_service(pool_size: int = SoundService.DEFAULT_POOL_SIZE) -> SoundService:
	var service := SoundService.new()
	service.pool_size = pool_size
	service.require_gesture_unlock = false
	add_child_autofree(service)
	return service


func test_config_defines_every_v1_id_with_playable_wav() -> void:
	assert_eq(SoundConfig.ids(), EXPECTED_IDS)
	var seen_pcm: Dictionary[String, StringName] = {}
	for id: StringName in EXPECTED_IDS:
		assert_true(SoundConfig.has_sound(id), "SoundConfig has %s" % id)
		var stream := SoundConfig.stream_for(id)
		assert_not_null(stream, "stream exists for %s" % id)
		assert_true(stream is AudioStreamWAV, "%s is AudioStreamWAV" % id)
		var wav := stream as AudioStreamWAV
		assert_gt(wav.data.size(), 0, "%s has non-empty PCM data" % id)
		assert_gt(wav.get_length(), 0.0, "%s has non-zero duration" % id)
		assert_eq(SoundConfig.stream_for(id), stream, "%s stream is cached" % id)
		var digest := wav.data.hex_encode()
		assert_false(seen_pcm.has(digest), "%s sounds distinct from every other id" % id)
		seen_pcm[digest] = id


func test_defaults_start_unmuted_at_70_percent_volume() -> void:
	var service := _make_service()
	assert_false(service.muted)
	assert_almost_eq(service.volume, 0.7, 0.0001)
	assert_eq(service.get_players().size(), SoundService.DEFAULT_POOL_SIZE)
	for player in service.get_players():
		assert_almost_eq(player.volume_db, linear_to_db(0.7), 0.001)


func test_unknown_id_does_nothing() -> void:
	var service := _make_service()
	assert_false(SoundConfig.has_sound(&"does_not_exist"))
	assert_null(SoundConfig.stream_for(&"does_not_exist"))
	assert_false(service.play(&"does_not_exist"))
	assert_true(service.last_played.is_empty())
	for player in service.get_players():
		assert_false(player.playing)


func test_play_records_history_and_reuses_fixed_pool() -> void:
	var service := _make_service(3)
	var sequence: Array[StringName] = [
		&"melee", &"shot", &"shove", &"enemy_hit", &"enemy_death"
	]
	for id in sequence:
		assert_true(service.play(id), "play(%s) succeeds" % id)
	assert_eq(service.last_played, sequence)
	assert_eq(service.get_players().size(), 3, "pool never grows past pool_size")
	service.clear_history()
	assert_true(service.last_played.is_empty())


func test_volume_clamps_and_updates_pool_players() -> void:
	var service := _make_service(2)
	service.volume = 1.5
	assert_almost_eq(service.volume, 1.0, 0.0001)
	for player in service.get_players():
		assert_almost_eq(player.volume_db, 0.0, 0.001)

	service.volume = 0.5
	assert_almost_eq(service.volume, 0.5, 0.0001)
	for player in service.get_players():
		assert_almost_eq(player.volume_db, linear_to_db(0.5), 0.001)

	service.volume = -0.25
	assert_almost_eq(service.volume, 0.0, 0.0001)
	for player in service.get_players():
		assert_lte(player.volume_db, -80.0)


func test_muted_blocks_playback_and_stops_active_players() -> void:
	var service := _make_service(2)
	assert_true(service.play(&"victory"))
	service.muted = true
	for player in service.get_players():
		assert_false(player.playing, "muting stops active players")

	service.clear_history()
	assert_false(service.play(&"melee"))
	assert_true(service.last_played.is_empty())
	for player in service.get_players():
		assert_false(player.playing)

	service.muted = false
	assert_true(service.play(&"melee"))
	assert_eq(service.last_played, [&"melee"] as Array[StringName])


func test_web_gesture_gate_blocks_before_first_tap_and_unlocks_on_press() -> void:
	var gestures: Array[InputEvent] = []
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	gestures.append(touch)

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	gestures.append(click)

	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	gestures.append(key)

	for unlock_event in gestures:
		var service := SoundService.new()
		service.require_gesture_unlock = true
		add_child_autofree(service)

		assert_false(service.is_unlocked())
		assert_false(service.play(&"melee"), "blocked before first gesture")
		assert_true(service.last_played.is_empty())

		# Non-gesture events (motion or release) do not unlock audio.
		var motion := InputEventMouseMotion.new()
		service._input(motion)
		var release := InputEventScreenTouch.new()
		release.pressed = false
		service._input(release)
		assert_false(service.is_unlocked())
		assert_false(service.play(&"shot"))

		# First press gesture unlocks audio cleanly.
		service._input(unlock_event)
		assert_true(service.is_unlocked())
		assert_true(service.play(&"melee"))
		assert_eq(service.last_played, [&"melee"] as Array[StringName])
