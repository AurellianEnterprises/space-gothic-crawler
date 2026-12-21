extends GutTest

var viewport: SubViewport
var main: Node2D
var counter: Label
var popup: ConfirmPopup


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	main = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(main)
	counter = main.get_node("Hud/FloorCounter/Number")
	popup = main.get_node("Hud/ElevatorPopup")


func _step_onto_elevator() -> void:
	main.player.cell = main.floor_data.elevator_cell + Vector2i.LEFT
	# This demon would hit immediately if it got a turn.
	main.enemies[0].cell = main.floor_data.elevator_cell + Vector2i.RIGHT
	main.enemies[0].awake = true
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_RIGHT
		event.pressed = pressed
		viewport.push_input(event)


func test_descent_keeps_run_state_and_matches_seed_through_floor_ten() -> void:
	var seed_value: int = main.run_seed
	main.apply_hit_to_player(1, main.player.cell + Vector2i.UP)
	var elevator: Sprite2D = main.get_node("World/Elevator")
	assert_eq(elevator.texture.get_size(), Vector2(24, 24))
	for floor_number in range(1, 11):
		var expected := FloorGenerator.generate(seed_value, floor_number)
		assert_eq(main.floor_index, floor_number)
		assert_eq(counter.text, str(floor_number))
		assert_eq(main.floor_data.to_ascii(), expected.to_ascii())
		assert_eq(main.player.cell, expected.start_cell)
		assert_eq(main.player.facing, Facing.Dir.NORTH)
		assert_true(elevator.is_visible_in_tree())
		assert_eq(elevator.position, WorldConfig.cell_center(expected.elevator_cell))
		assert_eq(main.run_seed, seed_value)
		assert_eq(main.turns.get_turn(), floori((floor_number - 1) / 2.0))
		assert_eq(main.turns.action_points, 2 - (floor_number - 1) % 2)
		assert_eq(main.health.half_hearts, 5)
		assert_eq(main.turns.get_actors(), main.enemies)
		for enemy in main.enemies:
			assert_eq(enemy.awake, enemy is SwarmUnit)
		_step_onto_elevator()
		assert_eq(main.floor_index, floor_number)
		assert_eq(popup.visible, floor_number < 10)
		if floor_number < 10:
			assert_eq(popup.find_child("CurrentFloor", true, false).text, str(floor_number))
			assert_eq(popup.find_child("NextFloor", true, false).text, str(floor_number + 1))
			assert_true(popup.find_child("Down", true, false).is_visible_in_tree())
			assert_eq(popup.find_children("*", "Label", true, false).size(), 2)
			main.sound.clear_history()
			popup.find_child("ConfirmElevator", true, false).pressed.emit()
			assert_eq(main.sound.last_played, [&"elevator"] as Array[StringName])

	assert_eq(main.floor_index, 10)
	assert_eq(counter.text, "10")
	assert_eq(main.player.cell, main.floor_data.elevator_cell)
	assert_eq(main.turns.get_turn(), 5)
	assert_lt(main.health.half_hearts, 5, "enemies still act on floor ten")
	main.restart()
	assert_eq(counter.text, "1")


func test_cancel_blocks_input_and_reopens_without_advancing_state() -> void:
	var actors: Array = main.turns.get_actors()
	_step_onto_elevator()
	var input: PlayerInput = main.get_node("PlayerInput")
	assert_true(main.turns.paused)
	assert_false(input.is_processing_unhandled_input())
	assert_false(input.try_tap_cell(main.player.cell + Vector2i.LEFT))
	assert_false(main.turns.submit_action(TurnAction.wait()))
	input.pause_requested.emit()
	assert_false(main.get_node("Hud/PauseMenu").visible)
	var before := RunSnapshot.capture(main)
	popup.find_child("CancelElevator", true, false).pressed.emit()
	assert_eq(main.turns.get_actors(), actors)
	assert_eq(main.turns.action_points, 1)
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(main.player.cell, main.floor_data.elevator_cell)
	assert_eq(RunSnapshot.capture(main), before)
	main.floor_data.grid.set_cell(main.player.cell + Vector2i.UP, GridMapData.Cell.WALL)
	var blocked := InputEventKey.new()
	blocked.physical_keycode = KEY_UP
	blocked.pressed = true
	viewport.push_input(blocked)
	blocked.pressed = false
	viewport.push_input(blocked)
	assert_false(popup.visible)
	assert_eq(main.turns.action_points, 1)
	assert_true(input.try_tap_cell(main.player.cell))
	assert_true(popup.visible)
	assert_eq(RunSnapshot.capture(main), before)


func _touch(position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = position
	event.pressed = pressed
	viewport.push_input(event, true)
	Input.flush_buffered_events()


func test_touch_reopens_instead_of_turning_and_modal_blocks_swipe_and_actions() -> void:
	_step_onto_elevator()
	await wait_process_frames(2)
	popup.find_child("CancelElevator", true, false).pressed.emit()
	var knight: Vector2 = main.get_node("World/Knight").get_global_transform_with_canvas().origin
	var before := RunSnapshot.capture(main)
	_touch(knight, true)
	_touch(knight, false)
	assert_true(popup.visible)
	_touch(knight, true)
	_touch(knight + Vector2.DOWN * (InputConfig.SWIPE_MIN_DISTANCE + 40), false)
	GameActions.fire(GameActions.MELEE)
	GameActions.fire(GameActions.PAUSE)
	Input.flush_buffered_events()
	assert_true(popup.visible)
	assert_false(main.get_node("Hud/PauseMenu").visible)
	assert_eq(RunSnapshot.capture(main), before)


func test_last_point_cancel_refills_and_allows_walking_back() -> void:
	main.turns.set_turn(0, 1)
	var hp: int = main.health.half_hearts
	_step_onto_elevator()
	assert_true(popup.visible)
	popup.find_child("CancelElevator", true, false).pressed.emit()
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(main.turns.action_points, 2)
	assert_eq(main.health.half_hearts, hp)
	assert_true(main.movement.try_move(Facing.Dir.WEST))
	assert_true(main.movement.try_move(Facing.Dir.EAST))
	assert_true(popup.visible)
	assert_eq(main.health.half_hearts, hp)


func test_save_on_elevator_reloads_closed_and_confirm_saves_next_floor() -> void:
	var path := "user://test_lift_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(path)
	var slots := SaveSlots.new(path)
	main.save_slots = slots
	main.active_slot = 1
	main.player.cell = main.floor_data.elevator_cell + Vector2i.LEFT
	assert_true(main.movement.try_move(Facing.Dir.EAST))
	assert_eq(slots.read(1)["snapshot"], RunSnapshot.capture(main))
	popup.find_child("CancelElevator", true, false).pressed.emit()
	assert_eq(main.resume_from(slots.read(1)["snapshot"]), OK)
	assert_false(popup.visible)
	assert_eq(main.floor_index, 1)
	assert_eq(main.player.cell, main.floor_data.elevator_cell)
	assert_true(main.get_node("PlayerInput").try_tap_cell(main.player.cell))
	popup.find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(slots.summary(1)["floor_index"], 2)
	assert_eq(main.turns.action_points, 1)
	_step_onto_elevator()
	popup.find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(slots.summary(1)["floor_index"], 3)
	assert_eq(main.turns.action_points, 2)
	slots.delete(1)
	DirAccess.remove_absolute(path)


func test_counter_fits_below_hearts_and_clear_of_debug_text() -> void:
	main.restart()
	counter.text = "10"
	await wait_process_frames(2)
	var rect := counter.get_global_rect()
	var debug: Label = main.get_node("Hud/DebugOverlay").find_child("Label", true, false)
	assert_true(Rect2(Vector2.ZERO, viewport.size).encloses(rect))
	assert_false(rect.intersects(Rect2(debug.global_position, debug.get_minimum_size())))
	for heart: TextureRect in main.get_node("Hud/Hearts/Row").get_children():
		assert_gte(rect.position.y, heart.get_global_rect().end.y)


func test_reopening_while_pinned_clears_pin_only_on_descent() -> void:
	_step_onto_elevator()
	popup.find_child("CancelElevator", true, false).pressed.emit()
	main.turns.pinned = true
	main.turns.action_points = 1
	var input: PlayerInput = main.get_node("PlayerInput")
	assert_true(input.try_tap_cell(main.player.cell))
	assert_true(main.turns.pinned)
	assert_eq(main.turns.action_points, 1)
	popup.find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(main.floor_index, 2)
	assert_false(main.turns.pinned)
	assert_false(main._knight.snare.visible)
	assert_eq(main.turns.action_points, 2)


func test_pinned_last_step_refills_before_either_popup_choice() -> void:
	for button in ["CancelElevator", "ConfirmElevator"]:
		main.turns.action_points = 1
		main.turns.pinned = true
		_step_onto_elevator()
		assert_true(popup.visible)
		assert_false(main.turns.pinned)
		assert_eq(main.turns.action_points, 2)
		popup.find_child(button, true, false).pressed.emit()
		assert_eq(main.turns.action_points, 2)
		assert_false(main.turns.pinned)
	assert_eq(main.floor_index, 2)
