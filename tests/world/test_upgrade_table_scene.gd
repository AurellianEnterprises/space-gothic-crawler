extends GutTest
## Upgrade table placement, Warden unlock, interact rules and confirm screen clicks in main.tscn.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport
var main: Node2D
var table_view: UpgradeTableView
var screen: UpgradeScreen
var table_cell: Vector2i
var actions: Array[TurnAction.Type]


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	_load_main(1)
	await wait_process_frames(2)


func _load_main(floor_index: int) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load(MAIN_SCENE).instantiate()
	main.floor_index = floor_index
	viewport.add_child(main)
	# These tests buy picks by their default prerequisites. The per-run shuffle is covered
	# in tests/core/test_skill_layout.gd.
	SkillLayout.reset()
	table_view = main.get_node("World/UpgradeTable")
	screen = main.get_node("Hud/UpgradeScreen")
	table_cell = main.floor_data.upgrade_table_room.get_center()
	actions = []
	main.turns.player_acted.connect(
		func(action: TurnAction) -> void: actions.append(action.type)
	)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _click(control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		viewport.push_input(event, true)


func _place_knight(cell: Vector2i, facing: Facing.Dir) -> void:
	main.player.cell = cell
	main.player.facing = facing


func _move_enemies_away() -> void:
	for enemy: DamageableEntity in main.enemies:
		enemy.cell = main.floor_data.rooms[0].position


func _find_warden() -> Miniboss:
	for enemy in main.enemies:
		if enemy is Miniboss and not enemy.is_optional():
			return enemy
	var enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if enc != null and enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(enc, false)
		return enc.enemy
	return null


func _row(id: String) -> Control:
	return screen.find_child(id, true, false)


func _visible_hearts() -> Array[TextureRect]:
	var hearts: Array[TextureRect] = []
	for heart: TextureRect in main.get_node("Hud/Hearts/Row").get_children():
		if heart.visible:
			hearts.append(heart)
	return hearts


func test_every_floor_shows_a_locked_table_and_art_matches_tile_size() -> void:
	for path: String in [
		WorldConfig.UPGRADE_TABLE_LOCKED_TEXTURE,
		WorldConfig.UPGRADE_TABLE_OPEN_TEXTURE,
		WorldConfig.UPGRADE_TABLE_USED_TEXTURE,
		WorldConfig.BUTTON_PLUS_TEXTURE,
		WorldConfig.BUTTON_MINUS_TEXTURE,
		WorldConfig.BUTTON_CONFIRM_TEXTURE,
		WorldConfig.BUTTON_CLOSE_TEXTURE,
		UpgradeConfig.KEEN_EDGE_ICON,
		UpgradeConfig.TRUE_AIM_ICON,
		UpgradeConfig.STEADFAST_ICON,
		UpgradeConfig.QUICK_SHOVE_ICON,
	]:
		assert_eq((load(path) as Texture2D).get_size(), Vector2.ONE * WorldConfig.TILE_SIZE, path)

	for floor_index in range(1, main.LAST_FLOOR + 1):
		_load_main(floor_index)
		var expected: Vector2i = FloorGenerator.generate(
			main.run_seed, floor_index
		).upgrade_table_room.get_center()
		assert_eq(table_view.position, WorldConfig.cell_center(expected))
		assert_eq(table_view.texture.resource_path, WorldConfig.UPGRADE_TABLE_LOCKED_TEXTURE)
		assert_eq(main.upgrade_table.state, UpgradeTable.State.LOCKED)
		assert_true(table_view.is_visible_in_tree())
		assert_true(main.floor_data.grid.is_walkable(expected))


func test_killing_warden_unlocks_table_and_sanctifying_leaves_table_unchanged() -> void:
	var altar: Vector2i = main.floor_data.altar_room.get_center()
	_place_knight(altar, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	assert_true(main.sanctification.is_sanctified(1))
	assert_eq(main.upgrade_table.state, UpgradeTable.State.LOCKED)
	assert_eq(table_view.texture.resource_path, WorldConfig.UPGRADE_TABLE_LOCKED_TEXTURE)

	var warden := _find_warden()
	assert_not_null(warden)
	warden.take_damage(99)
	assert_true(main.is_miniboss_defeated)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.OPEN)
	assert_eq(table_view.texture.resource_path, WorldConfig.UPGRADE_TABLE_OPEN_TEXTURE)

	# Sanctifying after the Warden dies also leaves an open table open.
	_load_main(2)
	_find_warden().take_damage(99)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.OPEN)
	_place_knight(main.floor_data.altar_room.get_center(), Facing.Dir.NORTH)
	_key(KEY_SPACE)
	assert_true(main.sanctification.is_sanctified(2))
	assert_eq(main.upgrade_table.state, UpgradeTable.State.OPEN)
	assert_eq(table_view.texture.resource_path, WorldConfig.UPGRADE_TABLE_OPEN_TEXTURE)


func test_interact_rules_for_locked_open_facing_and_altar() -> void:
	_move_enemies_away()
	# Standing on locked table waits.
	_place_knight(table_cell, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	assert_false(screen.visible)
	assert_eq(actions, [TurnAction.Type.WAIT])
	assert_eq(main.turns.get_turn(), 1)

	# Unlock via Warden death; facing away or far away still waits.
	_find_warden().take_damage(99)
	_place_knight(table_cell + Vector2i.DOWN, Facing.Dir.SOUTH)
	_key(KEY_SPACE)
	assert_false(screen.visible)
	assert_eq(main.turns.get_turn(), 2)

	# Turning north to face the open table opens without spending a turn.
	_place_knight(table_cell + Vector2i.DOWN, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	assert_true(screen.visible)
	assert_eq(main.turns.get_turn(), 2)
	assert_eq(actions.back(), TurnAction.Type.INTERACT)


func test_open_screen_blocks_keys_and_buttons_and_close_cancels_basket() -> void:
	_move_enemies_away()
	_find_warden().take_damage(99)
	main.currency.total = 10
	_place_knight(table_cell, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	await wait_process_frames(2)
	assert_true(screen.visible)

	# Touch targets are at least InputConfig.BUTTON_SIZE tall and fit on screen.
	var screen_rect := Rect2(Vector2.ZERO, SCREEN)
	for btn_name: String in ["CloseButton", "ConfirmButton"]:
		var btn: Control = screen.find_child(btn_name, true, false)
		var rect := btn.get_global_rect()
		assert_gte(rect.size.y, float(InputConfig.BUTTON_SIZE), btn_name)
		assert_true(screen_rect.encloses(rect), "%s fits on screen: %s" % [btn_name, rect])
	for id: String in ["keen_edge", "true_aim", "extra_heart", "quick_shove"]:
		var row := _row(id)
		assert_not_null(row, id)
		for btn_name: String in ["MinusButton", "PlusButton"]:
			var btn: Control = row.find_child(btn_name, true, false)
			var rect := btn.get_global_rect()
			assert_gte(rect.size.y, float(InputConfig.BUTTON_SIZE), "%s/%s" % [id, btn_name])
			assert_true(screen_rect.encloses(rect), "%s/%s fits on screen" % [id, btn_name])

	# Keys and action buttons behind the screen do nothing while open.
	var start_cell: Vector2i = main.player.cell
	var turn_before: int = main.turns.get_turn()
	for key: Key in [KEY_RIGHT, KEY_J, KEY_K, KEY_L, KEY_SPACE]:
		_key(key)
	var melee_btn: TextureButton = main.get_node("Hud/ActionButtons").find_child(
		GameActions.MELEE, true, false
	)
	watch_signals(melee_btn)
	_click(melee_btn)
	assert_signal_not_emitted(melee_btn, "pressed")
	assert_eq(main.player.cell, start_cell)
	assert_eq(main.turns.get_turn(), turn_before)

	# Confirm starts disabled when basket is empty.
	var confirm_btn: TextureButton = screen.find_child("ConfirmButton", true, false)
	var close_btn: TextureButton = screen.find_child("CloseButton", true, false)
	var basket_label: Label = screen.find_child("BasketTotal", true, false)
	var heart_row := _row("extra_heart")
	var heart_plus: TextureButton = heart_row.find_child("PlusButton", true, false)
	var heart_minus: TextureButton = heart_row.find_child("MinusButton", true, false)
	var heart_price: Label = heart_row.find_child("PriceLabel", true, false)

	assert_true(confirm_btn.disabled)
	assert_true(heart_minus.disabled)
	assert_eq(heart_price.text, "6")

	# Clicking + adds extra_heart (cost 6, next price rises to 9, affordable at 10).
	_click(heart_plus)
	assert_eq(basket_label.text, "6")
	assert_eq(heart_price.text, "9")
	assert_false(confirm_btn.disabled)
	assert_false(heart_minus.disabled)

	# Clicking + again makes total 15 (> 10), so Confirm disables.
	_click(heart_plus)
	assert_eq(basket_label.text, "15")
	assert_eq(heart_price.text, "12")
	assert_true(confirm_btn.disabled)

	# Clicking - brings total back to 6.
	_click(heart_minus)
	assert_eq(basket_label.text, "6")
	assert_eq(heart_price.text, "9")
	assert_false(confirm_btn.disabled)

	# Close discards basket, spends nothing, keeps table open, and restores input.
	_click(close_btn)
	assert_false(screen.visible)
	assert_eq(main.currency.total, 10)
	assert_eq(main.upgrades.level(&"extra_heart"), 0)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.OPEN)
	assert_eq(main.upgrade_table.total_cost(), 0)
	assert_eq(table_view.texture.resource_path, WorldConfig.UPGRADE_TABLE_OPEN_TEXTURE)

	# Input works again after closing.
	_key(KEY_E)
	assert_eq(main.turns.get_turn(), turn_before)
	assert_eq(main.turns.action_points, 1)


func test_confirm_spends_applies_stats_uses_table_and_persists_until_restart() -> void:
	_move_enemies_away()
	_find_warden().take_damage(99)
	main.currency.total = 15
	_place_knight(table_cell, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	await wait_process_frames(2)

	var heart_plus: TextureButton = _row("extra_heart").find_child("PlusButton", true, false)
	var melee_plus: TextureButton = _row("keen_edge").find_child("PlusButton", true, false)
	var ranged_plus: TextureButton = _row("true_aim").find_child("PlusButton", true, false)
	var confirm_btn: TextureButton = screen.find_child("ConfirmButton", true, false)

	_click(heart_plus)
	_click(melee_plus)
	_click(ranged_plus)
	assert_false(confirm_btn.disabled)
	_click(confirm_btn)

	assert_false(screen.visible)
	assert_eq(main.currency.total, 1, "15 - (6 + 4 + 4)")
	assert_eq(main.get_node("Hud/CurrencyCounter/Row/Number").text, "1")
	assert_eq(main.health.max_half_hearts, 8)
	assert_eq(main.health.half_hearts, 8)
	assert_eq(_visible_hearts().size(), 4, "extra heart appears in HUD")
	assert_eq(main.upgrades.melee_damage(), 5)
	assert_eq(main.upgrades.ranged_damage(), 2)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.USED)
	assert_eq(table_view.texture.resource_path, WorldConfig.UPGRADE_TABLE_USED_TEXTURE)
	watch_signals(main.attacks)
	_key(KEY_J)
	assert_eq(get_signal_parameters(main.attacks, "melee_resolved")[2], 5)
	assert_true(main.attacks.try_ranged())
	assert_eq(get_signal_parameters(main.attacks, "ranged_resolved")[4], 2)

	# A used table shows the fee but refuses an unaffordable reset.
	var turn_before: int = main.turns.get_turn()
	_key(KEY_SPACE)
	assert_true(screen.visible)
	assert_true(screen._respec_button.visible)
	assert_true(screen._respec_button.disabled)
	assert_eq(screen._basket_total_label.text, "3")
	assert_eq(main.turns.get_turn(), turn_before, "opening the respec screen is free")
	assert_eq(actions.back(), TurnAction.Type.INTERACT)
	screen._close_button.pressed.emit()

	# Descending creates a fresh LOCKED table while keeping upgrades and currency.
	_place_knight(main.floor_data.elevator_cell + Vector2i.LEFT, Facing.Dir.EAST)
	_key(KEY_RIGHT)
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(main.floor_index, 2)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.LOCKED)
	assert_eq(table_view.texture.resource_path, WorldConfig.UPGRADE_TABLE_LOCKED_TEXTURE)
	assert_eq(main.currency.total, 1)
	assert_eq(main.health.max_half_hearts, 8)
	assert_eq(main.upgrades.melee_damage(), 5)

	# Restart resets upgrades, currency, health and gives a fresh LOCKED table.
	main.restart()
	assert_eq(main.floor_index, 1)
	assert_eq(main.currency.total, 0)
	assert_eq(main.health.max_half_hearts, 6)
	assert_eq(_visible_hearts().size(), 3)
	assert_eq(main.upgrades.melee_damage(), 4)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.LOCKED)
	assert_eq(table_view.texture.resource_path, WorldConfig.UPGRADE_TABLE_LOCKED_TEXTURE)


func test_screen_lists_only_reachable_picks_as_the_basket_changes() -> void:
	_move_enemies_away()
	_find_warden().take_damage(99)
	main.currency.total = 50
	_place_knight(table_cell, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	await wait_process_frames(2)
	for id: String in ["steadfast", "wide_sweep", "piercing_shot", "dash"]:
		assert_null(_row(id), id)

	# Adding a heart reveals Steadfast without moving the button being tapped.
	var heart_plus: Control = _row("extra_heart").find_child("PlusButton", true, false)
	var tapped_at := heart_plus.get_global_rect()
	_click(heart_plus)
	await wait_process_frames(2)
	assert_not_null(_row("steadfast"))
	assert_eq(heart_plus.get_global_rect(), tapped_at)
	assert_eq(_row("steadfast").get_index(), _row("extra_heart").get_index() + 1)

	# The footer stays on screen and the last of the five rows can be scrolled into view.
	var scroll: ScrollContainer = screen.find_child("Scroll", true, false)
	var confirm_btn: Control = screen.find_child("ConfirmButton", true, false)
	assert_true(Rect2(Vector2.ZERO, SCREEN).encloses(confirm_btn.get_global_rect()))
	var shove_plus: Control = _row("quick_shove").find_child("PlusButton", true, false)
	scroll.ensure_control_visible(shove_plus)
	await wait_process_frames(2)
	assert_true(scroll.get_global_rect().encloses(shove_plus.get_global_rect()))

	# Taking the heart back out drops Steadfast from the basket and the screen.
	_click(_row("steadfast").find_child("PlusButton", true, false))
	assert_eq(main.upgrade_table.total_cost(), 16)
	_click(_row("extra_heart").find_child("MinusButton", true, false))
	await wait_process_frames(2)
	assert_null(_row("steadfast"))
	assert_eq(screen.find_child("BasketTotal", true, false).text, "0")


func test_steadfast_and_quick_shove_apply_at_once_and_reset_on_restart() -> void:
	_move_enemies_away()
	_find_warden().take_damage(99)
	main.currency.total = 21
	_place_knight(table_cell, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	await wait_process_frames(2)
	for id: String in ["quick_shove", "extra_heart", "steadfast"]:
		_click(_row(id).find_child("PlusButton", true, false))
		await wait_process_frames(2)
	_click(screen.find_child("ConfirmButton", true, false))
	assert_eq(main.currency.total, 0)

	assert_eq(main.utility.ability.get_cooldown_turns(), 2)
	main.apply_hit_to_player(2, table_cell + Vector2i.UP)
	assert_eq(main.health.half_hearts, 7, "a frontal whole-heart hit costs half a heart")

	main.restart()
	assert_false(main.health.directional_defense)
	assert_eq(main.utility.ability.get_cooldown_turns(), 3)
	main.apply_hit_to_player(2, main.player.cell + Facing.offset(main.player.facing))
	assert_eq(main.health.half_hearts, 4)


func test_same_seed_and_table_actions_give_same_result() -> void:
	var results := []
	for _run in 2:
		_load_main(1)
		await wait_process_frames(2)
		_move_enemies_away()
		_find_warden().take_damage(99)
		main.currency.total = 10
		_place_knight(table_cell, Facing.Dir.NORTH)
		_key(KEY_SPACE)
		await wait_process_frames(2)
		_click(_row("extra_heart").find_child("PlusButton", true, false))
		_click(_row("keen_edge").find_child("PlusButton", true, false))
		_click(screen.find_child("ConfirmButton", true, false))
		results.append([
			main.currency.total,
			main.health.half_hearts,
			main.health.max_half_hearts,
			main.upgrades.melee_damage(),
			main.upgrade_table.state,
			main.turns.get_turn(),
		])
	assert_eq(results[0], results[1])
	assert_eq(results[0][0], 0)
	assert_eq(results[0][2], 8)
	assert_eq(results[0][3], 5)


func test_behavior_picks_replay_with_same_seed_and_keys() -> void:
	var results := []
	for run in 2:
		_load_main(1)
		await wait_process_frames(2)
		_move_enemies_away()
		_find_warden().take_damage(99)
		main.currency.total = 43
		_place_knight(table_cell, Facing.Dir.NORTH)
		_key(KEY_SPACE)
		await wait_process_frames(2)
		var scroll: ScrollContainer = screen.find_child("Scroll", true, false)
		for id in ["keen_edge", "wide_sweep", "true_aim", "piercing_shot", "quick_shove", "dash"]:
			var plus: Control = _row(id).find_child("PlusButton", true, false)
			scroll.ensure_control_visible(plus)
			await wait_process_frames(2)
			_click(plus)
			await wait_process_frames(2)
		_click(screen.find_child("ConfirmButton", true, false))
		assert_eq(main.currency.total, 0)
		var button: TextureButton = main.get_node("Hud/ActionButtons").find_child(
			GameActions.UTILITY, true, false
		)
		var icon := "res://assets/placeholder/button_utility_shove_placeholder.svg"
		assert_eq(button.texture_normal.resource_path, icon)
		assert_true(main.utility.ability is ShoveAbility)
		var effects: AttackEffects = main.get_node("World/AttackEffects")
		for i in [1, 2]:
			main.floor_data.grid.set_cell(table_cell + Vector2i.UP * i, GridMapData.Cell.FLOOR)
		var first := DamageableEntity.new(table_cell + Vector2i.UP, 7)
		var second := DamageableEntity.new(table_cell + Vector2i.UP * 2, 2)
		main.attacks.add_target(first)
		main.attacks.add_target(second)
		_key(KEY_J)
		assert_eq(effects.get_child(-1).get_child_count(), 5)
		assert_true(main.attacks.try_ranged_at(first.cell))
		var shot := effects.get_child(-1) as PlasmaShot
		assert_eq(shot.destination, WorldConfig.cell_center(second.cell))
		assert_eq([first.hp, second.hp], [0, 0])
		watch_signals(main.attacks)
		var destinations: Array = main.movement.reachable_cells().dash
		assert_false(destinations.is_empty())
		var destination: Vector2i = destinations.front()
		assert_true(main.movement.try_move_to(destination))
		assert_signal_not_emitted(main.attacks, "noise_emitted")
		assert_eq(main.player.cell, destination)
		assert_eq(main.turns.action_points, 1)
		assert_eq(main.utility.cooldown_remaining, 0)
		assert_eq(main.turns.dash.cooldown, 4)
		var streak: Line2D = effects.get_child(-1)
		assert_eq(streak.points[0], WorldConfig.cell_center(table_cell))
		assert_eq(streak.points[1], WorldConfig.cell_center(destination))
		assert_gt(streak.default_color.b, streak.default_color.r)
		results.append([main.run_seed, main.turns.get_turn(), main.player.cell, first.hp, second.hp])
		main.floor_index += 1
		main._enter_floor()
		assert_true(main.utility.ability is ShoveAbility)
		assert_eq(main.turns.dash.cooldown, 4)
		main.restart()
		assert_eq(main.turns.dash.cooldown, 0)
		assert_true(main.utility.ability is ShoveAbility)
		assert_eq(button.texture_normal.resource_path, main.utility.ability.icon_path)
	assert_eq(results[0], results[1])
