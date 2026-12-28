extends GutTest

var _temp_dir: String
var _viewport: SubViewport


func before_each() -> void:
	_temp_dir = "user://".path_join("test_slot_screen_%d_%d" % [Time.get_ticks_usec(), get_instance_id()])
	DirAccess.make_dir_recursive_absolute(_temp_dir)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1080, 1920)
	add_child_autofree(_viewport)


func after_each() -> void:
	var dir := DirAccess.open(_temp_dir)
	if dir != null:
		for file: String in dir.get_files():
			DirAccess.remove_absolute(_temp_dir.path_join(file))
	DirAccess.remove_absolute(_temp_dir)


func _screen() -> SlotScreen:
	var screen: SlotScreen = load("res://scenes/start.tscn").instantiate()
	screen.save_dir = _temp_dir
	_viewport.add_child(screen)
	return screen


func _number(screen: SlotScreen, index: int) -> Label:
	return screen.card(index).get_node("Row/Number")


func _streak(screen: SlotScreen, index: int) -> Label:
	return screen.card(index).get_node("StreakBox/StreakRow/Streak")


func _shield(screen: SlotScreen, index: int) -> Control:
	return screen.card(index).get_node("ShieldBox")


func _win_active_run(main: Node2D, sanctify_all: bool) -> void:
	main._unregister_enemies()
	main.floor_index = CombatConfig.BOSS_FLOOR
	main._enter_floor()
	if sanctify_all:
		for depth in range(1, CombatConfig.BOSS_FLOOR + 1):
			main.sanctification.plant(depth)
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy is FinalBoss:
			enemy.take_damage(enemy.hp)
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main._try_interact())
	assert_true(main.is_run_won)


func _icon_path(screen: SlotScreen, index: int) -> String:
	var icon: TextureRect = screen.card(index).get_node("Row/Icon")
	return icon.texture.resource_path


func _snapshot_on_floor(depth: int) -> Dictionary:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = 500 + depth
	main.floor_index = depth
	_viewport.add_child(main)
	var snap := RunSnapshot.capture(main)
	main.free()
	return snap


func test_project_opens_on_the_slot_screen() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/start.tscn")


func test_challenge_replays_floor_and_resumes_without_touching_normal_save() -> void:
	var screen := _screen()
	var slots := screen.slots
	slots.remember_seed(1, 77)
	assert_true(slots.write(1, _snapshot_on_floor(3)))
	assert_true(slots.record_win(1, EndingRules.Kind.SHEPHERD))
	var normal := FileAccess.get_file_as_string(slots.slot_path(1))
	var progress := FileAccess.get_file_as_string(slots.progress_path(1))
	screen.refresh()
	await wait_process_frames(2)
	for index in range(1, 4):
		var button: TextureButton = screen.find_child("Challenge%d" % index, true, false)
		assert_gte(button.size.x, float(InputConfig.BUTTON_SIZE))
		assert_gte(button.size.y, float(InputConfig.BUTTON_SIZE))
		assert_ne(button.texture_normal, null)
	screen.find_child("Challenge1", true, false).pressed.emit()
	var run: Node = screen.main
	assert_eq(run.run_seed, 503)
	assert_eq(run.floor_index, 1)
	assert_eq(run.streak_difficulty, CombatConfig.difficulty_for_streak(1))
	var cells: PackedByteArray = run.floor_data.grid._cells.duplicate()
	run.turns.submit_action(TurnAction.wait())
	run.exit_requested.emit()
	screen.open_slot(1, true)
	assert_eq(screen.main.turns.get_turn(), 1)
	assert_eq(screen.main.run_seed, 503)
	screen.main.restart()
	assert_eq(screen.main.floor_data.grid._cells, cells)
	var basket: Array[StringName] = [&"keen_edge"]
	screen.main._on_upgrades_purchased(basket)
	_win_active_run(screen.main, true)
	screen.main.exit_requested.emit()
	assert_eq(FileAccess.get_file_as_string(slots.progress_path(1)), progress)
	assert_eq(SaveSlots.new(_temp_dir, true).read(1).error, ERR_FILE_NOT_FOUND)
	screen.open_slot(1, true)
	screen.main.apply_hit_to_player(
		screen.main.health.half_hearts, screen.main.player.cell + Vector2i.UP
	)
	assert_eq(SaveSlots.new(_temp_dir, true).read(1).error, ERR_FILE_NOT_FOUND)
	assert_eq(FileAccess.get_file_as_string(slots.progress_path(1)), progress)
	assert_eq(FileAccess.get_file_as_string(slots.slot_path(1)), normal)


func test_empty_challenge_records_seed_and_normal_finish_supersedes_it() -> void:
	var screen := _screen()
	screen.open_slot(2, true)
	var first: int = screen.main.run_seed
	assert_eq(screen.main.streak_difficulty, 0)
	assert_eq(screen.slots.read(2).error, ERR_FILE_NOT_FOUND)
	assert_eq(screen.slots.challenge_seed(2, first + 1), first)
	_win_active_run(screen.main, false)
	screen.main.exit_requested.emit()
	assert_false(FileAccess.file_exists(screen.slots.progress_path(2)))
	assert_true(screen.slots.write(2, _snapshot_on_floor(2)))
	screen.open_slot(2)
	_win_active_run(screen.main, false)
	screen.main.exit_requested.emit()
	screen.open_slot(2, true)
	assert_eq(screen.main.run_seed, 502)
	assert_eq(screen.main.floor_index, 1)


func test_cards_show_empty_or_floor_number() -> void:
	var slots := SaveSlots.new(_temp_dir)
	assert_true(slots.write(2, _snapshot_on_floor(4)))
	var screen := _screen()
	for index in [1, 3]:
		assert_eq(_icon_path(screen, index), SlotScreen.EMPTY_ICON)
		assert_false(_number(screen, index).visible)
		assert_eq(screen.card(index).text, "", "cards carry no text")
	assert_eq(_icon_path(screen, 2), SlotScreen.RUN_ICON)
	assert_ne(SlotScreen.RUN_ICON, WorldConfig.ELEVATOR_TEXTURE, "saved slots use their own icon")
	assert_true(_number(screen, 2).visible)
	assert_eq(_number(screen, 2).text, "4")
	assert_gte(screen.card(1).custom_minimum_size.y, float(InputConfig.BUTTON_SIZE))


func test_empty_slot_starts_new_run_and_saves_at_floor_start() -> void:
	var screen := _screen()
	screen.card(1).pressed.emit()
	assert_not_null(screen.main)
	assert_eq(screen.main.active_slot, 1)
	assert_eq(screen.main.floor_index, 1)
	assert_false(screen.get_node("Cards").visible)
	var summary := screen.slots.summary(1)
	assert_false(summary["is_empty"], "floor start writes the slot")
	assert_eq(summary["floor_index"], 1)
	assert_true(screen.slots.summary(2)["is_empty"])


func test_suspend_notifications_save_and_tapping_resumes_and_keeps() -> void:
	for what: int in [
		Node.NOTIFICATION_APPLICATION_PAUSED,
		Node.NOTIFICATION_APPLICATION_FOCUS_OUT,
		Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT,
	]:
		var screen := _screen()
		screen.open_slot(2)
		var main: Node = screen.main
		main.turns.submit_action(TurnAction.wait())
		main.turns.submit_action(TurnAction.wait())
		var expected := RunSnapshot.capture(main)
		# The waits already saved; delete that save so only the notification can rewrite it.
		screen.slots.delete(2)
		assert_true(screen.slots.summary(2)["is_empty"])
		main.notification(what)
		assert_eq(screen.slots.read(2)["snapshot"], expected, "notification %d saves" % what)
		screen.free()

		# Reopen: the card shows the floor; tapping resumes exactly and keeps the save.
		var reopened := _screen()
		assert_eq(_number(reopened, 2).text, "1")
		reopened.card(2).pressed.emit()
		assert_eq(RunSnapshot.capture(reopened.main), expected)
		assert_eq(reopened.slots.read(2)["snapshot"], expected)
		reopened.main.turns.submit_action(TurnAction.wait())
		assert_eq(reopened.main.turns.get_turn(), 3)
		assert_eq(reopened.slots.read(2)["snapshot"], RunSnapshot.capture(reopened.main))
		reopened.free()

		# Clean up for the next notification so each case starts from an empty slot.
		SaveSlots.new(_temp_dir).delete(2)


func test_every_finished_turn_autosaves_turn_position_and_facing() -> void:
	var screen := _screen()
	screen.open_slot(1)
	var main: Node = screen.main
	main._unregister_enemies()
	main.player.facing = Facing.Dir.EAST
	main.turns.submit_action(TurnAction.wait())
	main.turns.submit_action(TurnAction.wait())
	main.turns.submit_action(TurnAction.wait())
	assert_eq(main.turns.get_turn(), 3)
	var saved: Dictionary = screen.slots.read(1)["snapshot"]
	assert_eq(saved, RunSnapshot.capture(main), "the save matches the live run without any notification")
	screen.free()

	# Simulates a reload: a fresh slot screen resumes at the saved turn, cell and facing.
	var reopened := _screen()
	reopened.card(1).pressed.emit()
	assert_eq(reopened.main.turns.get_turn(), 3)
	assert_eq(reopened.main.player.facing, Facing.Dir.EAST)
	assert_eq(RunSnapshot.capture(reopened.main), saved)
	reopened.free()


func test_turn_autosave_sees_the_ticked_utility_cooldown_on_every_floor() -> void:
	var screen := _screen()
	screen.open_slot(1)
	var main: Node = screen.main
	main._unregister_enemies()
	for depth in [1, 2]:
		assert_eq(main.floor_index, depth)
		main.utility.set_cooldown(2)
		main.turns.submit_action(TurnAction.wait())
		assert_eq(main.utility.cooldown_remaining, 1)
		assert_eq(screen.slots.read(1)["snapshot"], RunSnapshot.capture(main),
				"floor %d: the save holds the cooldown after this turn's tick" % depth)
		# Descend: the new floor creates a new PlayerUtility, which must still tick first.
		main._on_turn_ended(main.turns.get_turn())
		main._descend()
		main._unregister_enemies()
	screen.free()


func test_confirming_upgrades_autosaves_the_purchase() -> void:
	var screen := _screen()
	screen.open_slot(1)
	var main: Node = screen.main
	main._unregister_enemies()
	main.currency.total = 50
	# Killing the Warden unlocks the table the normal way, so the snapshot stays valid.
	var warden_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if warden_enc != null and warden_enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(warden_enc, false)
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy is Miniboss and not enemy.guards_currency:
			enemy.take_damage(enemy.hp)
	assert_true(main.is_miniboss_defeated)
	assert_true(main.autosave(), "the run before shopping is saveable")
	main.player.cell = main._upgrade_table_cell()
	assert_true(main._try_open_upgrade_table())
	var before_purchase: Dictionary = screen.slots.read(1)["snapshot"]
	assert_true(main.upgrade_table.add(&"extra_heart"))
	main._upgrade_screen._on_confirm_pressed()
	assert_eq(main.upgrades.level(&"extra_heart"), 1)
	assert_lt(main.currency.total, 50)
	var saved: Dictionary = screen.slots.read(1)["snapshot"]
	assert_ne(saved, before_purchase, "closing the upgrade screen rewrites the slot")
	assert_eq(saved, RunSnapshot.capture(main), "the save holds the purchase")
	screen.free()


func test_descending_autosaves_the_new_floor() -> void:
	var screen := _screen()
	screen.open_slot(3)
	var main: Node = screen.main
	main._unregister_enemies()
	main._on_turn_ended(main.turns.get_turn())
	main._descend()
	assert_eq(main.floor_index, 2)
	assert_eq(screen.slots.summary(3)["floor_index"], 2)


func test_death_clears_slot_and_restart_returns_to_cards() -> void:
	var screen := _screen()
	screen.open_slot(1)
	var main: Node = screen.main
	assert_false(screen.slots.summary(1)["is_empty"])
	main.apply_hit_to_player(main.health.half_hearts, main.player.cell + Vector2i.UP)
	assert_true(screen.slots.summary(1)["is_empty"], "dying clears the slot")
	assert_false(main.autosave(), "no saving once dead")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_true(screen.slots.summary(1)["is_empty"])

	main.get_node("Hud/GameOver").restart_requested.emit()
	assert_null(screen.main)
	assert_true(screen.get_node("Cards").visible)
	assert_eq(_icon_path(screen, 1), SlotScreen.EMPTY_ICON)


func test_pause_menu_restart_saves_new_run_over_old_slot() -> void:
	var screen := _screen()
	screen.open_slot(2)
	var main: Node = screen.main
	main._unregister_enemies()
	main._on_turn_ended(main.turns.get_turn())
	main._descend()
	assert_eq(screen.slots.summary(2)["floor_index"], 2)
	main.get_node("Hud/PauseMenu").restart_requested.emit()
	assert_eq(main.floor_index, 1)
	assert_eq(screen.main, main, "pause restart stays in the game")
	assert_eq(screen.slots.read(2)["snapshot"], RunSnapshot.capture(main),
			"the new run's floor-1 start replaces the old save")


func test_winning_clears_slot() -> void:
	var slots := SaveSlots.new(_temp_dir)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.active_slot = 1
	main.save_slots = slots
	main.floor_index = CombatConfig.BOSS_FLOOR
	_viewport.add_child(main)
	assert_eq(slots.summary(1)["floor_index"], CombatConfig.BOSS_FLOOR)
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy is FinalBoss:
			enemy.take_damage(enemy.hp)
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main._try_interact())
	assert_true(main.is_run_won)
	assert_true(slots.summary(1)["is_empty"], "winning clears the slot")
	assert_false(main.autosave())
	main.free()


func test_corrupt_slot_shows_empty_and_other_slots_work() -> void:
	var slots := SaveSlots.new(_temp_dir)
	assert_true(slots.write(3, _snapshot_on_floor(6)))
	var file := FileAccess.open(slots.slot_path(1), FileAccess.WRITE)
	file.store_string("{broken")
	file.close()

	var screen := _screen()
	assert_eq(_icon_path(screen, 1), SlotScreen.EMPTY_ICON)
	assert_eq(_number(screen, 3).text, "6")
	assert_false(screen.find_child("Delete1", true, false).visible)
	assert_eq(FileAccess.get_file_as_string(slots.slot_path(1)), "{broken")
	screen.card(1).pressed.emit()
	assert_not_null(screen.main)
	assert_eq(screen.main.floor_index, 1)
	# The new run's floor-start save replaced the broken file; slot 3 is untouched.
	assert_eq(screen.slots.read(1)["error"], OK)
	assert_eq(screen.slots.summary(3)["floor_index"], 6)


func test_main_without_slot_never_saves() -> void:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	_viewport.add_child(main)
	assert_eq(main.active_slot, 0)
	assert_false(main.autosave())
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_true(SaveSlots.new(_temp_dir).summary(1)["is_empty"])
	main.free()


func test_delete_requires_confirmation_and_plus_reuses_only_that_slot() -> void:
	var slots := SaveSlots.new(_temp_dir)
	var other := _snapshot_on_floor(3)
	assert_true(slots.write(1, other))
	assert_true(slots.write(2, _snapshot_on_floor(4)))
	var original := FileAccess.get_file_as_string(slots.slot_path(2))
	var screen := _screen()
	await wait_process_frames(2)
	var trash: TextureButton = screen.find_child("Delete2", true, false)
	assert_true(trash.is_visible_in_tree())
	assert_false(screen.find_child("Delete3", true, false).visible)
	assert_gte(trash.size.x, float(InputConfig.BUTTON_SIZE))
	assert_gte(trash.size.y, float(InputConfig.BUTTON_SIZE))
	assert_gte(trash.global_position.x, screen.card(2).get_global_rect().end.x)
	var popup := screen.get_node("Cards/DeletePopup")
	trash.pressed.emit()
	assert_true(popup.visible)
	assert_eq(FileAccess.get_file_as_string(slots.slot_path(2)), original)
	popup.find_child("CancelDelete", true, false).pressed.emit()
	assert_false(popup.visible)
	assert_eq(FileAccess.get_file_as_string(slots.slot_path(2)), original)

	trash.pressed.emit()
	screen.find_child("Delete1", true, false).pressed.emit()
	screen.card(1).pressed.emit()
	assert_null(screen.main)
	popup.find_child("ConfirmDelete", true, false).pressed.emit()
	assert_false(popup.visible)
	assert_false(trash.visible)
	assert_false(FileAccess.file_exists(slots.slot_path(2)))
	assert_eq(_icon_path(screen, 2), SlotScreen.EMPTY_ICON)
	screen.card(2).pressed.emit()
	assert_eq(screen.main.floor_index, 1)
	assert_eq(slots.read(2)["snapshot"], RunSnapshot.capture(screen.main))
	assert_eq(slots.read(1)["snapshot"], other)


class FailedDeleteSlots extends SaveSlots:
	func delete(_index: int) -> bool:
		return false


func test_failed_delete_keeps_saved_card() -> void:
	var slots := FailedDeleteSlots.new(_temp_dir)
	assert_true(slots.write(1, _snapshot_on_floor(2)))
	var screen := _screen()
	screen.slots = slots
	screen.find_child("Delete1", true, false).pressed.emit()
	screen.find_child("ConfirmDelete", true, false).pressed.emit()
	assert_eq(_icon_path(screen, 1), SlotScreen.RUN_ICON)
	assert_true(screen.find_child("Delete1", true, false).visible)
	assert_eq(slots.read(1)["error"], OK)


func test_cards_show_streak_consistently_and_inside_card_bounds() -> void:
	var slots := SaveSlots.new(_temp_dir)
	assert_true(slots.write(2, _snapshot_on_floor(10)))
	assert_true(slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_true(slots.record_win(2, EndingRules.Kind.SHEPHERD))
	assert_true(slots.record_win(2, EndingRules.Kind.CALL_OF_AID))

	var screen := _screen()
	await wait_process_frames(2)
	assert_true(_streak(screen, 1).is_visible_in_tree())
	assert_eq(_streak(screen, 1).text, "1")
	assert_eq(_icon_path(screen, 1), SlotScreen.EMPTY_ICON)
	assert_eq(_streak(screen, 2).text, "2")
	assert_eq(_number(screen, 2).text, "10")
	assert_eq(_streak(screen, 3).text, "0", "fresh slot consistently shows 0")
	assert_true(_streak(screen, 3).is_visible_in_tree())

	for index in [1, 2, 3]:
		var badge: Control = screen.card(index).get_node("StreakBox")
		var card_rect := screen.card(index).get_global_rect()
		var badge_rect := badge.get_global_rect()
		assert_true(card_rect.encloses(badge_rect), "slot %d streak fits inside card" % index)
		var icon_rect: Rect2 = screen.card(index).get_node("Row/Icon").get_global_rect()
		assert_false(badge_rect.intersects(icon_rect), "slot %d streak avoids main icon" % index)
		if _number(screen, index).visible:
			assert_false(badge_rect.intersects(_number(screen, index).get_global_rect()),
					"slot %d streak avoids floor number" % index)


func test_victories_delete_new_run_and_death_update_only_active_slot_streak() -> void:
	var screen := _screen()
	assert_eq(_streak(screen, 1).text, "0")
	assert_eq(_streak(screen, 2).text, "0")
	assert_eq(_streak(screen, 3).text, "0")

	# Call of Aid victory in slot 1 increments slot 1 only and survives clearing the run save.
	screen.open_slot(1)
	_win_active_run(screen.main, false)
	assert_true(screen.slots.summary(1)["is_empty"], "victory clears the run save")
	assert_eq(screen.slots.win_streak(1), 1)
	assert_eq(screen.slots.win_streak(2), 0)
	assert_eq(screen.slots.win_streak(3), 0)
	screen.main.get_node("Hud/Ending").restart_requested.emit()
	assert_eq(_icon_path(screen, 1), SlotScreen.EMPTY_ICON)
	assert_eq(_streak(screen, 1).text, "1")
	assert_eq(_streak(screen, 2).text, "0")
	assert_eq(_streak(screen, 3).text, "0")

	# Starting a new run in slot 1 keeps the streak; Shepherd victory increments it to 2.
	screen.open_slot(1)
	assert_eq(screen.slots.win_streak(1), 1)
	_win_active_run(screen.main, true)
	assert_eq(screen.slots.win_streak(1), 2)
	assert_eq(screen.slots.win_streak(2), 0)
	screen.main.get_node("Hud/Ending").restart_requested.emit()
	assert_eq(_streak(screen, 1).text, "2")

	# Also give slot 3 a streak so we can verify slot 1 events never touch slot 3.
	screen.open_slot(3)
	_win_active_run(screen.main, false)
	screen.main.get_node("Hud/Ending").restart_requested.emit()
	assert_eq(_streak(screen, 3).text, "1")

	# Starting a new run, pause-restarting, then deleting the saved run leaves slot 1's streak at 2.
	screen.open_slot(1)
	screen.main.get_node("Hud/PauseMenu").restart_requested.emit()
	assert_eq(screen.slots.win_streak(1), 2)
	screen.main.exit_requested.emit()
	assert_eq(_icon_path(screen, 1), SlotScreen.RUN_ICON)
	assert_eq(_streak(screen, 1).text, "2")
	screen.find_child("Delete1", true, false).pressed.emit()
	screen.find_child("ConfirmDelete", true, false).pressed.emit()
	assert_eq(_icon_path(screen, 1), SlotScreen.EMPTY_ICON)
	assert_eq(screen.slots.win_streak(1), 2)
	assert_eq(_streak(screen, 1).text, "2")

	# The Shepherd ending stored a shield (#129): the first death consumes it and keeps the streak.
	assert_true(_shield(screen, 1).visible, "Shepherd win shows the wings")
	screen.open_slot(1)
	screen.main.apply_hit_to_player(
		screen.main.health.half_hearts, screen.main.player.cell + Vector2i.UP
	)
	assert_true(screen.slots.summary(1)["is_empty"])
	assert_eq(screen.slots.win_streak(1), 2)
	assert_false(screen.slots.has_shield(1))
	screen.main.get_node("Hud/GameOver").restart_requested.emit()
	assert_eq(_streak(screen, 1).text, "2")
	assert_false(_shield(screen, 1).visible)

	# With no shield left, death breaks slot 1's streak back to 0 without affecting slot 3.
	screen.open_slot(1)
	screen.main.apply_hit_to_player(
		screen.main.health.half_hearts, screen.main.player.cell + Vector2i.UP
	)
	assert_true(screen.slots.summary(1)["is_empty"])
	assert_eq(screen.slots.win_streak(1), 0)
	assert_eq(screen.slots.win_streak(3), 1)
	screen.main.get_node("Hud/GameOver").restart_requested.emit()
	assert_eq(_streak(screen, 1).text, "0")
	assert_eq(_streak(screen, 3).text, "1")


func test_discovery_requires_payment_and_survives_death_and_deletion() -> void:
	var screen := _screen()
	screen.open_slot(1)
	var main := screen.main
	var table: UpgradeTable = main.upgrade_table
	assert_true(table.unlock())
	main.player.cell = main.floor_data.upgrade_table_room.get_center()
	assert_true(main._try_open_upgrade_table())
	var shop: UpgradeScreen = main.get_node("Hud/UpgradeScreen")
	var panel: PanelContainer = shop.find_child("keen_edge", true, false)
	assert_gt(panel.get_theme_stylebox("panel").get_border_width(SIDE_TOP), 0)
	assert_true(table.add(&"keen_edge"))
	assert_true(table.add(&"wide_sweep"))
	main.currency.total = 0
	assert_false(table.confirm(main.currency))
	assert_eq(screen.slots.discovered_upgrades(1), [])
	main.currency.total = 100
	assert_true(table.confirm(main.currency))
	shop.hide()
	main.apply_hit_to_player(main.health.half_hearts, main.player.cell + Vector2i.UP)
	main.get_node("Hud/GameOver").restart_requested.emit()
	var slots := SaveSlots.new(_temp_dir)
	assert_eq(slots.discovered_upgrades(1), ["keen_edge", "wide_sweep"])
	assert_eq(slots.discovered_upgrades(2), [])
	screen.open_slot(1)
	assert_eq(screen.main.upgrades.level(&"keen_edge"), 0)
	screen.main._open_pause()
	var tree: SkillTreeView = screen.main.get_node("Hud/PauseMenu").find_child("SkillTreeView", true, false)
	var known := tree.get_node_control(&"wide_sweep")
	assert_eq(tree.get_node_state(&"wide_sweep"), SkillTreeView.NodeState.LOCKED)
	assert_lt(known.get_node("Content").modulate.a, 1.0)
	var unknown := tree.get_node_control(&"piercing_shot")
	assert_gt(unknown.get_theme_stylebox("disabled").get_border_width(SIDE_TOP),
			known.get_theme_stylebox("disabled").get_border_width(SIDE_TOP))
	assert_true(slots.delete(1))
	assert_eq(slots.discovered_upgrades(1), ["keen_edge", "wide_sweep"])
	await wait_process_frames(2)


func test_cards_show_wings_only_for_slots_with_a_stored_shield() -> void:
	var slots := SaveSlots.new(_temp_dir)
	assert_true(slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_true(slots.record_win(2, EndingRules.Kind.CALL_OF_AID))
	assert_true(slots.write(3, _snapshot_on_floor(5)))
	assert_true(slots.record_win(3, EndingRules.Kind.SHEPHERD))

	var screen := _screen()
	await wait_process_frames(2)
	assert_true(_shield(screen, 1).is_visible_in_tree())
	assert_false(_shield(screen, 2).visible, "Call of Aid grants no shield")
	assert_true(_shield(screen, 3).is_visible_in_tree(), "wings show on a card with a saved run too")
	for index in [1, 3]:
		var card_rect := screen.card(index).get_global_rect()
		var wings_rect := _shield(screen, index).get_global_rect()
		assert_true(card_rect.encloses(wings_rect), "slot %d wings fit in card" % index)
		var icon_rect: Rect2 = screen.card(index).get_node("Row/Icon").get_global_rect()
		assert_false(wings_rect.intersects(icon_rect), "slot %d wings avoid main icon" % index)
		var badge_rect: Rect2 = screen.card(index).get_node("StreakBox").get_global_rect()
		assert_false(wings_rect.intersects(badge_rect), "slot %d wings avoid streak badge" % index)
		if _number(screen, index).visible:
			assert_false(wings_rect.intersects(_number(screen, index).get_global_rect()),
					"slot %d wings avoid floor number" % index)


func test_gallery_query_requires_exact_flag() -> void:
	assert_true(PlaceholderGallery.requested("?gallery=1"))
	assert_true(PlaceholderGallery.requested("?seed=2&gallery=1&x=0"))
	for query in ["", "?gallery=0", "?gallery=10", "?nogallery=1", "?x=gallery=1"]:
		assert_false(PlaceholderGallery.requested(query))


func test_gallery_shows_world_art_and_returns_without_writing_slots() -> void:
	var screen := _screen()
	assert_true(screen.slots.write(1, _snapshot_on_floor(3)))
	var files := DirAccess.get_files_at(_temp_dir)
	var original := {}
	for file in files:
		original[file] = FileAccess.get_file_as_bytes(_temp_dir.path_join(file))
	var key := InputEventKey.new()
	key.keycode = KEY_F5
	key.pressed = true
	_viewport.push_input(key, true)
	await wait_process_frames(4)
	var gallery := screen.get_node("PlaceholderGallery") as PlaceholderGallery
	assert_false(screen.card(1).is_visible_in_tree())
	var scroller: ScrollContainer = gallery.find_children("*", "ScrollContainer", true, false)[0]
	assert_gt(scroller.get_v_scroll_bar().max_value, scroller.size.y)
	var displayed := {}
	for icon: TextureRect in gallery.find_children("Artwork", "TextureRect", true, false):
		var texture := icon.texture
		if texture is AtlasTexture:
			texture = texture.atlas
		displayed[texture.resource_path] = true
		assert_gt(icon.size.x, 0.0)
		assert_lte(icon.get_global_rect().end.x, float(_viewport.size.x))
	var config: Script = load("res://scripts/world/world_config.gd")
	var constants := config.get_script_constant_map()
	for key_name: String in constants:
		if key_name.ends_with("_TEXTURE"):
			assert_true(displayed.has(constants[key_name]), key_name)
	for plates in [HazardView.ELECTRIC_PLATES, HazardView.BREACH_PLATES, HazardView.FIRE_VENT_PLATES]:
		for plate: Texture2D in plates:
			assert_true(displayed.has(plate.resource_path))
	var overlays := gallery.find_children("*", "MovementRangeView", true, false)
	assert_eq(overlays.size(), 3)
	assert_true(overlays[0].short_move_cells.has(Vector2i.ZERO))
	assert_true(overlays[1].dash_cells.has(Vector2i.ZERO))
	assert_true(overlays[2].aim_cells.has(Vector2i.ZERO))
	(gallery.find_child("Back", true, false) as Button).pressed.emit()
	await wait_process_frames(2)
	assert_true(screen.card(1).is_visible_in_tree())
	assert_null(screen.main)
	assert_eq(DirAccess.get_files_at(_temp_dir), files)
	for file in files:
		assert_eq(FileAccess.get_file_as_bytes(_temp_dir.path_join(file)), original[file])
