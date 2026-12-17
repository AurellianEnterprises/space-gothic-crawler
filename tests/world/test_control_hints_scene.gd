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


func test_main_shows_swipe_on_floor_one_and_moving_advances_it() -> void:
	_load_main(1)
	assert_eq(_hints().current_hint(), ControlHints.Hint.SWIPE)
	main.turns.submit_action(TurnAction.move())
	assert_eq(_hints().current_hint(), ControlHints.Hint.TAP)


func test_main_shows_nothing_on_floor_two() -> void:
	_load_main(2)
	assert_eq(_hints().current_hint(), ControlHints.Hint.NONE)


func test_main_restart_keeps_learned_hints_hidden() -> void:
	_load_main(1)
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
