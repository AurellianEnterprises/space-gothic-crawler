extends GutTest

var viewport: SubViewport
var main: Node2D
var counter: Label


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	main = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(main)
	counter = main.get_node("Hud/FloorCounter/Number")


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
			assert_false(enemy.awake)
		_step_onto_elevator()

	assert_eq(main.floor_index, 10)
	assert_eq(counter.text, "10")
	assert_eq(main.player.cell, main.floor_data.elevator_cell)
	assert_eq(main.turns.get_turn(), 5)
	assert_lt(main.health.half_hearts, 5, "enemies still act on floor ten")
	main.restart()
	assert_eq(counter.text, "1")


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
