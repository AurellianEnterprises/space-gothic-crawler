extends GutTest
## Tests for #305: switching between owned utilities with the dual-button utility slot.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)


func _root_scene(seed_value: int = 42) -> Node2D:
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = seed_value
	main.floor_index = 1
	main.get_node("Hud").layer = 1000
	add_child_autofree(main)
	main._unregister_enemies()
	return main


func _scene(seed_value: int = 42) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = seed_value
	main.floor_index = 1
	viewport.add_child(main)
	main._unregister_enemies()
	return main


func _tap_root_point(point: Vector2) -> void:
	var mapped := get_tree().root.get_final_transform() * point
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = mapped
		touch.pressed = pressed
		Input.parse_input_event(touch)
	Input.flush_buffered_events()


func _clear_arena(main: Node2D, origin: Vector2i) -> void:
	main.player.cell = origin
	main.player.facing = Facing.Dir.EAST
	for enemy: DamageableEntity in main.enemies:
		enemy.cell = Vector2i(0, 0)
		enemy.awake = false
	for dy in range(-5, 6):
		for dx in range(-5, 6):
			var c := origin + Vector2i(dx, dy)
			if main.floor_data.grid.is_in_bounds(c):
				main.floor_data.grid.set_cell(c, GridMapData.Cell.FLOOR)
				main.floor_data.grid.cover.erase(c)
	main._refresh()


func _buy(main: Node2D, ids: Array) -> void:
	var basket: Array[StringName] = []
	basket.assign(ids)
	main.upgrades.apply_purchase(basket)


func _buy_lunge(main: Node2D) -> void:
	_buy(main, [&"keen_edge", &"wide_sweep", &"lunge"])


func _buy_freeze(main: Node2D) -> void:
	_buy(main, [&"freeze"])


func _icon(button: TextureButton) -> String:
	return button.texture_normal.resource_path if button.texture_normal != null else ""


func test_cycle_helper_follows_purchase_order_and_wraps() -> void:
	var cycle := UtilityCycle.new()
	assert_eq(cycle.size(), 1)
	assert_eq(cycle.equipped(), &"shove")
	assert_eq(cycle.next(), &"shove")
	cycle.add(&"lunge")
	assert_eq(cycle.equipped(), &"lunge", "a new purchase is equipped")
	assert_eq(cycle.next(), &"shove", "back shows the entry after it, wrapping")
	cycle.add(&"freeze")
	assert_eq(cycle.order, [&"shove", &"lunge", &"freeze"] as Array[StringName])
	var visited: Array[StringName] = []
	for _i in range(4):
		visited.append(cycle.cycle())
	assert_eq(visited, [&"shove", &"lunge", &"freeze", &"shove"] as Array[StringName])
	assert_eq(
		UtilityCycle.legacy_order({&"lunge": 1, &"freeze": 1}),
		[&"shove", &"freeze", &"lunge"] as Array[StringName]
	)


func test_single_button_with_only_shove() -> void:
	var main := _root_scene()
	await wait_process_frames(2)
	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	assert_false(buttons.get_utility_back_button().visible, "single utility button with only Shove")
	assert_true(main.utility.ability is ShoveAbility)
	main._player_input.request_utility_cycle()
	assert_true(main.utility.ability is ShoveAbility, "nothing to cycle to")


func test_back_button_layout_matches_ranged_and_tap_cycles_for_free() -> void:
	var main := _root_scene()
	_clear_arena(main, Vector2i(10, 10))
	_buy_lunge(main)
	await wait_process_frames(2)

	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	var front := buttons.get_button(GameActions.UTILITY)
	var back := buttons.get_utility_back_button()
	var ranged_back := buttons.get_ranged_back_button()
	assert_true(back.visible, "back button shows with two utilities")
	assert_true(back.show_behind_parent)
	assert_eq(back.size, ranged_back.size, "same size as the ranged back button")
	assert_eq(back.position, ranged_back.position, "same offset from its front button")
	assert_eq(_icon(front), LungeAbility.ICON)
	assert_eq(_icon(back), ShoveAbility.ICON, "back shows the next in purchase order")
	var back_rect := back.get_global_rect()
	var front_rect := front.get_global_rect()
	assert_true(front_rect.intersects(back_rect))
	for other_action: StringName in [GameActions.MELEE, GameActions.RANGED, GameActions.WAIT_INTERACT]:
		assert_false(back_rect.intersects(buttons.get_button(other_action).get_global_rect()))
	# The front button wins the shared strip.
	var shared_point := front_rect.intersection(back_rect).get_center()
	assert_true(back_rect.has_point(shared_point), "shared point lies inside the back button")
	assert_true(front_rect.has_point(shared_point), "shared point lies inside the front button")
	assert_false(back._has_point(shared_point - back_rect.position))

	var points: int = main.turns.action_points
	var back_tap := Vector2(back_rect.get_center().x, back_rect.position.y + 20.0)
	assert_false(front_rect.has_point(back_tap))
	_tap_root_point(back_tap)
	assert_true(main.utility.ability is ShoveAbility, "back press cycles to Shove")
	assert_eq(main.turns.action_points, points, "cycling costs no AP")
	assert_eq(main.turns.get_turn(), 0, "cycling does not end the turn")
	assert_eq(main.utility.cooldown_remaining, 0, "cycling does not use a utility")
	assert_eq(_icon(front), ShoveAbility.ICON)
	assert_eq(_icon(back), LungeAbility.ICON)

	# Shove can be used again after Lunge is owned, through the front button.
	var target := DamageableEntity.new(Vector2i(11, 10), 99)
	main.attacks.add_target(target)
	# Tap the strip shared with the back button: the front button must win it.
	_tap_root_point(shared_point)
	assert_true(main.utility.ability is ShoveAbility, "shared-strip tap does not cycle")
	assert_true(main.utility.used_this_turn(), "front button uses the equipped Shove")
	assert_ne(target.cell, Vector2i(11, 10), "Shove pushed the target")
	assert_eq(main.utility.cooldown_remaining, main.upgrades.shove_cooldown_turns())


func test_three_utilities_visit_in_purchase_order_and_keep_cooldown() -> void:
	var main := _scene()
	_clear_arena(main, Vector2i(10, 10))
	_buy_lunge(main)
	_buy_freeze(main)
	assert_true(main.utility.ability is FreezeAbility, "newest purchase is equipped")
	assert_eq(main.utility_cycle.order, [&"shove", &"lunge", &"freeze"] as Array[StringName])
	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	assert_eq(_icon(buttons.get_utility_back_button()), ShoveAbility.ICON)

	main.utility.set_cooldown(2)
	var visited: Array[StringName] = []
	for _i in range(3):
		main._player_input.request_utility_cycle()
		visited.append(main.utility.ability.id)
		assert_eq(main.utility.cooldown_remaining, 2, "cycling keeps the shared cooldown")
		assert_false(main.utility.try_use(), "cycling does not bypass the cooldown")
	assert_eq(visited, [&"shove", &"lunge", &"freeze"] as Array[StringName])
	assert_eq(main.turns.get_turn(), 0)

	# Cycling is ignored while the game is not waiting for the player.
	main.turns.paused = true
	main._player_input.request_utility_cycle()
	assert_true(main.utility.ability is FreezeAbility, "no cycling outside the player's turn")
	main.turns.paused = false


func test_cycle_survives_floor_change_save_load_and_respec() -> void:
	var main := _scene(7)
	_buy_lunge(main)
	_buy_freeze(main)
	main._player_input.request_utility_cycle()
	assert_true(main.utility.ability is ShoveAbility)
	main._descend()
	assert_true(main.utility.ability is ShoveAbility, "floor change keeps the equipped utility")
	assert_eq(main.utility_cycle.order, [&"shove", &"lunge", &"freeze"] as Array[StringName])

	var snap: Dictionary = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	assert_eq(snap.utility.id, "shove")
	assert_eq(RunSnapshot.validate(snap), OK, "Shove equipped alongside Freeze and Lunge loads")
	var copy := _scene(7)
	assert_eq(copy.resume_from(snap), OK)
	assert_true(copy.utility.ability is ShoveAbility)
	assert_eq(copy.utility_cycle.order, [&"shove", &"lunge", &"freeze"] as Array[StringName])
	assert_eq(_icon(copy.get_node("Hud/ActionButtons").get_utility_back_button()), LungeAbility.ICON)

	# Older saves without the order rebuild Shove, Freeze, Lunge with the saved utility in front.
	var legacy: Dictionary = snap.duplicate(true)
	legacy.utility.erase("order")
	legacy.utility.id = "lunge"
	var old := _scene(7)
	assert_eq(old.resume_from(legacy), OK)
	assert_true(old.utility.ability is LungeAbility)
	assert_eq(old.utility_cycle.order, [&"shove", &"freeze", &"lunge"] as Array[StringName])
	assert_eq(old.utility_cycle.next(), &"shove")

	# Bad orders are rejected.
	for bad: Variant in [["lunge", "shove", "freeze"], ["shove", "lunge"], ["shove", "lunge", "lunge", "freeze"], "shove", [1]]:
		var broken: Dictionary = snap.duplicate(true)
		broken.utility.order = bad
		assert_eq(RunSnapshot.validate(broken), ERR_INVALID_DATA, "rejects order %s" % str(bad))
	var unowned: Dictionary = snap.duplicate(true)
	unowned.utility.id = "freeze"
	unowned.upgrades.erase("freeze")
	unowned.utility.order = ["shove", "lunge"]
	assert_eq(RunSnapshot.validate(unowned), ERR_INVALID_DATA, "freeze still needs the upgrade")

	# Respec returns to a single Shove button; later purchases append in new order.
	copy.upgrades.clear_purchases()
	copy._on_respecced()
	assert_true(copy.utility.ability is ShoveAbility)
	assert_eq(copy.utility_cycle.order, [&"shove"] as Array[StringName])
	assert_false(copy.get_node("Hud/ActionButtons").get_utility_back_button().visible)
	_buy_freeze(copy)
	assert_eq(copy.utility_cycle.order, [&"shove", &"freeze"] as Array[StringName])
	assert_true(copy.utility.ability is FreezeAbility)
