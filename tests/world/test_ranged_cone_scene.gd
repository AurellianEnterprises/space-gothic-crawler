extends GutTest
## Scene-level tests for #187: ranged aim mode toggle, cone highlights, desktop & touch targeting,
## cone bounds & blockers, piercing shot, Run and Gun integration, melee/Steadfast invariance,
## angled plasma shots, and deterministic replay.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)


func _scene(seed_value: int = 42, depth: int = 1, freeze_enemies: bool = true) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	if freeze_enemies:
		main._unregister_enemies()
	return {"viewport": viewport, "main": main}


func _key(target_viewport: Viewport, code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		target_viewport.push_input(event, true)
	Input.flush_buffered_events()


func _touch(target_viewport: Viewport, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = position
	event.pressed = pressed
	target_viewport.push_input(event, true)
	Input.flush_buffered_events()


func _tap(target_viewport: Viewport, position: Vector2) -> void:
	_touch(target_viewport, position, true)
	_touch(target_viewport, position, false)


func _mouse_click(target_viewport: Viewport, position: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.global_position = position
		event.pressed = pressed
		target_viewport.push_input(event, true)
	Input.flush_buffered_events()


func _cell_screen_center(main: Node2D, cell: Vector2i) -> Vector2:
	var world: Node2D = main.get_node("World")
	return world.get_global_transform_with_canvas() * WorldConfig.cell_center(cell)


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


func test_aim_colors_are_distinct_from_move_dash_red_and_blue() -> void:
	var short_col := MovementRangeView.SHORT_MOVE_FILL
	var dash_col := MovementRangeView.DASH_FILL
	var aim_col := MovementRangeView.AIM_FILL
	assert_ne(aim_col, short_col)
	assert_ne(aim_col, dash_col)
	assert_ne(MovementRangeView.AIM_BORDER, MovementRangeView.SHORT_MOVE_BORDER)
	assert_ne(MovementRangeView.AIM_BORDER, MovementRangeView.DASH_BORDER)
	# Not red (r not dominating g/b) and not blue (b not dominating r/g).
	assert_false(aim_col.r > aim_col.g * 1.5 and aim_col.r > aim_col.b * 1.5, "not red")
	assert_false(aim_col.b > aim_col.r * 1.2 and aim_col.b > aim_col.g * 1.2, "not blue")
	assert_ne(InputConfig.RANGED_CANCEL_ICON, InputConfig.RANGED_NORMAL_ICON)


func test_ranged_button_toggles_aim_mode_icon_color_and_highlights_without_spending_ap() -> void:
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = 42
	main.floor_index = 1
	main.get_node("Hud").layer = 1000
	add_child_autofree(main)
	main._unregister_enemies()
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin, Facing.Dir.EAST)
	await wait_process_frames(2)

	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	var ranged_btn := buttons.get_button(GameActions.RANGED)
	var normal_icon := load(InputConfig.RANGED_NORMAL_ICON)
	var cancel_icon := load(InputConfig.RANGED_CANCEL_ICON)
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	assert_eq(ranged_btn.texture_normal, normal_icon)
	assert_eq(ranged_btn.self_modulate, Color.WHITE)
	assert_false(view.short_move_cells.is_empty())
	assert_false(view.dash_cells.is_empty())
	assert_true(view.aim_cells.is_empty())

	# Tap ranged button -> enters aim mode, shows cancel X icon, replaces move/dash with cone highlights.
	var btn_pos := get_tree().root.get_final_transform() * ranged_btn.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = btn_pos
		touch.pressed = pressed
		Input.parse_input_event(touch)
	Input.flush_buffered_events()
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(ranged_btn.texture_normal, cancel_icon)
	assert_true(view.short_move_cells.is_empty())
	assert_true(view.dash_cells.is_empty())
	assert_has(view.aim_cells, origin + Vector2i(5, 0))
	assert_has(view.aim_cells, origin + Vector2i(3, 3))
	assert_has(view.aim_cells, origin + Vector2i(4, -3))
	assert_does_not_have(view.aim_cells, origin + Vector2i(6, 0))
	assert_does_not_have(view.aim_cells, origin + Vector2i(-1, 0))
	assert_does_not_have(view.aim_cells, origin + Vector2i(1, 2))

	# Tap ranged button again -> exits aim mode, spends 0 AP, restores icon and move/dash highlights.
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = btn_pos
		touch.pressed = pressed
		Input.parse_input_event(touch)
	Input.flush_buffered_events()
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(ranged_btn.texture_normal, normal_icon)
	assert_true(view.aim_cells.is_empty())
	assert_false(view.short_move_cells.is_empty())
	assert_false(view.dash_cells.is_empty())


func test_desktop_ranged_key_toggles_aim_mode_click_fires_and_key_cancels() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin, Facing.Dir.EAST)
	var target: BasicDemon = main.enemies[0]
	target.cell = origin + Vector2i(3, 2)
	main._refresh()
	await wait_process_frames(2)

	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	var ranged_btn := buttons.get_button(GameActions.RANGED)
	var normal_icon := load(InputConfig.RANGED_NORMAL_ICON)
	var cancel_icon := load(InputConfig.RANGED_CANCEL_ICON)
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	var effects: AttackEffects = main.get_node("World/AttackEffects")
	var noise_effects: Node2D = main.get_node("World/NoiseEffects")

	# Press K -> enters aim mode; press K again -> cancels with 0 AP spent.
	_key(viewport, KEY_K)
	assert_eq(ranged_btn.texture_normal, cancel_icon)
	assert_has(view.aim_cells, target.cell)
	_key(viewport, KEY_K)
	assert_eq(ranged_btn.texture_normal, normal_icon)
	assert_true(view.aim_cells.is_empty())
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)

	# Press K -> click outside the cone (behind, out of angle, beyond 5 tiles) -> rejected, stays aiming.
	_key(viewport, KEY_K)
	for bad_cell: Vector2i in [
		origin + Vector2i(-2, 0),
		origin + Vector2i(1, 2),
		origin + Vector2i(6, 0),
	]:
		_mouse_click(viewport, _cell_screen_center(main, bad_cell))
		assert_eq(main.turns.get_turn(), 0, "outside cone cell %s must not fire" % [bad_cell])
		assert_eq(target.hp, CombatConfig.BASIC_DEMON_HP)
		assert_eq(ranged_btn.texture_normal, cancel_icon)

	# Click the angled enemy inside the cone -> fires 1 bullet, deals damage, emits noise, exits aim mode.
	_mouse_click(viewport, _cell_screen_center(main, target.cell))
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(target.hp, CombatConfig.BASIC_DEMON_HP - CombatConfig.RANGED_DAMAGE)
	assert_eq(ranged_btn.texture_normal, normal_icon)
	assert_true(view.aim_cells.is_empty())
	assert_false(view.short_move_cells.is_empty())
	assert_eq(noise_effects.get_child_count(), 1)
	assert_eq(effects.get_child_count(), 1)
	var shot := effects.get_child(0) as PlasmaShot
	assert_not_null(shot)
	assert_eq(shot.position, WorldConfig.cell_center(origin))
	assert_eq(shot.destination, WorldConfig.cell_center(target.cell))
	shot.flight.custom_step(0.08)
	assert_eq(shot.position, WorldConfig.cell_center(origin).lerp(shot.destination, 0.5))
	shot.flight.custom_step(0.1)
	var ring := effects.get_child(-1) as Line2D
	assert_eq(ring.position, shot.destination)
	assert_gt(ring.default_color.b, ring.default_color.r)


func test_touch_tap_in_cone_fires_and_integrates_with_run_and_gun() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin, Facing.Dir.NORTH)
	main.upgrades.apply_purchase([&"run_and_gun"] as Array[StringName])
	var target: BasicDemon = main.enemies[0]
	target.cell = origin + Vector2i(2, -3)
	main._refresh()
	await wait_process_frames(2)

	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	_key(viewport, KEY_K)
	assert_has(view.aim_cells, target.cell)

	# Tap the enemy tile -> shoots, leaves 1 AP restricted to move/turn because Run and Gun is owned.
	_tap(viewport, _cell_screen_center(main, target.cell))
	assert_eq(target.hp, CombatConfig.BASIC_DEMON_HP - CombatConfig.RANGED_DAMAGE)
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(main.turns.action_points, 1)
	assert_true(main.turns.attacked_this_turn)
	assert_true(view.aim_cells.is_empty())
	assert_false(view.short_move_cells.is_empty())

	# Cannot re-enter aim mode with the post-attack move-only AP.
	_key(viewport, KEY_K)
	assert_true(view.aim_cells.is_empty())
	assert_eq(main.turns.action_points, 1)

	# Moving spends the remaining AP and completes the turn.
	assert_true(main.movement.try_move(Facing.Dir.WEST))
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(main.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)


func test_piercing_ball_continues_to_max_range_after_only_one_hit() -> void:
	var main: Node2D = _scene()["main"]
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin)
	main.upgrades.apply_purchase([&"piercing_shot"] as Array[StringName])
	var target := DamageableEntity.new(origin + Vector2i.RIGHT, 4)
	main.attacks.add_target(target)
	assert_true(main.attacks.try_ranged())
	var effects := main.get_node("World/AttackEffects") as AttackEffects
	var shot := effects.get_child(-1) as PlasmaShot
	var end := origin + Vector2i.RIGHT * CombatConfig.RANGED_CONE_RANGE
	assert_eq(shot.destination, WorldConfig.cell_center(end))
	shot.flight.custom_step(0.2)
	assert_eq(shot.position, shot.destination)
	assert_eq(effects.get_child_count(), 2, "only one impact")
	assert_eq((effects.get_child(-1) as Line2D).position, WorldConfig.cell_center(target.cell))


func test_blockers_piercing_melee_arc_and_steadfast_facing_remain_consistent() -> void:
	var ctx := _scene()
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin, Facing.Dir.EAST)
	var view: MovementRangeView = main.get_node("World/MovementRangeView")

	# Walls, closed doors, pillars, and crates all exclude tiles behind them from the aim cone.
	var blocker := origin + Vector2i(2, 0)
	var behind := origin + Vector2i(4, 0)
	for kind in ["wall", "door", "pillar", "crate"]:
		_clear_arena(main, origin, Facing.Dir.EAST)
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
		_key(viewport, KEY_K)
		assert_does_not_have(view.aim_cells, blocker, kind)
		assert_does_not_have(view.aim_cells, behind, kind)
		_key(viewport, KEY_K)

	# Angled shot into a diagonal blocker stops at the blocker's near corner.
	_clear_arena(main, origin, Facing.Dir.EAST)
	var diag_wall := origin + Vector2i(2, 2)
	main.floor_data.grid.set_cell(diag_wall, GridMapData.Cell.WALL)
	var effects: AttackEffects = main.get_node("World/AttackEffects")
	effects.clear()
	assert_true(main.attacks.try_ranged_at(origin + Vector2i(3, 3)))
	var diag_shot := effects.get_child(-1) as PlasmaShot
	assert_not_null(diag_shot)
	assert_eq(diag_shot.position, WorldConfig.cell_center(origin))
	assert_eq(
		diag_shot.destination,
		WorldConfig.cell_center(diag_wall) - Vector2(WorldConfig.TILE_SIZE * 0.5, WorldConfig.TILE_SIZE * 0.5)
	)

	assert_true(diag_shot.impacts.is_empty())

	# Piercing shot along a diagonal hits first two living enemies and stops.
	_clear_arena(main, origin, Facing.Dir.EAST)
	main.upgrades.apply_purchase([&"piercing_shot", &"extra_heart", &"steadfast"] as Array[StringName])
	var first := DamageableEntity.new(origin + Vector2i(1, 1), 4)
	var second := DamageableEntity.new(origin + Vector2i(2, 2), 4)
	var third := DamageableEntity.new(origin + Vector2i(3, 3), 4)
	for e in [first, second, third]:
		main.attacks.add_target(e)
	_key(viewport, KEY_K)
	_mouse_click(viewport, _cell_screen_center(main, first.cell))
	assert_eq(first.hp, 3)
	assert_eq(second.hp, 3)
	assert_eq(third.hp, 4, "piercing hits at most two enemies")

	var plasma := effects.get_child(-1) as PlasmaShot
	assert_eq(plasma.destination, WorldConfig.cell_center(second.cell))
	plasma.flight.custom_step(0.1)
	assert_eq((effects.get_child(-1) as Line2D).position, WorldConfig.cell_center(first.cell))
	assert_gt(plasma.position.x, WorldConfig.cell_center(first.cell).x)
	assert_lt(plasma.position.x, plasma.destination.x)
	plasma.flight.custom_step(0.1)
	assert_eq((effects.get_child(-1) as Line2D).position, plasma.destination)

	# Melee front-arc (3 tiles) and Steadfast directional defense still follow facing.
	assert_eq(
		main.attacks.get_melee_cells(),
		[
			Facing.cell_front_left(origin, Facing.Dir.EAST),
			Facing.cell_front(origin, Facing.Dir.EAST),
			Facing.cell_front_right(origin, Facing.Dir.EAST),
		] as Array[Vector2i]
	)
	var hp_before: int = main.health.half_hearts
	main.apply_hit_to_player(2, origin + Vector2i.RIGHT)
	assert_eq(main.health.half_hearts, hp_before - 1, "Steadfast reduces frontal hit")
	main.apply_hit_to_player(2, origin + Vector2i.LEFT)
	assert_eq(main.health.half_hearts, hp_before - 3, "rear hit deals full damage")


func _replay_cone_shots() -> Array:
	var ctx := _scene(777, 1, false)
	var viewport: SubViewport = ctx["viewport"]
	var main: Node2D = ctx["main"]
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin, Facing.Dir.EAST)
	main.enemies[0].cell = origin + Vector2i(3, 1)
	main.enemies[1].cell = origin + Vector2i(4, -2)
	main._refresh()
	var trace := []
	for target_cell: Vector2i in [origin + Vector2i(3, 1), origin + Vector2i(4, -2)]:
		_key(viewport, KEY_K)
		_mouse_click(viewport, _cell_screen_center(main, target_cell))
		trace.append([
			main.turns.get_turn(),
			main.turns.action_points,
			main.enemies[0].hp,
			main.enemies[1].hp,
			main.enemies[0].cell,
			main.enemies[1].cell,
		])
	viewport.free()
	return trace


func test_same_seed_and_cone_shots_replay_deterministically() -> void:
	assert_eq(_replay_cone_shots(), _replay_cone_shots())
