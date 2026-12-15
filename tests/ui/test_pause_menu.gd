extends GutTest

var main: Node2D
var menu: PauseMenu
var pause_button: TextureButton


func before_each() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(main)
	menu = main.get_node("Hud/PauseMenu")
	pause_button = main.get_node("Hud/PauseCorner/Pause")
	await wait_process_frames(2)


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
	assert_eq(main.turns.get_turn(), 1)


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
	assert_eq(restart.texture_normal.resource_path, WorldConfig.BUTTON_CONFIRM_TEXTURE)
	assert_eq(main.run_seed, seed_before)
	_key(KEY_ESCAPE)
	_press(pause_button)
	_press(restart)
	assert_eq(main.turns.get_turn(), 1)
	_press(restart)
	assert_ne(main.run_seed, seed_before)
	assert_eq(main.turns.get_turn(), 0)
	assert_false(menu.visible)
	assert_true(main.turns.is_waiting_for_player())


func test_other_screens_block_pause() -> void:
	for id in ["GameOver", "Ending", "UpgradeScreen"]:
		var screen: Control = main.get_node("Hud/" + id)
		screen.show()
		_key(KEY_ESCAPE)
		assert_false(menu.visible, id)
		_press(pause_button)
		assert_false(menu.visible, id)
		screen.hide()
