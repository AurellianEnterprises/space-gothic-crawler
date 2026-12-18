extends GutTest
## End-to-end tests: synthetic keys, touches and button presses go through Godot's
## real input pipeline and should come out as turn-system actions.

const N := Facing.Dir.NORTH
const E := Facing.Dir.EAST
const S := Facing.Dir.SOUTH
const W := Facing.Dir.WEST

## The viewport center, which is where taps are measured from without a player node.
var center: Vector2
var player: PlayerState
var turns: TurnManager
var input: PlayerInput
var gestures: TouchGestures
var buttons: ActionButtons
var actions: Array[TurnAction]


func before_each() -> void:
	player = PlayerState.new(Vector2i(2, 2))
	turns = TurnManager.new()
	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	actions = []
	turns.player_acted.connect(func(action: TurnAction) -> void: actions.append(action))

	# A viewport of its own keeps GUT's panel from catching the touches.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	center = Vector2(540, 960)
	input = PlayerInput.new()
	input.setup(player, PlayerMovement.new(grid, player, turns), turns)
	add_child_autofree(input)
	gestures = TouchGestures.new()
	viewport.add_child(gestures)
	buttons = ActionButtons.new()
	viewport.add_child(buttons)
	await wait_process_frames(2)


func _key(physical_keycode: Key, echo: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		event.echo = echo and pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _touch(position: Vector2, pressed: bool, index: int = 0, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = position
	event.pressed = pressed
	event.index = index
	event.canceled = canceled
	gestures.get_viewport().push_input(event, true)
	Input.flush_buffered_events()


## Like a real finger: press, drag if it travels, lift.
func _swipe(from: Vector2, travel: Vector2) -> void:
	_touch(from, true)
	if travel != Vector2.ZERO:
		var drag := InputEventScreenDrag.new()
		drag.position = from + travel
		drag.relative = travel
		gestures.get_viewport().push_input(drag, true)
	_touch(from + travel, false)


func _assert_state(cell: Vector2i, facing: Facing.Dir, turn: int) -> void:
	assert_eq(player.cell, cell, "cell")
	assert_eq(player.facing, facing, "facing")
	assert_eq(turns.get_turn(), turn, "turn")


func test_arrows_and_wasd_move() -> void:
	_key(KEY_RIGHT)
	_assert_state(Vector2i(3, 2), E, 0)
	assert_eq(turns.action_points, 1)
	_key(KEY_DOWN)
	_assert_state(Vector2i(3, 3), S, 1)
	assert_eq(turns.action_points, 2)
	_key(KEY_LEFT)
	_assert_state(Vector2i(2, 3), W, 1)
	assert_eq(turns.action_points, 1)
	_key(KEY_UP)
	_assert_state(Vector2i(2, 2), N, 2)
	assert_eq(turns.action_points, 2)
	_key(KEY_D)
	_assert_state(Vector2i(3, 2), E, 2)
	assert_eq(turns.action_points, 1)
	_key(KEY_S)
	_assert_state(Vector2i(3, 3), S, 3)
	assert_eq(turns.action_points, 2)
	_key(KEY_A)
	_assert_state(Vector2i(2, 3), W, 3)
	assert_eq(turns.action_points, 1)
	_key(KEY_W)
	_assert_state(Vector2i(2, 2), N, 4)
	assert_eq(turns.action_points, 2)


func test_q_and_e_turn_relative_to_facing() -> void:
	_key(KEY_E)
	_assert_state(Vector2i(2, 2), E, 0)
	assert_eq(turns.action_points, 1)
	_key(KEY_E)
	_assert_state(Vector2i(2, 2), S, 1)
	assert_eq(turns.action_points, 2)
	_key(KEY_Q)
	_assert_state(Vector2i(2, 2), E, 1)
	assert_eq(turns.action_points, 1)


func test_attack_and_wait_keys_submit_their_action() -> void:
	for key: Key in [KEY_J, KEY_K, KEY_L, KEY_SPACE]:
		_key(key)
	assert_eq(
		actions.map(func(action: TurnAction) -> TurnAction.Type: return action.type),
		[
			TurnAction.Type.MELEE,
			TurnAction.Type.RANGED,
			TurnAction.Type.UTILITY,
			TurnAction.Type.WAIT,
		]
	)
	_assert_state(Vector2i(2, 2), N, 4)


func test_wait_key_only_waits_when_the_interaction_handler_declines() -> void:
	# An array, because lambdas can't change captured local variables.
	var calls: Array[bool] = []
	input.set_interaction_handler(func() -> bool:
		calls.append(true)
		return false)
	_key(KEY_SPACE)
	assert_eq(calls.size(), 1)
	assert_eq(actions.size(), 1)
	assert_eq(actions[0].type, TurnAction.Type.WAIT)

	input.set_interaction_handler(func() -> bool:
		calls.append(true)
		return true)
	_key(KEY_SPACE)
	assert_eq(calls.size(), 2)
	assert_eq(actions.size(), 1, "the handler used the press, so there is no wait")
	_assert_state(Vector2i(2, 2), N, 1)


func test_attack_keys_use_player_attacks_when_configured() -> void:
	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	var target := DamageableEntity.new(Vector2i(2, 1), CombatConfig.DUMMY_HP)
	var attacks := PlayerAttacks.new(grid, player, turns, [target])
	input.setup(player, PlayerMovement.new(grid, player, turns), turns, attacks)
	watch_signals(attacks)
	watch_signals(input)

	_key(KEY_J)
	assert_eq(target.hp, CombatConfig.DUMMY_HP - CombatConfig.MELEE_DAMAGE)
	assert_signal_emit_count(attacks, "melee_resolved", 1)

	# Pressing K toggles ranged aim mode without spending AP; pressing K again cancels.
	_key(KEY_K)
	assert_true(input.ranged_aiming)
	assert_eq(turns.get_turn(), 1)
	_key(KEY_K)
	assert_false(input.ranged_aiming)
	assert_eq(turns.get_turn(), 1)

	# Aiming then tapping a highlighted cone tile fires and exits aim mode.
	_key(KEY_K)
	assert_true(input.ranged_aiming)
	assert_false(input.try_tap_cell(Vector2i(2, 3)), "behind knight rejected while aiming")
	assert_true(input.ranged_aiming)
	assert_true(input.try_tap_cell(Vector2i(2, 1)))
	assert_false(input.ranged_aiming)
	assert_eq(
		target.hp, CombatConfig.DUMMY_HP - CombatConfig.MELEE_DAMAGE - CombatConfig.RANGED_DAMAGE
	)
	assert_signal_emit_count(attacks, "ranged_resolved", 1)
	_assert_state(Vector2i(2, 2), N, 2)


func test_holding_a_key_does_not_repeat() -> void:
	_key(KEY_RIGHT, true)
	_assert_state(Vector2i(2, 2), N, 0)
	assert_eq(turns.action_points, 2)


func test_pause_is_a_signal_and_not_a_turn() -> void:
	watch_signals(input)
	_key(KEY_ESCAPE)
	_key(KEY_P)
	assert_signal_emit_count(input, "pause_requested", 2)
	assert_eq(actions.size(), 0)


func test_without_setup_actions_are_ignored() -> void:
	input.setup(null, null, null)
	_key(KEY_RIGHT)
	_assert_state(Vector2i(2, 2), N, 0)
	assert_eq(turns.action_points, 2)


func test_swipe_turns_each_way_for_one_ap_and_never_moves() -> void:
	_swipe(center, Vector2(200, 0))
	_assert_state(Vector2i(2, 2), E, 0)
	assert_eq(turns.action_points, 1)
	_swipe(center, Vector2(0, 200))
	_assert_state(Vector2i(2, 2), S, 1)
	assert_eq(turns.action_points, 2)
	_swipe(center, Vector2(-200, 0))
	_assert_state(Vector2i(2, 2), W, 1)
	assert_eq(turns.action_points, 1)
	_swipe(center, Vector2(0, -200))
	_assert_state(Vector2i(2, 2), N, 2)
	assert_eq(turns.action_points, 2)
	assert_eq(actions.size(), 4)
	for action in actions:
		assert_eq(action.type, TurnAction.Type.TURN)


func test_swipe_toward_current_facing_changes_nothing_and_is_free() -> void:
	_swipe(center, Vector2(0, -200))
	_assert_state(Vector2i(2, 2), N, 0)
	assert_eq(turns.action_points, 2)
	assert_eq(actions.size(), 0)


func test_swipe_while_aiming_turns_and_leaves_aim_mode_without_firing() -> void:
	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	var target := DamageableEntity.new(Vector2i(3, 2), CombatConfig.DUMMY_HP)
	var attacks := PlayerAttacks.new(grid, player, turns, [target])
	input.setup(player, PlayerMovement.new(grid, player, turns), turns, attacks)
	watch_signals(attacks)
	_key(KEY_K)
	assert_true(input.ranged_aiming)
	_swipe(center, Vector2(200, 0))
	assert_false(input.ranged_aiming)
	_assert_state(Vector2i(2, 2), E, 0)
	assert_eq(turns.action_points, 1)
	assert_signal_emit_count(attacks, "ranged_resolved", 0)
	assert_eq(target.hp, CombatConfig.DUMMY_HP)


func test_tap_on_knight_tile_turns_in_place_toward_any_side() -> void:
	_swipe(center + Vector2(0, 35), Vector2.ZERO)
	_assert_state(Vector2i(2, 2), S, 0)
	assert_eq(turns.action_points, 1)
	_swipe(center + Vector2(-35, 0), Vector2.ZERO)
	_assert_state(Vector2i(2, 2), W, 1)
	assert_eq(turns.action_points, 2)


func test_tap_is_measured_from_the_player_node() -> void:
	var knight := Node2D.new()
	knight.position = Vector2(100, 300)
	gestures.add_sibling(knight)
	gestures.player_node = knight
	_swipe(Vector2(140, 300), Vector2.ZERO)
	_assert_state(Vector2i(2, 2), E, 0)
	assert_eq(turns.action_points, 1)


func test_try_tap_cell_moves_to_reachable_tile_and_respects_disabled_input() -> void:
	assert_true(input.try_tap_cell(Vector2i(4, 2)))
	_assert_state(Vector2i(4, 2), E, 0)
	assert_eq(turns.action_points, 1)
	input.set_process_unhandled_input(false)
	assert_false(input.try_tap_cell(Vector2i(2, 2)))
	_assert_state(Vector2i(4, 2), E, 0)
	input.set_process_unhandled_input(true)


func test_second_finger_is_ignored() -> void:
	_touch(center, true, 0)
	_touch(center, true, 1)
	_touch(center + Vector2(0, 200), false, 1)
	assert_eq(actions.size(), 0)
	_touch(center + Vector2(200, 0), false, 0)
	_assert_state(Vector2i(2, 2), E, 0)
	assert_eq(turns.action_points, 1)


func test_canceled_touch_does_nothing_and_the_next_one_works() -> void:
	_touch(center, true)
	_touch(center + Vector2(200, 0), false, 0, true)
	assert_eq(actions.size(), 0)
	_swipe(center, Vector2(200, 0))
	_assert_state(Vector2i(2, 2), E, 0)
	assert_eq(turns.action_points, 1)


func test_losing_app_focus_forgets_the_finger() -> void:
	_touch(center, true, 1)
	gestures.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_swipe(center, Vector2(200, 0))
	_assert_state(Vector2i(2, 2), E, 0)
	assert_eq(turns.action_points, 1)


func _get_button(action: StringName) -> TextureButton:
	return buttons.find_child(action, true, false) as TextureButton


func test_clicking_each_button_submits_its_action() -> void:
	var expected := {
		GameActions.MELEE: TurnAction.Type.MELEE,
		GameActions.RANGED: TurnAction.Type.RANGED,
		GameActions.UTILITY: TurnAction.Type.UTILITY,
		GameActions.WAIT_INTERACT: TurnAction.Type.WAIT,
	}
	for action: StringName in expected:
		actions.clear()
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = _get_button(action).get_global_rect().get_center()
			event.global_position = event.position
			event.pressed = pressed
			buttons.get_viewport().push_input(event, true)
		Input.flush_buffered_events()
		assert_eq(actions.size(), 1, action)
		if actions.size() == 1:
			assert_eq(actions[0].type, expected[action], action)


func test_sliding_off_a_button_cancels_it_and_is_not_a_gesture() -> void:
	_swipe(_get_button(GameActions.MELEE).get_global_rect().get_center(), Vector2(0, -600))
	_assert_state(Vector2i(2, 2), N, 0)
	assert_eq(turns.action_points, 2)


## Godot also sends a mouse click for every touch and a touch for every click.
## In the main window, where that happens, one press must still cost one turn.
func test_one_tap_or_click_on_a_button_is_one_action() -> void:
	assert_true(Input.emulate_touch_from_mouse, "project setting")
	assert_true(Input.emulate_mouse_from_touch, "project setting")
	var layer := CanvasLayer.new()
	layer.layer = 1000
	add_child_autofree(layer)
	buttons = ActionButtons.new()
	layer.add_child(buttons)
	layer.add_child(TouchGestures.new())
	await wait_process_frames(2)
	var root := get_tree().root
	var point := (
		root.get_final_transform()
		* _get_button(GameActions.MELEE).get_global_rect().get_center()
	)
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = point
		touch.pressed = pressed
		Input.parse_input_event(touch)
	Input.flush_buffered_events()
	assert_eq(actions.size(), 1, "tap")
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.global_position = point
		click.pressed = pressed
		Input.parse_input_event(click)
	Input.flush_buffered_events()
	assert_eq(actions.size(), 2, "tap, then click")


func test_buttons_fit_the_bottom_of_the_portrait_screen() -> void:
	var screen := Rect2(0, 0, 1080, 1920)
	for entry: Dictionary in InputConfig.BUTTONS:
		var button := _get_button(entry["action"])
		var rect := button.get_global_rect()
		assert_true(screen.encloses(rect), "%s on screen: %s" % [button.name, rect])
		assert_eq(rect.size, Vector2.ONE * InputConfig.BUTTON_SIZE)
		assert_eq(rect.end.y, 1920.0 - InputConfig.BUTTON_BOTTOM_MARGIN)
		assert_not_null(button.texture_normal)
