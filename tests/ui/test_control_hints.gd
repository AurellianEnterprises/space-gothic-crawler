extends GutTest
## ControlHints on its own: the swipe-to-turn hint, the melee pulse and when nothing shows.

var turns: TurnManager
var hints: ControlHints
var melee_button: TextureButton


func before_each() -> void:
	ControlHints.forget_learned()
	turns = TurnManager.new()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	melee_button = TextureButton.new()
	viewport.add_child(melee_button)
	hints = ControlHints.new()
	viewport.add_child(hints)
	hints.set_melee_button(melee_button)
	hints.watch(turns)


func after_all() -> void:
	ControlHints.forget_learned()


func _hand() -> TextureRect:
	return hints.get_node("Hand")


func test_hints_never_catch_touches() -> void:
	assert_eq(hints.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(_hand().mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_floor_one_shows_swipe_until_the_first_turn_then_nothing() -> void:
	hints.set_floor(1)
	assert_eq(hints.current_hint(), ControlHints.Hint.SWIPE)
	assert_true(_hand().visible)
	turns.submit_action(TurnAction.wait())
	assert_eq(hints.current_hint(), ControlHints.Hint.SWIPE, "waiting isn't turning")
	turns.submit_action(TurnAction.move())
	assert_eq(hints.current_hint(), ControlHints.Hint.SWIPE, "moving isn't turning")
	assert_true(_hand().visible)
	turns.submit_action(TurnAction.turn())
	assert_eq(hints.current_hint(), ControlHints.Hint.NONE)
	assert_false(_hand().visible)


func test_tap_move_hand_follows_its_target_and_hides_without_one() -> void:
	var input := PlayerInput.new()
	add_child_autofree(input)
	hints.watch_input(input)
	hints.set_floor(1)
	assert_eq(hints.current_hint(), ControlHints.Hint.NONE, "no highlighted tile yet")
	hints.show_tap_target(Vector2(0, -100))
	assert_eq(hints.current_hint(), ControlHints.Hint.TAP_MOVE)
	await wait_process_frames(1)
	var center := Vector2(540, 960)
	assert_almost_eq(_hand().get_global_rect().get_center(), center + Vector2(0, -100), Vector2.ONE)
	hints.show_tap_target(Vector2(100, 0))
	await wait_process_frames(1)
	assert_almost_eq(_hand().get_global_rect().get_center(), center + Vector2(100, 0), Vector2.ONE)
	hints.clear_tap_target()
	assert_eq(hints.current_hint(), ControlHints.Hint.NONE)
	assert_false(_hand().visible)


func test_hand_stays_above_the_action_buttons() -> void:
	hints.set_floor(1)
	await wait_process_frames(1)
	var hand_rect := _hand().get_global_rect()
	assert_lt(hand_rect.end.y, 1920.0 - InputConfig.BUTTON_BOTTOM_MARGIN - InputConfig.BUTTON_SIZE)


func test_melee_pulse_waits_for_an_adjacent_enemy_and_ends_on_attack() -> void:
	hints.set_floor(1)
	assert_false(hints.is_melee_pulsing())
	hints.set_enemy_adjacent(true)
	assert_true(hints.is_melee_pulsing())
	hints.set_enemy_adjacent(false)
	assert_false(hints.is_melee_pulsing(), "no pulse once the enemy steps away")
	assert_eq(melee_button.self_modulate, Color.WHITE)
	hints.set_enemy_adjacent(true)
	assert_true(hints.is_melee_pulsing())
	turns.submit_action(TurnAction.melee())
	assert_false(hints.is_melee_pulsing())
	assert_eq(melee_button.self_modulate, Color.WHITE)
	hints.set_enemy_adjacent(true)
	assert_false(hints.is_melee_pulsing(), "once learned it never comes back")


func test_nothing_shows_past_floor_one() -> void:
	hints.set_floor(2)
	hints.set_enemy_adjacent(true)
	assert_eq(hints.current_hint(), ControlHints.Hint.NONE)
	assert_false(_hand().visible)
	assert_false(hints.is_melee_pulsing())


func test_disabled_shows_nothing() -> void:
	hints.enabled = false
	hints.set_floor(1)
	hints.set_enemy_adjacent(true)
	assert_eq(hints.current_hint(), ControlHints.Hint.NONE)
	assert_false(hints.is_melee_pulsing())


func test_ranged_and_ap_pulses_need_floor_one() -> void:
	var ranged := TextureButton.new()
	hints.get_parent().add_child(ranged)
	hints.set_ranged_button(ranged)
	hints.set_floor(2)
	hints.set_enemy_in_cone(true)
	hints.set_action_points(0)
	assert_false(hints.is_ranged_pulsing())
	assert_false(hints.is_ap_pulsing())
	assert_false(ControlHints.has_learned(ControlHints.AP_OUT))


func test_ap_pulse_plays_once_and_never_again() -> void:
	var row := HBoxContainer.new()
	hints.get_parent().add_child(row)
	hints.set_ap_indicator(row)
	hints.set_floor(1)
	hints.set_action_points(2)
	assert_false(hints.is_ap_pulsing())
	hints.set_action_points(0)
	assert_true(hints.is_ap_pulsing())
	await wait_seconds(HintConfig.PULSE_SECONDS * 2.0 * HintConfig.AP_PULSE_COUNT + 0.2)
	assert_false(hints.is_ap_pulsing(), "the pulse ends by itself")
	assert_eq(row.modulate, Color.WHITE)
	hints.set_action_points(0)
	assert_false(hints.is_ap_pulsing(), "only the first time")


func test_ranged_pulse_never_catches_touches() -> void:
	var ranged := TextureButton.new()
	hints.get_parent().add_child(ranged)
	hints.set_ranged_button(ranged)
	hints.set_floor(1)
	hints.set_enemy_in_cone(true)
	assert_true(hints.is_ranged_pulsing())
	# The pulse only tints the real button; nothing is drawn over it.
	assert_eq(hints.get_child_count(), 1)
	assert_eq(hints.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	hints.set_enemy_in_cone(false)
	assert_false(hints.is_ranged_pulsing())
	assert_eq(ranged.modulate, Color.WHITE)


func test_learned_hints_stay_gone_for_a_new_run_this_session() -> void:
	hints.set_floor(1)
	turns.submit_action(TurnAction.move())
	turns.submit_action(TurnAction.turn())
	# A restart brings a new turn manager and floor 1 again.
	var new_turns := TurnManager.new()
	hints.watch(new_turns)
	hints.set_floor(1)
	assert_eq(hints.current_hint(), ControlHints.Hint.NONE)
	turns.submit_action(TurnAction.melee())
	hints.set_enemy_adjacent(true)
	assert_true(hints.is_melee_pulsing(), "the old run's manager no longer counts")
