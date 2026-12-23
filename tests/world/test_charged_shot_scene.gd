extends GutTest
## Scene tests for #302: Charged Shot dual-button mode toggle, aim/cancel X button,
## longer narrower blue cone, steady muzzle effect, delayed line shot after enemy turns,
## audio/haptic timing, and legacy `charging: true` save compatibility.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)
const TOUGH_HP := 99


class _CallbackActor extends RefCounted:
	var fn: Callable

	func _init(callback: Callable) -> void:
		fn = callback

	func take_turn(turn: int) -> void:
		fn.call(turn)


func _scene(seed_value: int = 42) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = seed_value
	main.floor_index = 1
	viewport.add_child(main)
	main._unregister_enemies()
	return {"viewport": viewport, "main": main}


func _root_scene(seed_value: int = 42) -> Node2D:
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = seed_value
	main.floor_index = 1
	main.get_node("Hud").layer = 1000
	add_child_autofree(main)
	main._unregister_enemies()
	return main


func _press(target_viewport: Viewport, action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		target_viewport.push_input(event, true)
	Input.flush_buffered_events()


func _tap_root_point(point: Vector2) -> void:
	var mapped := get_tree().root.get_final_transform() * point
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = mapped
		touch.pressed = pressed
		Input.parse_input_event(touch)
	Input.flush_buffered_events()


func _clear_arena(
	main: Node2D, origin: Vector2i, facing: Facing.Dir = Facing.Dir.EAST, radius: int = 10
) -> void:
	main.player.cell = origin
	main.player.facing = facing
	for enemy: DamageableEntity in main.enemies:
		enemy.cell = Vector2i(0, 0)
		enemy.awake = false
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var c := origin + Vector2i(dx, dy)
			if main.floor_data.grid.is_in_bounds(c):
				main.floor_data.grid.set_cell(c, GridMapData.Cell.FLOOR)
				main.floor_data.grid.cover.erase(c)
	main._refresh()


func _buy_charged_shot(main: Node2D) -> void:
	main.upgrades.apply_purchase([&"true_aim", &"piercing_shot", &"charged_shot"] as Array[StringName])


func test_charge_colors_and_cancel_icon_are_valid() -> void:
	var fill := MovementRangeView.CHARGE_FILL
	assert_true(fill.b > fill.r * 1.2 and fill.b > fill.g * 1.2, "blue charged cone")
	for other: Color in [
		MovementRangeView.SHORT_MOVE_FILL, MovementRangeView.DASH_FILL, MovementRangeView.AIM_FILL
	]:
		assert_ne(fill, other)
	var cancel_tex: Texture2D = load(InputConfig.RANGED_CANCEL_ICON)
	assert_not_null(cancel_tex)
	var img := cancel_tex.get_image()
	assert_not_null(img)
	var center := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
	var bg := img.get_pixel(img.get_width() / 2, 20)
	assert_true(center.r > 0.9 and center.g > 0.9 and center.b > 0.9, "white X at center")
	assert_true(bg.r > 0.55 and bg.r > bg.g * 2.0 and bg.r > bg.b * 2.0, "red background")


func test_before_charged_shot_single_ranged_button_and_normal_aim_work() -> void:
	var main := _root_scene()
	var origin := Vector2i(10, 10)
	_clear_arena(main, origin)
	await wait_process_frames(2)

	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	var front := buttons.get_button(GameActions.RANGED)
	var back := buttons.get_ranged_back_button()
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	var knight: KnightView = main.get_node("World/Knight")
	assert_false(back.visible, "only one ranged button before charged_shot")
	assert_eq(front.texture_normal, load(InputConfig.RANGED_NORMAL_ICON))
	assert_false(knight.charge_muzzle.visible)

	# Tapping front enters normal aim with white X on red; tapping again cancels for free.
	_tap_root_point(front.get_global_rect().get_center())
	assert_true(main._player_input.ranged_aiming)
	assert_false(main._player_input.is_charged_aiming())
	assert_eq(front.texture_normal, load(InputConfig.RANGED_CANCEL_ICON))
	assert_false(view.aim_cells.is_empty())
	assert_true(view.charge_cells.is_empty())
	assert_false(knight.charge_muzzle.visible, "no muzzle glow in normal aim")
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(main.turns.get_turn(), 0)

	_tap_root_point(front.get_global_rect().get_center())
	assert_false(main._player_input.ranged_aiming)
	assert_eq(front.texture_normal, load(InputConfig.RANGED_NORMAL_ICON))
	assert_true(view.aim_cells.is_empty())
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(main.turns.get_turn(), 0)


func test_dual_button_swap_cancel_x_and_non_overlapping_touch_areas() -> void:
	var main := _root_scene()
	var origin := Vector2i(10, 10)
	_clear_arena(main, origin)
	_buy_charged_shot(main)
	main.has_potion = true
	main._refresh()
	await wait_process_frames(2)

	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	var front := buttons.get_button(GameActions.RANGED)
	var back := buttons.get_ranged_back_button()
	var normal_icon := load(InputConfig.RANGED_NORMAL_ICON)
	var charged_icon := load(InputConfig.RANGED_CHARGED_ICON)
	var cancel_icon := load(InputConfig.RANGED_CANCEL_ICON)

	assert_true(back.visible, "back button shows once charged_shot is owned")
	assert_true(back.show_behind_parent, "back button renders behind front")
	assert_lt(back.size.x, front.size.x, "back button is smaller")
	assert_lt(back.size.y, front.size.y, "back button is smaller")
	var front_rect := front.get_global_rect()
	var back_rect := back.get_global_rect()
	assert_true(front_rect.intersects(back_rect), "back sits partially behind front")
	assert_true(Rect2(0, 0, SCREEN.x, SCREEN.y).encloses(back_rect), "back fits inside screen")
	for other_action: StringName in [
		GameActions.MELEE, GameActions.UTILITY, GameActions.WAIT_INTERACT
	]:
		assert_false(
			back_rect.intersects(buttons.get_button(other_action).get_global_rect()),
			"back button must not overlap %s" % other_action
		)
	var potion_btn: TextureButton = main.get_node("Hud/PotionButton").get_button()
	assert_false(
		back_rect.intersects(potion_btn.get_global_rect()),
		"back button must not overlap potion button"
	)

	# Starts in normal mode: front = normal, back = charged.
	assert_false(main._player_input.charged_mode)
	assert_eq(front.texture_normal, normal_icon)
	assert_eq(back.texture_normal, charged_icon)

	# Tap exposed area of back button -> swaps modes without spending AP, starting aim, or firing.
	var back_tap := Vector2(back_rect.get_center().x, back_rect.position.y + 20.0)
	assert_false(front_rect.has_point(back_tap))
	_tap_root_point(back_tap)
	assert_true(main._player_input.charged_mode)
	assert_false(main._player_input.ranged_aiming)
	assert_false(main.attacks.has_pending_charged_shot())
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(front.texture_normal, charged_icon)
	assert_eq(back.texture_normal, normal_icon)

	# Tapping the overlapped strip hits the front button (enters charged aim, does not swap).
	var overlap_point := Vector2(back_rect.get_center().x, front_rect.position.y + 10.0)
	assert_true(front_rect.has_point(overlap_point) and back_rect.has_point(overlap_point))
	_tap_root_point(overlap_point)
	assert_true(main._player_input.charged_mode, "overlap belongs to front button")
	assert_true(main._player_input.is_charged_aiming())
	assert_eq(front.texture_normal, cancel_icon)
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)

	# Tap the X (front button) -> cancels charged aim for free without firing.
	_tap_root_point(front_rect.get_center())
	assert_false(main._player_input.ranged_aiming)
	assert_true(main._player_input.charged_mode)
	assert_eq(front.texture_normal, charged_icon)
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(main.turns.get_turn(), 0)

	# Tap back button again -> swaps back to normal mode.
	_tap_root_point(back_tap)
	assert_false(main._player_input.charged_mode)
	assert_eq(front.texture_normal, normal_icon)
	assert_eq(back.texture_normal, charged_icon)


func test_normal_mode_with_upgrade_keeps_immediate_shot_and_run_and_gun() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(10, 10)
	_clear_arena(main, origin)
	_buy_charged_shot(main)
	main.upgrades.apply_purchase([&"run_and_gun"] as Array[StringName])
	var first := DamageableEntity.new(origin + Vector2i(2, 0), TOUGH_HP)
	var second := DamageableEntity.new(origin + Vector2i(4, 0), TOUGH_HP)
	main.attacks.add_target(first)
	main.attacks.add_target(second)

	assert_false(main._player_input.charged_mode)
	_press(viewport, GameActions.RANGED)
	assert_true(main._player_input.ranged_aiming)
	assert_true(main._player_input.try_tap_cell(first.cell))
	assert_eq(main.turns.get_turn(), 0, "normal mode keeps Run and Gun 1-AP discount")
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS - 1)
	var dmg: int = main.upgrades.ranged_damage()
	assert_eq(first.hp, TOUGH_HP - dmg, "normal shot fires immediately")
	assert_eq(second.hp, TOUGH_HP - dmg, "normal shot keeps Piercing Shot")


func test_charged_aim_shows_longer_narrower_blue_cone_and_steady_muzzle_glow() -> void:
	assert_gt(CombatConfig.CHARGED_CONE_RANGE, CombatConfig.RANGED_CONE_RANGE)
	assert_almost_eq(
		CombatConfig.CHARGED_CONE_HALF_ANGLE_DEG,
		float(CombatConfig.RANGED_CONE_HALF_ANGLE_DEG) * 0.75,
		0.01
	)

	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(10, 10)
	_clear_arena(main, origin, Facing.Dir.EAST, 10)
	_buy_charged_shot(main)
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	var knight: KnightView = main.get_node("World/Knight")
	assert_eq(knight.charge_muzzle.position, KnightView.MUZZLE_OFFSET)
	assert_false(knight.charge_muzzle.visible)

	# Switch to charged mode: no cone or muzzle yet.
	_press(viewport, GameActions.RANGED_MODE)
	assert_true(main._player_input.charged_mode)
	assert_true(view.charge_cells.is_empty())
	assert_false(knight.charge_muzzle.visible)

	# Enter charged aim: blue cone longer than 5 and narrower than 45 degrees + muzzle glow.
	_press(viewport, GameActions.RANGED)
	assert_true(main._player_input.is_charged_aiming())
	assert_true(knight.charge_muzzle.visible, "steady muzzle glow shows during charged aim")
	assert_true(view.aim_cells.is_empty())
	assert_true(view.short_move_cells.is_empty())
	assert_has(view.charge_cells, origin + Vector2i(CombatConfig.CHARGED_CONE_RANGE, 0))
	assert_does_not_have(view.charge_cells, origin + Vector2i(CombatConfig.CHARGED_CONE_RANGE + 1, 0))
	assert_has(view.charge_cells, origin + Vector2i(5, 3), "31 deg inside 33.75 deg cone")
	assert_has(main.attacks.get_ranged_cone_cells(), origin + Vector2i(3, 3))
	assert_does_not_have(view.charge_cells, origin + Vector2i(3, 3), "45 deg outside narrower cone")
	assert_does_not_have(view.charge_cells, origin + Vector2i(-1, 0))

	# Blockers (wall, closed door, pillar, crate) exclude themselves and tiles behind them.
	var blocker := origin + Vector2i(3, 0)
	var behind := origin + Vector2i(6, 0)
	for kind: String in ["wall", "door", "pillar", "crate"]:
		_clear_arena(main, origin, Facing.Dir.EAST, 10)
		match kind:
			"wall":
				main.floor_data.grid.set_cell(blocker, GridMapData.Cell.WALL)
			"door":
				main.floor_data.grid.set_cell(blocker, GridMapData.Cell.DOOR_CLOSED)
			"pillar":
				main.floor_data.grid.set_cell(blocker, GridMapData.Cell.WALL)
				main.floor_data.grid.cover[blocker] = GridMapData.Cover.PILLAR
			"crate":
				main.floor_data.grid.set_cell(blocker, GridMapData.Cell.WALL)
				main.floor_data.grid.cover[blocker] = GridMapData.Cover.CRATE
		main._refresh_movement_ranges()
		assert_does_not_have(view.charge_cells, blocker, kind)
		assert_does_not_have(view.charge_cells, behind, kind)

	# Cancel charged aim clears cone and muzzle glow.
	_press(viewport, GameActions.RANGED)
	assert_false(main._player_input.ranged_aiming)
	assert_false(knight.charge_muzzle.visible, "cancel clears muzzle glow")
	assert_true(view.charge_cells.is_empty())


func test_delayed_charged_shot_resolves_after_enemies_hit_step_off_and_step_onto() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(10, 10)
	_clear_arena(main, origin, Facing.Dir.EAST, 10)
	_buy_charged_shot(main)
	main.upgrades.apply_purchase([&"run_and_gun"] as Array[StringName])
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	var knight: KnightView = main.get_node("World/Knight")
	var effects: AttackEffects = main.get_node("World/AttackEffects")

	# Case 1: Two enemies stay on the committed line. Tapping a closer tile extends through them.
	# Verify committed line + muzzle stay visible across a rendered frame with input locked before
	# the shot visual fires, hits ONLY the first enemy (no piercing), and ends turn despite Run and Gun.
	var first := DamageableEntity.new(origin + Vector2i(4, 0), TOUGH_HP)
	var second := DamageableEntity.new(origin + Vector2i(7, 0), TOUGH_HP)
	main.attacks.add_target(first)
	main.attacks.add_target(second)
	var spy_state := {"acted_before_shot": false}
	var spy := _CallbackActor.new(func(_turn: int) -> void:
		spy_state["acted_before_shot"] = (
			first.hp == TOUGH_HP and main.attacks.has_pending_charged_shot()
		)
	)
	main.turns.register_actor(spy)

	_press(viewport, GameActions.RANGED_MODE)
	_press(viewport, GameActions.RANGED)
	main.sound.clear_history()
	main.haptics.pulse_count = 0
	effects.clear()
	assert_true(main._player_input.try_tap_cell(origin + Vector2i(2, 0)))
	assert_true(spy_state["acted_before_shot"], "enemies act before the shot resolves")

	# Across a visible presentation frame, the blue line and muzzle stay rendered before the shot,
	# movement ranges do not overwrite them, and player input stays locked.
	await wait_process_frames(1)
	assert_true(main.turns.has_pending_turn_end(), "turn end deferred across visible frame")
	assert_false(main.turns.is_waiting_for_player(), "input locked during blue line presentation")
	assert_true(main.attacks.has_pending_charged_shot())
	assert_has(view.charge_cells, origin + Vector2i(7, 0), "blue line extends past tapped tile on rendered frame")
	assert_true(view.short_move_cells.is_empty(), "movement ranges do not overwrite blue line on rendered frame")
	assert_true(knight.charge_muzzle.visible, "muzzle stays lit across visible presentation frame")
	assert_eq(effects.get_child_count(), 0, "shot visual waits until after blue line presentation")
	assert_eq(first.hp, TOUGH_HP, "damage waits until shot resolves")
	assert_true(main.sound.last_played.is_empty(), "sound waits for resolution")
	assert_eq(main.haptics.pulse_count, 0, "haptic waits for resolution")

	# Input attempts during the presentation frame are ignored and cannot cancel or swap modes.
	_press(viewport, GameActions.MELEE)
	_press(viewport, GameActions.RANGED_MODE)
	_press(viewport, GameActions.RANGED)
	_press(viewport, GameActions.WAIT_INTERACT)
	_press(viewport, GameActions.PAUSE)
	assert_false(main._player_input.try_tap_cell(origin + Vector2i(1, 0)))
	assert_true(main._player_input.charged_mode, "mode swap locked during hold")
	assert_false(main._player_input.ranged_aiming)
	assert_false(main.get_node("Hud/PauseMenu").visible, "pause locked during hold")

	await wait_for_signal(main.turns.turn_ended, 1.0)
	assert_false(main.turns.has_pending_turn_end())
	assert_true(main.turns.is_waiting_for_player(), "input unlocks after shot resolves")
	assert_eq(main.turns.get_turn(), 1, "charged shot ends turn even with Run and Gun")
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_false(main.attacks.has_pending_charged_shot())
	assert_false(knight.charge_muzzle.visible, "muzzle clears after shot resolves")
	assert_true(view.charge_cells.is_empty(), "committed blue line clears after resolution")
	assert_false(view.short_move_cells.is_empty(), "movement ranges return after resolution")
	assert_eq(first.hp, TOUGH_HP - CombatConfig.CHARGED_SHOT_DAMAGE, "first live enemy takes charged damage")
	assert_eq(second.hp, TOUGH_HP, "charged shot hits one enemy only (no piercing)")
	assert_eq(main.sound.last_played.count(&"charge_release"), 1)
	assert_eq(main.sound.last_played.count(&"shot"), 0)
	assert_eq(main.haptics.pulse_count, 1)
	var shot := effects.get_child(-1) as PlasmaShot
	assert_not_null(shot)
	assert_eq(shot.destination, WorldConfig.cell_center(first.cell))
	main.turns.unregister_actor(spy)
	main.attacks.remove_target(first)
	main.attacks.remove_target(second)

	# Case 2: Enemy starts on the committed line and steps OFF during enemy turn -> miss, 0 damage.
	var dodger := DamageableEntity.new(origin + Vector2i(4, 0), TOUGH_HP)
	main.attacks.add_target(dodger)
	var step_off := _CallbackActor.new(func(_turn: int) -> void:
		dodger.cell = origin + Vector2i(4, 1)
	)
	main.turns.register_actor(step_off)
	_press(viewport, GameActions.RANGED)
	effects.clear()
	assert_true(main._player_input.try_tap_cell(origin + Vector2i(4, 0)))
	await wait_for_signal(main.turns.turn_ended, 1.0)
	assert_eq(dodger.hp, TOUGH_HP, "enemy stepping off the line avoids all damage")
	var miss_shot := effects.get_child(-1) as PlasmaShot
	assert_not_null(miss_shot)
	assert_eq(
		miss_shot.destination,
		WorldConfig.cell_center(origin + Vector2i(CombatConfig.CHARGED_CONE_RANGE, 0))
	)
	main.turns.unregister_actor(step_off)
	main.attacks.remove_target(dodger)

	# Case 3: Enemy starts OFF the committed line and steps ONTO it during enemy turn -> hit!
	var walker := DamageableEntity.new(origin + Vector2i(5, 1), TOUGH_HP)
	main.attacks.add_target(walker)
	var step_onto := _CallbackActor.new(func(_turn: int) -> void:
		walker.cell = origin + Vector2i(5, 0)
	)
	main.turns.register_actor(step_onto)
	_press(viewport, GameActions.RANGED)
	assert_true(main._player_input.try_tap_cell(origin + Vector2i(3, 0)))
	await wait_for_signal(main.turns.turn_ended, 1.0)
	assert_eq(walker.hp, TOUGH_HP - CombatConfig.CHARGED_SHOT_DAMAGE, "enemy stepping onto line is hit")
	main.turns.unregister_actor(step_onto)


func test_nothing_cancels_committed_shot_and_held_refusals_are_removed() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(10, 10)
	_clear_arena(main, origin, Facing.Dir.EAST, 10)
	_buy_charged_shot(main)
	main.has_potion = true
	main._refresh()

	# Switching to charged mode does not block interact, potion, elevator tap, melee, utility or moves.
	_press(viewport, GameActions.RANGED_MODE)
	assert_true(main._player_input.charged_mode)
	assert_true(main._can_drink_potion())
	var elevator: Vector2i = main.floor_data.elevator_cell
	main.player.cell = elevator
	main._refresh()
	assert_true(main._gestures.tap_own_tile, "elevator tap works in charged mode")

	_clear_arena(main, origin, Facing.Dir.EAST, 10)
	var target := DamageableEntity.new(origin + Vector2i(5, 0), TOUGH_HP)
	main.attacks.add_target(target)
	# An enemy attacking and pinning the knight during enemy turns never cancels the committed shot.
	var attacker := _CallbackActor.new(func(_turn: int) -> void:
		main.apply_hit_to_player(1, origin + Vector2i.LEFT)
		main.turns.pinned = true
	)
	main.turns.register_actor(attacker)
	var hp_before: int = main.health.half_hearts
	_press(viewport, GameActions.RANGED)
	assert_true(main._player_input.try_tap_cell(origin + Vector2i(5, 0)))
	await wait_for_signal(main.turns.turn_ended, 1.0)
	assert_eq(main.health.half_hearts, hp_before - 1, "enemy hit still landed")
	assert_eq(
		target.hp,
		TOUGH_HP - CombatConfig.CHARGED_SHOT_DAMAGE,
		"hit/pin did not cancel committed charged shot"
	)


func test_lethal_enemy_turn_still_resolves_committed_charged_shot_once() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(10, 10)
	_clear_arena(main, origin, Facing.Dir.EAST, 10)
	_buy_charged_shot(main)
	main.health.half_hearts = 1
	var target := DamageableEntity.new(origin + Vector2i(4, 0), TOUGH_HP)
	main.attacks.add_target(target)
	var killer := _CallbackActor.new(func(_turn: int) -> void:
		main.apply_hit_to_player(1, origin + Vector2i.LEFT)
	)
	main.turns.register_actor(killer)
	var effects: AttackEffects = main.get_node("World/AttackEffects")

	_press(viewport, GameActions.RANGED_MODE)
	_press(viewport, GameActions.RANGED)
	main.sound.clear_history()
	main.haptics.pulse_count = 0
	effects.clear()
	assert_true(main._player_input.try_tap_cell(origin + Vector2i(4, 0)))
	assert_false(main.health.is_alive(), "enemy killed the knight")
	assert_false(main.attacks.has_pending_charged_shot(), "shot resolved rather than staying stuck")
	assert_eq(
		target.hp,
		TOUGH_HP - CombatConfig.CHARGED_SHOT_DAMAGE,
		"committed shot still damages target even on lethal enemy turn"
	)
	assert_eq(main.sound.last_played.count(&"charge_release"), 1, "charge_release plays once")
	assert_eq(main.haptics.pulse_count, 2, "lethal hit pulse plus charged release pulse")
	assert_eq(main.haptics.last_pulse_ms, FeedbackConfig.CHARGED_RELEASE_PULSE_MS)
	var shot := effects.get_child(-1) as PlasmaShot
	assert_not_null(shot, "shot visual still fires on lethal enemy turn")
	assert_eq(shot.destination, WorldConfig.cell_center(target.cell))


func test_autosave_during_charged_line_hold_flushes_shot_and_writes_consistent_save() -> void:
	var path := "user://test_charged_save_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(path)
	var slots := SaveSlots.new(path)
	var ctx := _scene(7)
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	main.save_slots = slots
	main.active_slot = 1
	var room: Rect2i = main.floor_data.rooms[0]
	var origin := Vector2i(-1, -1)
	var target_cell := Vector2i(-1, -1)
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x - 2):
			var c0 := Vector2i(x, y)
			var c1 := c0 + Vector2i(1, 0)
			var c2 := c0 + Vector2i(2, 0)
			if (
				main.floor_data.grid.is_walkable(c0)
				and main.floor_data.grid.is_walkable(c1)
				and main.floor_data.grid.is_walkable(c2)
			):
				origin = c0
				target_cell = c2
				break
		if origin != Vector2i(-1, -1):
			break
	assert_ne(origin, Vector2i(-1, -1))
	main.player.cell = origin
	main.player.facing = Facing.Dir.EAST
	_buy_charged_shot(main)
	var demon: BasicDemon = null
	for enemy in main.enemies:
		if enemy is BasicDemon:
			demon = enemy
			break
	assert_not_null(demon)
	demon.cell = target_cell
	demon.awake = false
	var hp_before := demon.hp
	main._refresh()

	_press(viewport, GameActions.RANGED_MODE)
	_press(viewport, GameActions.RANGED)
	assert_true(main._player_input.try_tap_cell(target_cell))
	await wait_process_frames(1)
	assert_true(main.turns.has_pending_turn_end(), "blue line hold active before suspend save")

	# App backgrounding during the hold flushes the shot first so the save is consistent.
	main._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_false(main.turns.has_pending_turn_end(), "suspend save flushed pending shot")
	assert_false(main.attacks.has_pending_charged_shot())
	assert_eq(demon.hp, maxi(0, hp_before - CombatConfig.CHARGED_SHOT_DAMAGE))
	var read_result := slots.read(1)
	assert_eq(read_result["error"], OK)
	var saved: Dictionary = read_result["snapshot"]
	assert_eq(RunSnapshot.validate(saved), OK, "saved snapshot is valid")
	assert_eq(saved["turn"], 1)
	assert_eq(saved["action_points"], CombatConfig.PLAYER_ACTION_POINTS)

	var restored: Node2D = _scene(7)["main"]
	assert_eq(restored.resume_from(saved), OK)
	assert_eq(restored.turns.get_turn(), 1)
	assert_eq(restored.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_false(restored.attacks.has_pending_charged_shot())
	slots.delete(1)
	DirAccess.remove_absolute(path)


func test_charged_release_vibration_plays_on_resolution_only() -> void:
	assert_gte(FeedbackConfig.CHARGED_RELEASE_PULSE_MS, FeedbackConfig.HEAVY_HIT_PULSE_MS)
	for enabled in [true, false]:
		var ctx := _scene()
		var main: Node2D = ctx["main"]
		var origin := Vector2i(10, 10)
		_clear_arena(main, origin, Facing.Dir.EAST, 10)
		_buy_charged_shot(main)
		main.haptics.enabled = enabled
		_press(ctx["viewport"], GameActions.RANGED_MODE)
		_press(ctx["viewport"], GameActions.RANGED)
		assert_eq(main.haptics.pulse_count, 0, "entering charged aim does not vibrate")
		assert_true(main._player_input.try_tap_cell(origin + Vector2i(3, 0)))
		assert_eq(main.haptics.pulse_count, 0, "committing does not vibrate before resolution")
		await wait_for_signal(main.turns.turn_ended, 1.0)
		assert_eq(main.turns.get_turn(), 1)
		assert_eq(main.haptics.pulse_count, 1 if enabled else 0)
		assert_eq(main.haptics.last_pulse_ms, FeedbackConfig.CHARGED_RELEASE_PULSE_MS if enabled else 0)


func test_legacy_save_with_charging_true_loads_without_stuck_charge() -> void:
	var main: Node2D = _scene(7)["main"]
	_buy_charged_shot(main)
	var snap := RunSnapshot.capture(main)
	assert_false(snap.has("charging"), "new saves omit legacy charging field")

	var legacy := snap.duplicate(true)
	legacy["charging"] = true
	var restored: Node2D = _scene(7)["main"]
	assert_eq(restored.resume_from(JSON.parse_string(JSON.stringify(legacy))), OK)
	assert_false(restored._player_input.ranged_aiming, "not stuck aiming")
	assert_false(restored.attacks.has_pending_charged_shot())
	var view: MovementRangeView = restored.get_node("World/MovementRangeView")
	var knight: KnightView = restored.get_node("World/Knight")
	assert_true(view.charge_cells.is_empty(), "no stuck charge line")
	assert_false(knight.charge_muzzle.visible, "no stuck muzzle glow")
	assert_false(RunSnapshot.capture(restored).has("charging"))

	# Knight can move freely after loading the legacy save (even without mobile_charge).
	var reachable: Array = restored.movement.reachable_cells()["short_move"]
	assert_false(reachable.is_empty())
	assert_true(restored._player_input.try_tap_cell(reachable.front()))

	# Invalid type on legacy field is still rejected cleanly.
	var bad := snap.duplicate(true)
	bad["charging"] = "yes"
	assert_ne(_scene(7)["main"].resume_from(JSON.parse_string(JSON.stringify(bad))), OK)


func _replay_charged_shot() -> Array:
	var ctx := _scene(777)
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(10, 10)
	_clear_arena(main, origin, Facing.Dir.EAST, 10)
	_buy_charged_shot(main)
	var demon := BasicDemon.new(origin + Vector2i(5, 1), main.floor_data.grid, main.player)
	demon.awake = true
	main.register_enemy(demon, DemonView.new(), RewardConfig.Tier.NORMAL)
	_press(viewport, GameActions.RANGED_MODE)
	_press(viewport, GameActions.RANGED)
	assert_true(main._player_input.try_tap_cell(origin + Vector2i(4, 0)))
	await wait_for_signal(main.turns.turn_ended, 1.0)
	var result := [main.turns.get_turn(), main.turns.action_points, demon.hp, demon.cell]
	ctx["viewport"].free()
	return result


func test_charged_shot_same_seed_replays_deterministically() -> void:
	assert_eq(await _replay_charged_shot(), await _replay_charged_shot())
