extends GutTest
## Control hints in the real input pipeline and the real main scene.

var viewport: SubViewport
var main: Node2D


func before_each() -> void:
	ControlHints.forget_learned()
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func after_all() -> void:
	ControlHints.forget_learned()


func _touch(position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = position
	event.pressed = pressed
	viewport.push_input(event, true)
	Input.flush_buffered_events()


func _swipe(from: Vector2, travel: Vector2) -> void:
	_touch(from, true)
	if travel != Vector2.ZERO:
		var drag := InputEventScreenDrag.new()
		drag.position = from + travel
		drag.relative = travel
		viewport.push_input(drag, true)
	_touch(from + travel, false)


func test_swipe_and_tap_through_a_visible_hint_still_work() -> void:
	var player := PlayerState.new(Vector2i(2, 2))
	var turns := TurnManager.new()
	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	var input := PlayerInput.new()
	input.setup(player, PlayerMovement.new(grid, player, turns), turns)
	add_child_autofree(input)
	viewport.add_child(TouchGestures.new())
	viewport.add_child(ActionButtons.new())
	var hints := ControlHints.new()
	viewport.add_child(hints)
	hints.watch(turns)
	hints.set_floor(1)
	await wait_process_frames(2)

	var hand: TextureRect = hints.get_node("Hand")
	assert_true(hand.visible)
	_swipe(hand.get_global_rect().get_center(), Vector2(200, 0))
	assert_eq(player.cell, Vector2i(3, 2), "swipe started on the hand still moves")
	assert_eq(hints.current_hint(), ControlHints.Hint.TAP)

	await wait_process_frames(1)
	# Tap the north edge of the knight's own tile right through the visible tap hand.
	var hand_rect := hand.get_global_rect()
	var knight_north := Vector2(hand_rect.get_center().x, hand_rect.end.y - 10.0)
	assert_true(hand_rect.has_point(knight_north))
	_swipe(knight_north, Vector2.ZERO)
	assert_eq(player.facing, Facing.Dir.NORTH, "tap on the hand still turns")
	assert_eq(hints.current_hint(), ControlHints.Hint.NONE)


func _load_main(floor_index := 1) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.run_seed = 42
	main.floor_index = floor_index
	viewport.add_child(main)


func _hints() -> ControlHints:
	return main.get_node("Hud/ControlHints")


func _tap_move() -> void:
	var cell: Vector2i = main.movement.reachable_cells()["short_move"][0]
	assert_true(main._player_input.try_tap_cell(cell), "tapping a highlighted tile moves")


## The grid cell under the tap-move hand's center, as a real tap there would hit.
func _cell_under_hand() -> Vector2i:
	var hand: TextureRect = _hints().get_node("Hand")
	return GestureClassifier.screen_to_cell(
		hand.get_global_rect().get_center(), main._world.get_global_transform_with_canvas()
	)


func _short_move() -> Array[Vector2i]:
	return main.movement.reachable_cells()["short_move"]


func test_main_tap_move_hand_sits_on_a_highlighted_tile() -> void:
	_load_main(1)
	await wait_process_frames(2)
	assert_eq(_hints().current_hint(), ControlHints.Hint.TAP_MOVE)
	var cell := _cell_under_hand()
	assert_ne(cell, main.player.cell)
	assert_true(_short_move().has(cell), "the hand points at a highlighted move tile")
	# Following the hint moves the knight.
	assert_true(main._player_input.try_tap_cell(cell))
	assert_eq(main.player.cell, cell)


func test_main_tap_move_hand_avoids_a_blocked_front_tile() -> void:
	_load_main(1)
	var front := Facing.cell_front(main.player.cell, main.player.facing)
	main.floor_data.grid.set_cell(front, GridMapData.Cell.WALL)
	main._refresh()
	await wait_process_frames(2)
	assert_false(_short_move().has(front))
	var cell := _cell_under_hand()
	assert_ne(cell, front, "never points at a wall")
	assert_true(_short_move().has(cell))


func test_main_tap_move_hand_hides_while_aiming() -> void:
	_load_main(1)
	await wait_process_frames(1)
	var hand: TextureRect = _hints().get_node("Hand")
	main._player_input.set_ranged_aiming(true)
	assert_eq(_hints().current_hint(), ControlHints.Hint.NONE, "no tap hand over the firing cone")
	assert_false(hand.visible)
	assert_false(ControlHints.has_learned(ControlHints.TAP_MOVE))
	main._player_input.set_ranged_aiming(false)
	await wait_process_frames(2)
	assert_eq(_hints().current_hint(), ControlHints.Hint.TAP_MOVE, "back with the move highlights")
	assert_true(hand.visible)
	assert_true(_short_move().has(_cell_under_hand()))


func test_main_shows_tap_move_then_swipe_on_floor_one() -> void:
	_load_main(1)
	assert_eq(_hints().current_hint(), ControlHints.Hint.TAP_MOVE)
	await wait_process_frames(1)
	var hand_rect := (_hints().get_node("Hand") as TextureRect).get_global_rect()
	assert_lt(hand_rect.end.y, 1920.0 - InputConfig.BUTTON_BOTTOM_MARGIN - InputConfig.BUTTON_SIZE)
	_tap_move()
	assert_eq(_hints().current_hint(), ControlHints.Hint.SWIPE, "a tap-move doesn't teach swiping")
	main.turns.submit_action(TurnAction.move())
	assert_eq(_hints().current_hint(), ControlHints.Hint.TAP)


func test_main_swipe_first_still_leaves_tap_move_hint() -> void:
	_load_main(1)
	main.turns.submit_action(TurnAction.move())
	assert_eq(_hints().current_hint(), ControlHints.Hint.TAP_MOVE)
	_tap_move()
	assert_eq(_hints().current_hint(), ControlHints.Hint.TAP)


func test_main_pulses_ap_row_once_when_points_run_out() -> void:
	_load_main(1)
	assert_false(_hints().is_ap_pulsing())
	while main.turns.action_points > 1:
		main.turns.submit_action(TurnAction.turn())
		assert_false(_hints().is_ap_pulsing())
	main.turns.submit_action(TurnAction.turn())
	assert_true(_hints().is_ap_pulsing())
	assert_true(ControlHints.has_learned(ControlHints.AP_OUT))


func test_main_pulses_ranged_with_an_enemy_in_the_cone_until_aiming() -> void:
	_load_main(1)
	var cone: Array[Vector2i] = main.attacks.get_ranged_cone_cells()
	assert_gt(cone.size(), 0)
	var enemy: DamageableEntity = main.enemies[0]
	enemy.cell = cone[cone.size() - 1]
	main._refresh()
	assert_true(_hints().is_ranged_pulsing())
	main._player_input.set_ranged_aiming(true)
	assert_false(_hints().is_ranged_pulsing())
	main._player_input.set_ranged_aiming(false)
	main._refresh()
	assert_false(_hints().is_ranged_pulsing(), "once aim mode is learned it never comes back")


func test_main_shows_nothing_on_floor_two() -> void:
	_load_main(2)
	assert_eq(_hints().current_hint(), ControlHints.Hint.NONE)


func test_main_restart_keeps_learned_hints_hidden() -> void:
	_load_main(1)
	_tap_move()
	main.turns.submit_action(TurnAction.move())
	main.turns.submit_action(TurnAction.turn())
	assert_eq(_hints().current_hint(), ControlHints.Hint.NONE)
	main.restart()
	assert_eq(main.floor_index, 1)
	assert_eq(_hints().current_hint(), ControlHints.Hint.NONE)


func test_main_pulses_melee_next_to_an_awake_enemy_until_an_attack() -> void:
	_load_main(1)
	var demons: Array = main.enemies.filter(func(e: Object) -> bool: return e is BasicDemon)
	assert_gt(demons.size(), 0)
	var demon: BasicDemon = demons[0]
	var melee_button: TextureButton = main.get_node("Hud/ActionButtons").get_button(GameActions.MELEE)
	demon.cell = main.player.cell + Vector2i.RIGHT
	main._refresh()
	assert_false(_hints().is_melee_pulsing(), "a sleeping enemy doesn't count")
	demon.awake = true
	main._refresh()
	assert_true(_hints().is_melee_pulsing())
	main.turns.submit_action(TurnAction.melee())
	assert_false(_hints().is_melee_pulsing())
	assert_eq(melee_button.self_modulate, Color.WHITE)
