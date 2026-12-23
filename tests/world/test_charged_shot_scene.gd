extends GutTest
## Scene tests for #258: Charged Shot charge, turn, refusals, release, blue line and save field.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)
const TOUGH_HP := 99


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


func _press(target_viewport: Viewport, action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		target_viewport.push_input(event, true)
	Input.flush_buffered_events()


func _clear_arena(main: Node2D, origin: Vector2i, facing: Facing.Dir = Facing.Dir.EAST) -> void:
	main.player.cell = origin
	main.player.facing = facing
	for enemy: DamageableEntity in main.enemies:
		enemy.cell = Vector2i(0, 0)
		enemy.awake = false
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var c := origin + Vector2i(dx, dy)
			if main.floor_data.grid.is_in_bounds(c):
				main.floor_data.grid.set_cell(c, GridMapData.Cell.FLOOR)
				main.floor_data.grid.cover.erase(c)
	main._refresh()


func _buy_charged_shot(main: Node2D) -> void:
	main.upgrades.apply_purchase([&"true_aim", &"piercing_shot", &"charged_shot"] as Array[StringName])


func test_charge_colors_are_blue_and_distinct() -> void:
	var fill := MovementRangeView.CHARGE_FILL
	assert_true(fill.b > fill.r * 1.2 and fill.b > fill.g * 1.2, "blue")
	for other: Color in [
		MovementRangeView.SHORT_MOVE_FILL, MovementRangeView.DASH_FILL, MovementRangeView.AIM_FILL
	]:
		assert_ne(fill, other)


func test_without_upgrade_ranged_button_still_opens_aim_mode() -> void:
	var ctx := _scene()
	var main: Node2D = ctx["main"]
	_clear_arena(main, Vector2i(8, 8))
	_press(ctx["viewport"], GameActions.RANGED)
	assert_true(main._player_input.ranged_aiming)
	assert_false(main._player_input.charging)
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	assert_true(view.charge_cells.is_empty())


func test_charge_is_free_turning_keeps_it_and_movement_is_refused() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin)
	_buy_charged_shot(main)
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	assert_true(view.charge_cells.is_empty(), "no line before charging")

	_press(viewport, GameActions.RANGED)
	assert_true(main._player_input.charging)
	assert_false(main._player_input.ranged_aiming, "charge replaces aim mode")
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS, "charging is free")
	assert_eq(main.turns.get_turn(), 0)
	assert_has(view.charge_cells, origin + Vector2i(6, 0))
	assert_true(view.short_move_cells.is_empty())
	assert_true(view.aim_cells.is_empty())

	# Moves (keys and taps), melee, utility and potion are refused and spend nothing.
	for action: StringName in [
		GameActions.MOVE_RIGHT, GameActions.MOVE_UP, GameActions.MELEE, GameActions.UTILITY,
		GameActions.DRINK_POTION,
	]:
		_press(viewport, action)
		assert_eq(main.player.cell, origin, String(action))
		assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS, String(action))
		assert_true(main._player_input.charging, String(action))
	assert_false(main._player_input.try_tap_cell(origin + Vector2i(0, 1)))
	assert_eq(main.player.cell, origin)

	# Turning costs 1 AP, keeps the charge and swings the line to the new facing.
	_press(viewport, GameActions.TURN_RIGHT)
	assert_eq(main.player.facing, Facing.Dir.SOUTH)
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS - 1)
	assert_true(main._player_input.charging)
	assert_has(view.charge_cells, origin + Vector2i(0, 3))
	assert_does_not_have(view.charge_cells, origin + Vector2i(3, 0))

	# Waiting keeps the charge across turns, and the line stays drawn.
	_press(viewport, GameActions.WAIT_INTERACT)
	assert_eq(main.turns.get_turn(), 1)
	assert_true(main._player_input.charging)
	assert_false(view.charge_cells.is_empty())

	# A swipe turn (face action) also keeps the charge.
	_press(viewport, GameActions.FACE_UP)
	assert_eq(main.player.facing, Facing.Dir.NORTH)
	assert_true(main._player_input.charging)
	assert_has(view.charge_cells, origin + Vector2i(0, -3))


func test_charged_release_vibration() -> void:
	assert_gte(FeedbackConfig.CHARGED_RELEASE_PULSE_MS, FeedbackConfig.HEAVY_HIT_PULSE_MS)
	for enabled in [true, false]:
		var ctx := _scene()
		var main: Node2D = ctx["main"]
		_clear_arena(main, Vector2i(8, 8))
		_buy_charged_shot(main)
		main.haptics.enabled = enabled
		_press(ctx["viewport"], GameActions.RANGED)
		assert_eq(main.haptics.pulse_count, 0, "charging is silent")
		_press(ctx["viewport"], GameActions.RANGED)
		assert_eq(main.turns.get_turn(), 1)
		assert_eq(main.haptics.pulse_count, 1 if enabled else 0)
		assert_eq(main.haptics.last_pulse_ms, FeedbackConfig.CHARGED_RELEASE_PULSE_MS if enabled else 0)


func test_release_hits_first_enemy_only_stops_at_walls_and_ends_turn() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin)
	_buy_charged_shot(main)
	var first := DamageableEntity.new(origin + Vector2i(4, 0), TOUGH_HP)
	var second := DamageableEntity.new(origin + Vector2i(5, 0), TOUGH_HP)
	main.attacks.add_target(first)
	main.attacks.add_target(second)
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	var effects: AttackEffects = main.get_node("World/AttackEffects")
	var noise_effects: Node2D = main.get_node("World/NoiseEffects")

	_press(viewport, GameActions.RANGED)
	assert_eq(view.charge_cells.back(), first.cell, "line stops at the first enemy")
	_press(viewport, GameActions.RANGED)
	assert_false(main._player_input.charging)
	assert_eq(first.hp, TOUGH_HP - CombatConfig.CHARGED_SHOT_DAMAGE)
	assert_eq(second.hp, TOUGH_HP, "only the first enemy is hit")
	assert_eq(main.turns.get_turn(), 1, "release spends all AP")
	assert_true(view.charge_cells.is_empty(), "line hides after release")
	assert_eq(noise_effects.get_child_count(), 1)
	var shot := effects.get_child(0) as PlasmaShot
	assert_not_null(shot)
	assert_eq(shot.destination, WorldConfig.cell_center(first.cell))

	# A wall cuts the line short, and nothing behind it is hit.
	_clear_arena(main, origin)
	main.floor_data.grid.set_cell(origin + Vector2i(2, 0), GridMapData.Cell.WALL)
	assert_eq(main.attacks.get_charged_line_cells(), [origin + Vector2i(1, 0)] as Array[Vector2i])
	_press(viewport, GameActions.RANGED)
	_press(viewport, GameActions.RANGED)
	assert_eq(first.hp, TOUGH_HP - CombatConfig.CHARGED_SHOT_DAMAGE)
	assert_eq(main.turns.get_turn(), 2)


func test_release_ignores_run_and_gun_discount_and_ends_turn() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin)
	_buy_charged_shot(main)
	main.upgrades.apply_purchase([&"run_and_gun"] as Array[StringName])
	var target := DamageableEntity.new(origin + Vector2i(3, 0), TOUGH_HP)
	main.attacks.add_target(target)

	_press(viewport, GameActions.RANGED)
	_press(viewport, GameActions.RANGED)
	assert_false(main._player_input.charging)
	assert_eq(target.hp, TOUGH_HP - CombatConfig.CHARGED_SHOT_DAMAGE)
	assert_eq(main.turns.get_turn(), 1, "release ends the turn even with Run and Gun")
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)


func test_ordinary_ranged_keeps_run_and_gun_discount() -> void:
	var turns := TurnManager.new()
	var upgrades := RunUpgrades.new(PlayerHealth.new())
	upgrades.apply_purchase([&"run_and_gun"] as Array[StringName])
	turns.upgrades = upgrades
	assert_true(turns.submit_action(TurnAction.ranged({})))
	assert_eq(turns.get_turn(), 0, "ordinary shot still costs 1 AP")
	assert_eq(turns.action_points, CombatConfig.PLAYER_ACTION_POINTS - 1)


func test_charge_blocks_interact_potion_and_elevator_tap() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var elevator: Vector2i = main.floor_data.elevator_cell
	_clear_arena(main, elevator)
	_buy_charged_shot(main)
	main.has_potion = true
	main._refresh()
	assert_true(main._gestures.tap_own_tile, "own-tile tap opens the elevator before charging")
	assert_true(main._can_drink_potion())

	_press(viewport, GameActions.RANGED)
	assert_true(main._player_input.charging)
	assert_false(main._gestures.tap_own_tile, "own-tile tap turns the knight while charged")
	assert_false(main.can_interact())
	assert_false(main._can_drink_potion())

	_press(viewport, GameActions.RANGED)
	assert_false(main._player_input.charging)
	assert_true(main._gestures.tap_own_tile, "own-tile tap returns after release")


func test_mid_charge_save_restores_the_charge_and_line() -> void:
	var main: Node2D = _scene(7)["main"]
	_buy_charged_shot(main)
	assert_false(RunSnapshot.capture(main).has("charging"), "field is optional")
	main._player_input.set_charging(true)
	var snap := RunSnapshot.capture(main)
	assert_true(snap.charging)

	var restored: Node2D = _scene(7)["main"]
	assert_eq(restored.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_true(restored._player_input.charging)
	var view: MovementRangeView = restored.get_node("World/MovementRangeView")
	assert_eq(view.charge_cells, restored.attacks.get_charged_line_cells())
	assert_eq(RunSnapshot.capture(restored), snap)

	var bad := snap.duplicate(true)
	bad.charging = "yes"
	assert_ne(_scene(7)["main"].resume_from(JSON.parse_string(JSON.stringify(bad))), OK)


func _buy_mobile_charge(main: Node2D) -> void:
	_buy_charged_shot(main)
	main.upgrades.apply_purchase([&"mobile_charge"] as Array[StringName])


func test_mobile_charge_short_move_and_dash_keep_line_and_full_damage() -> void:
	var ctx := _scene()
	var main: Node2D = ctx.main
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	_clear_arena(main, Vector2i(8, 8))
	_buy_mobile_charge(main)
	_press(ctx.viewport, GameActions.RANGED)
	assert_true(main._player_input.try_tap_cell(Vector2i(8, 10)))
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS - 1)
	assert_true(main._player_input.charging)
	assert_has(view.charge_cells, Vector2i(8, 11))
	_press(ctx.viewport, GameActions.WAIT_INTERACT)

	var hp: int = main.health.half_hearts
	var offset := CombatConfig.HAZARD_OFF_TURNS + CombatConfig.HAZARD_WARN_TURNS
	main.hazard_field.add(ElectricFloor.new([Vector2i(10, 10)], offset))
	var target := DamageableEntity.new(Vector2i(14, 10), TOUGH_HP)
	main.attacks.add_target(target)
	assert_true(main._player_input.try_tap_cell(Vector2i(12, 10)))
	assert_eq(main.player.cell, Vector2i(12, 10))
	assert_lt(main.health.half_hearts, hp)
	assert_eq(main.turns.get_turn(), 2)
	assert_true(main._player_input.charging)
	assert_eq(view.charge_cells, [Vector2i(13, 10), target.cell])
	_press(ctx.viewport, GameActions.RANGED)
	assert_eq(target.hp, TOUGH_HP - CombatConfig.CHARGED_SHOT_DAMAGE)
	assert_false(main._player_input.charging)


func test_mobile_charge_key_move_round_trips_mid_charge() -> void:
	var ctx := _scene(7)
	var main: Node2D = ctx.main
	_buy_mobile_charge(main)
	_press(ctx.viewport, GameActions.RANGED)
	var start: Vector2i = main.player.cell
	for action: StringName in GameActions.MOVES:
		if main.movement.can_move(GameActions.MOVES[action]):
			_press(ctx.viewport, action)
			break
	assert_ne(main.player.cell, start)
	var snap := RunSnapshot.capture(main)
	var copy: Node2D = _scene(7).main
	assert_eq(copy.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_true(copy._player_input.charging)
	assert_eq(copy.upgrades.level(&"mobile_charge"), 1)
	assert_eq(copy.player.cell, main.player.cell)
	assert_eq(copy.player.facing, main.player.facing)
	var view: MovementRangeView = copy.get_node("World/MovementRangeView")
	assert_eq(view.charge_cells, main.attacks.get_charged_line_cells())


func test_pre_mobile_charge_layout_restores_without_granting_movement() -> void:
	var main: Node2D = _scene(7).main
	_buy_charged_shot(main)
	main._player_input.set_charging(true)
	var legacy := RunSnapshot.capture(main)
	assert_true(legacy.skill_layout.erase("mobile_charge"))
	var copy: Node2D = _scene(7).main
	assert_eq(copy.resume_from(legacy), OK)
	assert_true(copy._player_input.charging)
	assert_eq(copy.upgrades.level(&"mobile_charge"), 0)
	assert_eq(SkillLayout.requires_of(&"mobile_charge"), [&"charged_shot"])
	var reachable: Array = copy.movement.reachable_cells()["short_move"]
	assert_false(copy._player_input.try_tap_cell(reachable.front()))
