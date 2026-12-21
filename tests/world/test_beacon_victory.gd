extends GutTest

var viewport: SubViewport
var main: Node2D
var ending: EndingScreen
var exit_sprite: Sprite2D


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	main = load("res://scenes/main.tscn").instantiate()
	main.floor_index = 10
	viewport.add_child(main)
	ending = main.get_node("Hud/Ending")
	exit_sprite = main.get_node("World/Elevator")
	watch_signals(main)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _click(control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		viewport.push_input(event, true)


func _kill_boss() -> void:
	for enemy in main.enemies:
		if enemy is FinalBoss:
			enemy.take_damage(24)
			return
	fail_test("Missing final boss")


func test_ending_rules() -> void:
	assert_eq(EndingRules.kind_for(0), EndingRules.Kind.CALL_OF_AID)
	assert_eq(EndingRules.kind_for(9), EndingRules.Kind.CALL_OF_AID)
	assert_eq(EndingRules.kind_for(10), EndingRules.Kind.SHEPHERD)


func test_dim_waits_and_lit_beacon_wins_from_its_cell() -> void:
	assert_eq(exit_sprite.texture.resource_path, WorldConfig.BEACON_TEXTURE)
	assert_ne(exit_sprite.modulate, Color.WHITE)
	main.player.cell = main.floor_data.elevator_cell
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), 1)
	assert_false(ending.visible)
	assert_signal_not_emitted(main, "run_won")
	assert_true(main._offer_popup.visible)
	_kill_boss()
	assert_false(main._offer_popup.visible)
	assert_false(main.turns.paused)
	assert_eq(exit_sprite.modulate, Color.WHITE)
	_key(KEY_SPACE)
	assert_true(ending.visible)
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(get_signal_parameters(main, "run_won"), [EndingRules.Kind.CALL_OF_AID, 0])
	assert_eq(ending.find_child("Emblem", true, false).texture.resource_path, WorldConfig.AID_TEXTURE)
	_key(KEY_J)
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), 1)
	assert_signal_emit_count(main, "run_won", 1)


func test_pips_preserve_the_missing_floor() -> void:
	_kill_boss()
	for depth in range(1, 11):
		if depth != 4:
			main.sanctification.plant(depth)
	main.player.cell = main.floor_data.elevator_cell
	_key(KEY_SPACE)
	assert_eq(get_signal_parameters(main, "run_won"), [EndingRules.Kind.CALL_OF_AID, 9])
	var row := ending.find_child("Floors", true, false)
	assert_eq(row.get_child_count(), 10)
	for pip in row.get_children():
		assert_eq(pip.get_child(0).visible, pip.get_index() == 3)


func test_altar_then_face_beacon_and_restart() -> void:
	_kill_boss()
	for depth in range(1, 10):
		main.sanctification.plant(depth)
	main.player.cell = main.floor_data.altar_room.get_center()
	_key(KEY_SPACE)
	assert_false(ending.visible)
	assert_eq(main.sanctification.sanctified_count(), 10)
	main.player.cell = main.floor_data.elevator_cell + Vector2i.DOWN
	main.player.facing = Facing.Dir.SOUTH
	_key(KEY_SPACE)
	assert_false(ending.visible)
	main.player.facing = Facing.Dir.NORTH
	_key(KEY_SPACE)
	assert_eq(get_signal_parameters(main, "run_won"), [EndingRules.Kind.SHEPHERD, 10])
	assert_eq(ending.find_child("Emblem", true, false).texture.resource_path, WorldConfig.SHEPHERD_TEXTURE)
	await wait_process_frames(3)
	assert_eq(ending.size, Vector2(viewport.size))
	_click(ending.find_child("RestartButton", true, false))
	assert_false(ending.visible)
	assert_eq(main.floor_index, 1)
	assert_eq(main.sanctification.sanctified_count(), 0)
	assert_eq(main.currency.total, 0)
	assert_false(main.is_boss_defeated)
	assert_eq(exit_sprite.texture.resource_path, WorldConfig.ELEVATOR_TEXTURE)
	assert_eq(exit_sprite.modulate, Color.WHITE)
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), 1)
