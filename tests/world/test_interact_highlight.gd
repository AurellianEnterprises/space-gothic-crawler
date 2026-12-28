extends GutTest

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_main(seed_value: int = 42, depth: int = 1) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _interact_button(main: Node2D) -> TextureButton:
	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	return buttons.find_child(String(GameActions.WAIT_INTERACT), true, false) as TextureButton


func _clear_normal_enemies(main: Node2D) -> void:
	for enemy: DamageableEntity in main.enemies.duplicate():
		if not (enemy is Miniboss or enemy is FinalBoss):
			enemy.take_damage(enemy.hp)


func _kill_kind(main: Node2D, script_type: Variant) -> void:
	if script_type == Miniboss:
		for enc: MinibossEncounter in main.miniboss_encounters:
			if enc.state == MinibossEncounter.State.PENDING:
				main._begin_miniboss_encounter(enc, false)
	for enemy: DamageableEntity in main.enemies.duplicate():
		if is_instance_of(enemy, script_type):
			enemy.take_damage(enemy.hp)


func _adjacent_open_cell_and_facing(main: Node2D, target: Vector2i) -> Dictionary:
	for dir: Facing.Dir in Facing.Dir.values():
		var candidate := target - Facing.offset(dir)
		if main.floor_data.grid.is_walkable(candidate):
			return {"cell": candidate, "facing": dir}
	return {}


func _move_key_for(dir: Facing.Dir) -> Key:
	match dir:
		Facing.Dir.NORTH:
			return KEY_W
		Facing.Dir.EAST:
			return KEY_D
		Facing.Dir.SOUTH:
			return KEY_S
		Facing.Dir.WEST:
			return KEY_A
	return KEY_W


func test_altar_lights_interact_button_and_walking_away_or_planting_turns_it_off() -> void:
	var main := _spawn_main(42, 1)
	var button := _interact_button(main)
	assert_not_null(button)
	assert_eq(button.get_child_count(), 0, "wait/interact button must have no text children")
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)

	_clear_normal_enemies(main)
	var altar: Vector2i = main.floor_data.altar_room.get_center()
	var adj := _adjacent_open_cell_and_facing(main, altar)
	assert_false(adj.is_empty())

	# Adjacent facing away -> off; turn to face unplanted altar -> lit.
	main.player.cell = adj["cell"]
	main.player.facing = Facing.opposite(adj["facing"])
	_key(KEY_SPACE)  # Wait to refresh through the normal turn loop.
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)

	# Step onto the unplanted altar -> lit.
	_key(_move_key_for(adj["facing"]))
	assert_eq(main.player.cell, altar)
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	# Walk back off the altar facing away -> off.
	var away_dir := Facing.opposite(adj["facing"])
	_key(_move_key_for(away_dir))
	assert_eq(main.player.cell, adj["cell"])
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)

	# Turn to face the altar without stepping on it -> lit.
	main.player.facing = adj["facing"]
	_key(KEY_Q)  # turn left (not facing altar)
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)
	_key(KEY_E)  # turn right (facing altar again)
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	# Plant the cross -> immediately turns off.
	_key(KEY_SPACE)
	assert_true(main.sanctification.is_sanctified(1))
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)


func test_upgrade_table_lights_button_only_when_open_and_unused() -> void:
	var main := _spawn_main(42, 2)
	var button := _interact_button(main)
	var table: Vector2i = main.floor_data.upgrade_table_room.get_center()
	var adj := _adjacent_open_cell_and_facing(main, table)
	assert_false(adj.is_empty())

	# Standing on or facing the locked table does not light the button.
	main.player.cell = adj["cell"]
	main.player.facing = adj["facing"]
	_key(KEY_SPACE)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.LOCKED)
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)

	# Defeating the Warden unlocks the table and lights the button with the same active tint.
	_kill_kind(main, Miniboss)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.OPEN)
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	# Turning away turns it off; turning back lights it again.
	_key(KEY_Q)
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)
	_key(KEY_E)
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	# Opening and cancelling leaves the table OPEN and the button lit.
	_key(KEY_SPACE)
	var screen: UpgradeScreen = main.get_node("Hud/UpgradeScreen")
	assert_true(screen.visible)
	screen._close_button.pressed.emit()
	assert_false(screen.visible)
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	# The first purchase leaves the respec interaction available.
	main.currency.set_total(100)
	_key(KEY_SPACE)
	assert_true(main.upgrade_table.add(&"extra_heart"))
	screen._confirm_button.pressed.emit()
	assert_false(screen.visible)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.USED)
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)
	_key(KEY_SPACE)
	screen._respec_button.pressed.emit()
	assert_true(main.upgrade_table.add(&"extra_heart"))
	screen._confirm_button.pressed.emit()
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)
	var turn_before: int = main.turns.get_turn()
	_key(KEY_SPACE)
	assert_false(screen.visible)
	assert_eq(main.turns.get_turn(), turn_before + 1, "exhausted table falls back to wait")


func test_floor_ten_beacon_lights_button_after_boss_defeat_and_clears_on_win_or_restart() -> void:
	var main := _spawn_main(42, CombatConfig.BOSS_FLOOR)
	_clear_normal_enemies(main)
	var button := _interact_button(main)
	var beacon: Vector2i = main.floor_data.elevator_cell
	var adj := _adjacent_open_cell_and_facing(main, beacon)
	assert_false(adj.is_empty())

	# Dim beacon before boss defeat keeps button unlit.
	main.player.cell = adj["cell"]
	main.player.facing = adj["facing"]
	_key(KEY_SPACE)
	assert_false(main.is_boss_defeated)
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)

	# Killing the FinalBoss lights the beacon and the button with the same active tint.
	_kill_kind(main, FinalBoss)
	assert_true(main.is_boss_defeated)
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	# Turning away turns it off; stepping onto the beacon lights it.
	_key(KEY_Q)
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)
	_key(_move_key_for(adj["facing"]))
	assert_eq(main.player.cell, beacon)
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	# Lighting the beacon wins the run and turns the button off.
	_key(KEY_SPACE)
	assert_true(main.is_run_won)
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)

	# Restart returns to floor 1 with button off.
	main.restart()
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)


func test_pressed_tint_composes_with_active_interact_tint() -> void:
	var buttons := ActionButtons.new()
	viewport.add_child(buttons)
	var button := buttons.find_child(String(GameActions.WAIT_INTERACT), true, false) as TextureButton
	assert_not_null(button)
	assert_eq(button.self_modulate, Color.WHITE)
	assert_eq(button.modulate, Color.WHITE)

	buttons.set_interact_available(true)
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)
	assert_eq(button.modulate, Color.WHITE)

	button.button_down.emit()
	assert_eq(button.modulate, InputConfig.BUTTON_PRESSED_TINT)
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	button.button_up.emit()
	assert_eq(button.modulate, Color.WHITE)
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	buttons.set_interact_available(false)
	assert_eq(button.self_modulate, Color.WHITE)


func test_can_interact_and_try_interact_agree_across_every_setup() -> void:
	# Floor 1: altar and upgrade table setups.
	var setups := [
		"start",
		"altar_facing",
		"altar_on",
		"altar_away",
		"altar_planted",
		"table_locked",
		"table_open_facing",
		"table_open_on",
		"table_open_away",
		"table_used",
		"beacon_dim",
		"beacon_lit_facing",
		"beacon_lit_on",
		"beacon_lit_away",
		"beacon_won",
	]

	for scenario: String in setups:
		var depth := CombatConfig.BOSS_FLOOR if scenario.begins_with("beacon_") else 2
		var main := _spawn_main(42, depth)
		var altar: Vector2i = main.floor_data.altar_room.get_center()
		var table: Vector2i = main.floor_data.upgrade_table_room.get_center()
		var beacon: Vector2i = main.floor_data.elevator_cell
		var expected := false

		match scenario:
			"start":
				expected = false
			"altar_facing":
				var adj := _adjacent_open_cell_and_facing(main, altar)
				main.player.cell = adj["cell"]
				main.player.facing = adj["facing"]
				expected = true
			"altar_on":
				main.player.cell = altar
				expected = true
			"altar_away":
				var adj := _adjacent_open_cell_and_facing(main, altar)
				main.player.cell = adj["cell"]
				main.player.facing = Facing.opposite(adj["facing"])
				expected = false
			"altar_planted":
				main.sanctification.plant(depth)
				main.player.cell = altar
				expected = false
			"table_locked":
				main.player.cell = table
				expected = false
			"table_open_facing":
				_kill_kind(main, Miniboss)
				var adj := _adjacent_open_cell_and_facing(main, table)
				main.player.cell = adj["cell"]
				main.player.facing = adj["facing"]
				expected = true
			"table_open_on":
				_kill_kind(main, Miniboss)
				main.player.cell = table
				expected = true
			"table_open_away":
				_kill_kind(main, Miniboss)
				var adj := _adjacent_open_cell_and_facing(main, table)
				main.player.cell = adj["cell"]
				main.player.facing = Facing.opposite(adj["facing"])
				expected = false
			"table_used":
				_kill_kind(main, Miniboss)
				main.upgrade_table.state = UpgradeTable.State.USED
				main.upgrade_table.respec_used = true
				main.player.cell = table
				expected = false
			"beacon_dim":
				main.player.cell = beacon
				expected = false
			"beacon_lit_facing":
				_kill_kind(main, FinalBoss)
				var adj := _adjacent_open_cell_and_facing(main, beacon)
				main.player.cell = adj["cell"]
				main.player.facing = adj["facing"]
				expected = true
			"beacon_lit_on":
				_kill_kind(main, FinalBoss)
				main.player.cell = beacon
				expected = true
			"beacon_lit_away":
				_kill_kind(main, FinalBoss)
				var adj := _adjacent_open_cell_and_facing(main, beacon)
				main.player.cell = adj["cell"]
				main.player.facing = Facing.opposite(adj["facing"])
				expected = false
			"beacon_won":
				_kill_kind(main, FinalBoss)
				main.is_run_won = true
				main.player.cell = beacon
				expected = false

		var predicted: bool = main.can_interact()
		assert_eq(predicted, expected, "can_interact mismatch for %s" % scenario)
		var actual: bool = main._try_interact()
		assert_eq(actual, predicted, "_try_interact disagreed with can_interact for %s" % scenario)
		main.free()
