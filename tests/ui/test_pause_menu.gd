extends GutTest

var main: Node2D
var menu: PauseMenu
var pause_button: TextureButton
var _temp_dir: String
var _settings_path: String


func before_each() -> void:
	_temp_dir = "user://test_pause_settings_%d_%d" % [Time.get_ticks_usec(), get_instance_id()]
	DirAccess.make_dir_recursive_absolute(_temp_dir)
	_settings_path = _temp_dir.path_join("settings.cfg")
	main = _spawn_main(_settings_path)
	menu = main.get_node("Hud/PauseMenu")
	pause_button = main.get_node("Hud/PauseCorner/Pause")
	await wait_process_frames(2)


func after_each() -> void:
	var dir := DirAccess.open(_temp_dir)
	if dir != null:
		for file_name: String in dir.get_files():
			DirAccess.remove_absolute(_temp_dir.path_join(file_name))
	if DirAccess.dir_exists_absolute(_temp_dir):
		DirAccess.remove_absolute(_temp_dir)


func _spawn_main(settings_file: String) -> Node2D:
	var scene: Node2D = load("res://scenes/main.tscn").instantiate()
	scene.settings_path = settings_file
	add_child_autofree(scene)
	return scene


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press(button: TextureButton) -> void:
	button.pressed.emit()
	Input.flush_buffered_events()


func test_pause_blocks_gameplay_until_resumed() -> void:
	_key(KEY_ESCAPE)
	assert_true(menu.visible)
	var before := RunSnapshot.capture(main)
	for code in [KEY_UP, KEY_Q, KEY_J, KEY_K, KEY_L, KEY_SPACE]:
		_key(code)
	for button in main.get_node("Hud/ActionButtons").get_child(0).get_children():
		_press(button)
	assert_false(main.turns.submit_action(TurnAction.wait()))
	assert_eq(RunSnapshot.capture(main), before)
	_key(KEY_ESCAPE)
	assert_false(menu.visible)
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), 1)


func test_pause_button_toggles_and_resume_restores_input() -> void:
	assert_gte(pause_button.size.x, float(InputConfig.BUTTON_SIZE))
	assert_gte(pause_button.size.y, float(InputConfig.BUTTON_SIZE))
	_press(pause_button)
	assert_true(menu.visible)
	_press(pause_button)
	assert_false(menu.visible)
	_press(pause_button)
	_press(menu.find_child("Resume", true, false))
	assert_false(menu.visible)
	_key(KEY_Q)
	assert_eq(main.turns.action_points, 1)
	assert_eq(main.turns.get_turn(), 0)


func test_tree_shows_current_picks_and_returns_to_pause() -> void:
	var picks: Dictionary[StringName, int] = {&"keen_edge": 1}
	main.upgrades.restore_levels(picks)
	_press(pause_button)
	_press(menu.find_child("Tree", true, false))
	var tree: SkillTreeView = menu.find_child("SkillTreeView", true, false)
	assert_true(tree.is_visible_in_tree())
	assert_true(tree.read_only)
	assert_eq(tree.get_node_state(&"keen_edge"), SkillTreeView.NodeState.OWNED)
	assert_true(tree.get_node_control(&"keen_edge").disabled)
	_press(menu.find_child("Close", true, false))
	assert_false(tree.is_visible_in_tree())
	assert_true(menu.visible)
	assert_true(main.turns.paused)


func test_restart_needs_a_fresh_confirmation() -> void:
	_key(KEY_Q)
	var seed_before: int = main.run_seed
	_press(pause_button)
	var restart: TextureButton = menu.find_child("Restart", true, false)
	_press(restart)
	assert_true(menu.is_restart_popup_open())
	assert_eq(restart.texture_normal.resource_path, WorldConfig.RESTART_TEXTURE)
	assert_eq(main.run_seed, seed_before)
	_key(KEY_ESCAPE)
	assert_false(menu.is_restart_popup_open(), "leaving the pause menu cancels")
	_press(pause_button)
	assert_false(menu.is_restart_popup_open())
	_press(restart)
	assert_eq(main.turns.action_points, 1, "a second Restart tap only reopens the popup")
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(main.run_seed, seed_before)
	_press(menu.find_child("ConfirmRestart", true, false))
	assert_ne(main.run_seed, seed_before)
	assert_eq(main.turns.action_points, 2)
	assert_eq(main.turns.get_turn(), 0)
	assert_false(menu.visible)
	assert_false(menu.is_restart_popup_open())
	assert_true(main.turns.is_waiting_for_player())


func test_restart_popup_shows_check_and_x_with_big_targets() -> void:
	_press(pause_button)
	_press(menu.find_child("Restart", true, false))
	await wait_process_frames(2)
	var popup: Control = menu.find_child("RestartPopup", true, false)
	assert_true(popup.is_visible_in_tree())
	var check: TextureButton = popup.find_child("ConfirmRestart", true, false)
	var cross: TextureButton = popup.find_child("CancelRestart", true, false)
	assert_eq(check.texture_normal.resource_path, WorldConfig.BUTTON_CONFIRM_TEXTURE)
	assert_eq(cross.texture_normal.resource_path, WorldConfig.BUTTON_CLOSE_TEXTURE)
	assert_eq(check.get_parent(), cross.get_parent(), "side by side in one row")
	assert_lt(check.global_position.x, cross.global_position.x)
	assert_almost_eq(check.global_position.y, cross.global_position.y, 0.5)
	for button: TextureButton in [check, cross]:
		assert_gte(button.size.x, float(InputConfig.BUTTON_SIZE), button.name)
		assert_gte(button.size.y, float(InputConfig.BUTTON_SIZE), button.name)
	assert_eq(popup.mouse_filter, Control.MOUSE_FILTER_STOP, "backdrop swallows outside taps")


func test_restart_popup_x_cancels_without_restarting() -> void:
	_key(KEY_Q)
	var seed_before: int = main.run_seed
	_press(pause_button)
	var before := RunSnapshot.capture(main)
	_press(menu.find_child("Restart", true, false))
	assert_eq(RunSnapshot.capture(main), before, "opening the popup changes nothing")
	_press(menu.find_child("CancelRestart", true, false))
	assert_false(menu.is_restart_popup_open())
	assert_true(menu.visible, "the pause menu stays open")
	assert_eq(main.run_seed, seed_before)
	assert_eq(main.turns.action_points, 1)
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(RunSnapshot.capture(main), before)


func test_tree_and_resume_cancel_the_restart_popup() -> void:
	var seed_before: int = main.run_seed
	_press(pause_button)
	_press(menu.find_child("Restart", true, false))
	_press(menu.find_child("Tree", true, false))
	assert_false(menu.is_restart_popup_open(), "opening the tree cancels")
	_press(menu.find_child("Close", true, false))
	_press(menu.find_child("Restart", true, false))
	_press(menu.find_child("Resume", true, false))
	assert_false(menu.visible)
	assert_false(menu.is_restart_popup_open(), "resuming cancels")
	assert_eq(main.run_seed, seed_before)


func test_other_screens_block_pause() -> void:
	for id in ["GameOver", "Ending", "UpgradeScreen"]:
		var screen: Control = main.get_node("Hud/" + id)
		screen.show()
		_key(KEY_ESCAPE)
		assert_false(menu.visible, id)
		_press(pause_button)
		assert_false(menu.visible, id)
		screen.hide()


func test_settings_toggles_have_big_targets_and_distinct_on_off_icons() -> void:
	_press(pause_button)
	await wait_process_frames(2)
	var cases: Array[Array] = [
		["SoundToggle", WorldConfig.BUTTON_SOUND_ON_TEXTURE, WorldConfig.BUTTON_SOUND_OFF_TEXTURE],
		["MusicToggle", WorldConfig.BUTTON_MUSIC_ON_TEXTURE, WorldConfig.BUTTON_MUSIC_OFF_TEXTURE],
		[
			"VibrationToggle",
			WorldConfig.BUTTON_VIBRATION_ON_TEXTURE,
			WorldConfig.BUTTON_VIBRATION_OFF_TEXTURE,
		],
		["ShakeToggle", WorldConfig.BUTTON_SHAKE_ON_TEXTURE, WorldConfig.BUTTON_SHAKE_OFF_TEXTURE],
	]
	for item in cases:
		var btn: TextureButton = menu.find_child(item[0], true, false)
		assert_not_null(btn, item[0])
		assert_true(btn.is_visible_in_tree(), item[0])
		assert_gte(btn.size.x, float(InputConfig.BUTTON_SIZE), item[0])
		assert_gte(btn.size.y, float(InputConfig.BUTTON_SIZE), item[0])
		assert_eq(btn.texture_normal.resource_path, item[1], item[0] + " starts on")
		_press(btn)
		assert_eq(btn.texture_normal.resource_path, item[2], item[0] + " switches to off icon")
		_press(btn)
		assert_eq(btn.texture_normal.resource_path, item[1], item[0] + " switches back to on icon")


func test_settings_toggles_apply_at_once_and_survive_restart() -> void:
	main.sound.require_gesture_unlock = false
	assert_false(main.sound.muted)
	assert_true(main.haptics.enabled)
	assert_false(main._camera.reduce_motion)

	_press(pause_button)
	var sound_btn: TextureButton = menu.find_child("SoundToggle", true, false)
	var vib_btn: TextureButton = menu.find_child("VibrationToggle", true, false)
	var shake_btn: TextureButton = menu.find_child("ShakeToggle", true, false)

	_press(sound_btn)
	assert_true(main.sound.muted)
	assert_false(main.sound.play(&"melee"))

	_press(vib_btn)
	assert_false(main.haptics.enabled)
	assert_false(main.haptics.pulse(40))

	assert_true(main._camera.shake(4.0, 0.3))
	_press(shake_btn)
	assert_true(main._camera.reduce_motion)
	assert_false(main._camera.is_shaking())
	assert_false(main._camera.shake(4.0, 0.3))

	# Hit feedback respects all three toggles immediately after resuming.
	_press(menu.find_child("Resume", true, false))
	main.sound.clear_history()
	main.apply_hit_to_player(1, main.player.cell + Vector2i.UP)
	assert_true(main.sound.last_played.is_empty())
	assert_eq(main.haptics.pulse_count, 0)
	assert_eq(main._camera.shake_count, 1, "no new shake started while shake is off")

	# Simulating a full game restart loads saved preferences into a fresh Main instance.
	var restarted := _spawn_main(_settings_path)
	var restarted_menu: PauseMenu = restarted.get_node("Hud/PauseMenu")
	await wait_process_frames(1)
	assert_true(restarted.sound.muted)
	assert_false(restarted.haptics.enabled)
	assert_true(restarted._camera.reduce_motion)
	assert_eq(
		restarted_menu.find_child("SoundToggle", true, false).texture_normal.resource_path,
		WorldConfig.BUTTON_SOUND_OFF_TEXTURE
	)
	assert_eq(
		restarted_menu.find_child("VibrationToggle", true, false).texture_normal.resource_path,
		WorldConfig.BUTTON_VIBRATION_OFF_TEXTURE
	)
	assert_eq(
		restarted_menu.find_child("ShakeToggle", true, false).texture_normal.resource_path,
		WorldConfig.BUTTON_SHAKE_OFF_TEXTURE
	)

	# Turning vibration back on persists on the next launch while the others stay off.
	_press(restarted_menu.find_child("VibrationToggle", true, false))
	assert_true(restarted.haptics.enabled)
	var third := _spawn_main(_settings_path)
	await wait_process_frames(1)
	assert_true(third.sound.muted)
	assert_true(third.haptics.enabled)
	assert_true(third._camera.reduce_motion)


func test_broken_settings_file_uses_defaults_on_launch() -> void:
	var broken_path := _temp_dir.path_join("broken.cfg")
	var file := FileAccess.open(broken_path, FileAccess.WRITE)
	file.store_string("[[[corrupt settings file\n")
	file.close()

	var scene := _spawn_main(broken_path)
	assert_engine_error("ConfigFile parse error")
	await wait_process_frames(1)
	assert_false(scene.sound.muted)
	assert_true(scene.haptics.enabled)
	assert_false(scene._camera.reduce_motion)
	var scene_menu: PauseMenu = scene.get_node("Hud/PauseMenu")
	assert_eq(
		scene_menu.find_child("SoundToggle", true, false).texture_normal.resource_path,
		WorldConfig.BUTTON_SOUND_ON_TEXTURE
	)
	assert_eq(
		scene_menu.find_child("VibrationToggle", true, false).texture_normal.resource_path,
		WorldConfig.BUTTON_VIBRATION_ON_TEXTURE
	)
	assert_eq(
		scene_menu.find_child("ShakeToggle", true, false).texture_normal.resource_path,
		WorldConfig.BUTTON_SHAKE_ON_TEXTURE
	)


func test_pause_menu_shows_current_run_seed_as_plain_text() -> void:
	_press(pause_button)
	await wait_process_frames(2)
	var seed_node: Node = menu.find_child("SeedLabel", true, false)
	assert_not_null(seed_node)
	assert_true(seed_node is Label, "seed readout is a Label")
	assert_false(seed_node is BaseButton, "seed readout is plain text, not a button")
	var seed_label := seed_node as Label
	assert_eq(seed_label.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_true(seed_label.is_visible_in_tree())
	assert_eq(seed_label.text, "Seed %d" % main.run_seed)

	var viewport_rect := menu.get_viewport_rect()
	assert_true(
		viewport_rect.encloses(seed_label.get_global_rect()),
		"seed readout fits inside the screen"
	)

	# Opening the skill tree hides the pause buttons and seed readout; closing restores them.
	_press(menu.find_child("Tree", true, false))
	assert_false(seed_label.is_visible_in_tree())
	_press(menu.find_child("Close", true, false))
	assert_true(seed_label.is_visible_in_tree())

	# Restarting picks a new seed, and reopening pause shows the updated seed.
	var old_seed: int = main.run_seed
	_press(menu.find_child("Restart", true, false))
	_press(menu.find_child("ConfirmRestart", true, false))
	assert_ne(main.run_seed, old_seed)
	_press(pause_button)
	assert_eq(seed_label.text, "Seed %d" % main.run_seed)


func test_challenge_run_pause_menu_shows_replayed_seed() -> void:
	# Free the default Main from before_each so only the challenge run handles input.
	main.free()
	var screen := SlotScreen.new()
	screen.save_dir = _temp_dir
	add_child_autofree(screen)
	await wait_process_frames(1)

	var remembered_seed := 987654
	screen.slots.remember_seed(1, remembered_seed)
	screen.open_slot(1, true)
	await wait_process_frames(2)

	var challenge_main: Node2D = screen.main
	assert_eq(challenge_main.run_seed, remembered_seed)
	var challenge_menu: PauseMenu = challenge_main.get_node("Hud/PauseMenu")
	var challenge_pause: TextureButton = challenge_main.get_node("Hud/PauseCorner/Pause")
	_press(challenge_pause)
	await wait_process_frames(1)

	var seed_label := challenge_menu.find_child("SeedLabel", true, false) as Label
	assert_not_null(seed_label)
	assert_true(seed_label.is_visible_in_tree())
	assert_eq(seed_label.text, "Seed %d" % remembered_seed)

	# Restarting a challenge run replays the same seed and keeps showing it in pause.
	_press(challenge_menu.find_child("Restart", true, false))
	_press(challenge_menu.find_child("ConfirmRestart", true, false))
	assert_eq(challenge_main.run_seed, remembered_seed)
	_press(challenge_pause)
	assert_eq(seed_label.text, "Seed %d" % remembered_seed)


func test_music_toggle_is_independent_and_persists() -> void:
	_press(pause_button)
	var music_button: TextureButton = menu.find_child("MusicToggle", true, false)
	assert_true(main.music._players[0].playing)
	_press(music_button)
	for player: AudioStreamPlayer in main.music._players:
		assert_false(player.playing)
	assert_true(main.sound.play(&"melee"))
	var restarted := _spawn_main(_settings_path)
	assert_false(restarted.music._players[0].playing)
	assert_false(restarted.sound.muted)
	_press(music_button)
	_press(menu.find_child("SoundToggle", true, false))
	assert_true(main.sound.muted)
	assert_true(main.music._players[0].playing)


func test_music_waits_for_web_gesture_even_with_effects_muted() -> void:
	var scene: Node2D = load("res://scenes/main.tscn").instantiate()
	scene.settings_path = _settings_path
	var effects: SoundService = scene.get_node("SoundService")
	effects.require_gesture_unlock = true
	add_child_autofree(scene)
	scene._on_setting_toggled(&"sound_on", false)
	assert_false(scene.music._players[0].playing)
	var event := InputEventScreenTouch.new()
	event.pressed = true
	effects._input(event)
	assert_true(scene.music._players[0].playing)
	assert_true(effects.muted)
