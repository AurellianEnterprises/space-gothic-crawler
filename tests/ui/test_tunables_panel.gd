extends GutTest
## F4 debug table and `?tune=1` phone tuning controls, HUD/share badge, and session-only lifecycle.

const SCREEN := Vector2i(1080, 1920)
const MIN_TOUCH_SIZE := 120.0

var viewport: SubViewport
var main: Node2D
var panel: TunablesPanel
var _temp_dir: String


func before_each() -> void:
	Tunables.url_search_override = null
	Tunables.reset_all()
	_temp_dir = "user://test_phone_tuning_%d_%d" % [Time.get_ticks_usec(), get_instance_id()]
	DirAccess.make_dir_recursive_absolute(_temp_dir)
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	main = _spawn_main()
	panel = main.get_node("Hud/TunablesPanel")


func after_each() -> void:
	Tunables.url_search_override = null
	Tunables.reset_all()
	var dir := DirAccess.open(_temp_dir)
	if dir != null:
		for file_name: String in dir.get_files():
			DirAccess.remove_absolute(_temp_dir.path_join(file_name))
	if DirAccess.dir_exists_absolute(_temp_dir):
		DirAccess.remove_absolute(_temp_dir)


func _spawn_main() -> Node2D:
	var scene: Node2D = load("res://scenes/main.tscn").instantiate()
	scene.settings_path = _temp_dir.path_join("settings.cfg")
	viewport.add_child(scene)
	return scene


func _press_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		viewport.push_input(event)


func _press_f4() -> void:
	_press_key(KEY_F4)


func _press_pause() -> void:
	_press_key(KEY_ESCAPE)


func _press(button: BaseButton) -> void:
	button.pressed.emit()
	Input.flush_buffered_events()


func test_f4_toggles_the_grouped_table_without_a_turn() -> void:
	assert_false(panel.visible, "starts hidden")
	_press_f4()
	await wait_process_frames(3)
	assert_true(panel.visible)

	var texts: Array[String] = []
	for label: Label in panel.find_children("*", "Label", true, false):
		texts.append(label.text)
		var rect := label.get_global_rect()
		assert_true(rect.position.x >= 0 and rect.end.x <= SCREEN.x, "%s fits" % label.text)
	for entry in Tunables.entries():
		for key: String in ["group", "name", "source"]:
			assert_has(texts, entry[key])
	assert_has(texts, "2, 2, 3, 3, 4, 4, 5, 5, 6, 6", "demon count per floor")

	var scroll: ScrollContainer = panel.find_child("Scroll", true, false)
	assert_gt(scroll.get_v_scroll_bar().max_value, scroll.size.y, "the table scrolls")

	_press_f4()
	assert_false(panel.visible)
	assert_eq(main.turns.get_turn(), 0)


func test_f4_does_nothing_in_release() -> void:
	panel.enabled = false
	_press_f4()
	assert_false(panel.visible)


func test_without_tune_flag_no_tune_button_appears() -> void:
	main.free()
	for query: Variant in [null, "", "?gallery=1", "?tune=0"]:
		Tunables.url_search_override = query
		var scene := _spawn_main()
		await wait_process_frames(2)
		var menu: PauseMenu = scene.get_node("Hud/PauseMenu")
		var badge: TunedBadge = scene.get_node("Hud/TunedBadge")
		_press_pause()
		await wait_process_frames(1)
		assert_true(menu.visible)
		var tune_btn: Button = menu.find_child("Tune", true, false)
		assert_false(tune_btn.is_visible_in_tree(), "no Tune button for query %s" % str(query))
		assert_false(badge.is_visible_in_tree(), "no tuned badge without edits")
		scene.free()


func test_tune_flag_opens_touch_panel_from_pause_on_portrait_phone() -> void:
	main.free()
	Tunables.url_search_override = "?tune=1"
	main = _spawn_main()
	panel = main.get_node("Hud/TunablesPanel")
	# Act like a web release export: F4 is disabled, only the pause menu Tune button opens it.
	panel.enabled = false
	await wait_process_frames(2)

	var menu: PauseMenu = main.get_node("Hud/PauseMenu")
	_press_pause()
	await wait_process_frames(2)

	var tune_btn: Button = menu.find_child("Tune", true, false)
	assert_true(tune_btn.is_visible_in_tree(), "Tune button appears with ?tune=1")
	assert_gte(tune_btn.size.x, MIN_TOUCH_SIZE)
	assert_gte(tune_btn.size.y, MIN_TOUCH_SIZE)
	assert_true(Rect2(Vector2.ZERO, Vector2(SCREEN)).encloses(tune_btn.get_global_rect()))

	_press(tune_btn)
	await wait_process_frames(2)
	assert_true(panel.visible, "Tune button opens the tunables table")
	assert_true(main.turns.paused)

	# Every button inside the table is touch-sized and fits within the portrait phone width.
	var checked_buttons := 0
	for btn: Button in panel.find_children("*", "Button", true, false):
		var rect := btn.get_global_rect()
		assert_gte(btn.size.x, MIN_TOUCH_SIZE, "%s width is touch-sized" % btn.name)
		assert_gte(btn.size.y, MIN_TOUCH_SIZE, "%s height is touch-sized" % btn.name)
		assert_true(rect.position.x >= 0 and rect.end.x <= SCREEN.x, "%s fits portrait width" % btn.name)
		checked_buttons += 1
	assert_gt(checked_buttons, 10)

	# Edit melee damage, bool toggle, and basic demon base count using the touch buttons.
	var melee_row := panel.find_row("combat_config.gd: MELEE_DAMAGE")
	var melee_plus: Button = melee_row.find_child("Plus", true, false)
	var default_melee := CombatConfig.MELEE_DAMAGE
	_press(melee_plus)
	assert_eq(CombatConfig.MELEE_DAMAGE, default_melee + 1)
	assert_eq((melee_row.find_child("Value", true, false) as Label).text, str(default_melee + 1))

	var shove_row := panel.find_row("combat_config.gd: SHOVE_CANCELS_WARNING")
	_press(shove_row.find_child("Toggle", true, false))
	assert_false(CombatConfig.SHOVE_CANCELS_WARNING)
	assert_eq((shove_row.find_child("Value", true, false) as Label).text, "false")

	var demon_count_row := panel.find_row("combat_config.gd: BASIC_DEMON_BASE_COUNT")
	_press(demon_count_row.find_child("Plus", true, false))
	var derived_row := panel.find_row("combat_config.gd: basic_demon_count_for_floor()")
	assert_eq(
		(derived_row.find_child("Value", true, false) as Label).text,
		"3, 3, 4, 4, 5, 5, 6, 6, 7, 7",
		"derived floor count row updates live"
	)

	# Close returns to the pause menu; Resume returns to live play using the tuned damage.
	_press(panel.find_child("Close", true, false))
	assert_false(panel.visible)
	assert_true(menu.visible)
	assert_true(main.turns.paused)

	_press(menu.find_child("Resume", true, false))
	assert_false(menu.visible)
	assert_false(main.turns.paused)
	assert_eq(main.turns.get_turn(), 0)

	# Verify tuned MELEE_DAMAGE applies to live gameplay immediately.
	var target: DamageableEntity = main.enemies[0]
	target.hp = 20
	main.player.facing = Facing.Dir.NORTH
	target.cell = main.player.cell + Vector2i.UP
	main.floor_data.grid.set_cell(target.cell, GridMapData.Cell.FLOOR)
	assert_true(main.attacks.try_melee())
	assert_eq(target.hp, 20 - (default_melee + 1), "live melee hit uses tuned damage")


func test_tuned_values_never_save_and_reset_on_reload() -> void:
	main.free()
	Tunables.url_search_override = "?tune=1"
	var screen := SlotScreen.new()
	screen.save_dir = _temp_dir
	viewport.add_child(screen)
	await wait_process_frames(1)

	screen.open_slot(1)
	await wait_process_frames(2)
	var slot_main: Node2D = screen.main
	slot_main.settings_path = _temp_dir.path_join("settings.cfg")
	var original_seed: int = slot_main.run_seed
	var default_ap := CombatConfig.PLAYER_ACTION_POINTS
	var default_melee := CombatConfig.MELEE_DAMAGE
	var default_reward := RewardConfig.NORMAL_KILL_CURRENCY

	# Advance one clean untuned turn so the slot holds a distinct resumable turn.
	assert_true(slot_main.turns.submit_action(TurnAction.wait()))
	assert_eq(slot_main.turns.get_turn(), 1)
	assert_eq(screen.slots.read(1)["error"], OK)

	# Tune AP above default plus damage/rewards and finish a tuned turn.
	assert_true(Tunables.set_value("combat_config.gd: PLAYER_ACTION_POINTS", default_ap + 1))
	assert_true(Tunables.set_value("combat_config.gd: MELEE_DAMAGE", default_melee + 3))
	assert_true(Tunables.set_value("reward_config.gd: NORMAL_KILL_CURRENCY", default_reward + 4))
	assert_true(slot_main.turns.submit_action(TurnAction.wait()))
	assert_eq(slot_main.turns.get_turn(), 2)
	assert_eq(slot_main.turns.action_points, default_ap + 1, "tuned turn refills to tuned AP cap")
	assert_false(slot_main.autosave(), "tuned run does not overwrite the resumable slot")

	# Resetting mid-run still protects the slot from the already-tuned run state.
	Tunables.reset_all()
	assert_false(slot_main.autosave(), "post-reset autosave does not overwrite slot with tuned AP")
	assert_true(slot_main.turns.submit_action(TurnAction.wait()))
	assert_eq(slot_main.turns.get_turn(), 3)
	assert_false(slot_main.autosave(), "run stays non-saving after reset until a fresh run")

	# Save snapshot on disk contains no tuned values or flags and stays at the clean turn.
	var saved_text := FileAccess.get_file_as_string(screen.slots.slot_path(1))
	assert_false(saved_text.contains("tunables"))
	assert_false(saved_text.contains("tuned"))
	assert_false(saved_text.contains("MELEE_DAMAGE"))
	assert_false(saved_text.contains("NORMAL_KILL_CURRENCY"))

	# Simulate a browser reload (session memory cleared, no ?tune=1 flag).
	screen.free()
	Tunables.reset_all()
	Tunables.url_search_override = ""

	var reloaded := SlotScreen.new()
	reloaded.save_dir = _temp_dir
	viewport.add_child(reloaded)
	await wait_process_frames(1)
	var saved_before_open := reloaded.slots.read(1)
	assert_eq(saved_before_open["error"], OK, "slot remains valid against default config after reload")
	reloaded.open_slot(1)
	await wait_process_frames(2)

	assert_eq(reloaded.main.run_seed, original_seed, "reload resumes the exact same run")
	assert_eq(reloaded.main.turns.get_turn(), 1, "resumes at the last untuned turn")
	assert_eq(reloaded.main.turns.action_points, default_ap, "resumed AP matches default config")
	assert_eq(CombatConfig.PLAYER_ACTION_POINTS, default_ap, "reload resets AP tunable")
	assert_eq(CombatConfig.MELEE_DAMAGE, default_melee, "reload resets combat tunables")
	assert_eq(RewardConfig.NORMAL_KILL_CURRENCY, default_reward, "reload resets reward tunables")
	assert_false(Tunables.is_tuned())
	assert_false(reloaded.main.get_node("Hud/TunedBadge").is_visible_in_tree())
	_press_pause()
	await wait_process_frames(1)
	assert_true(reloaded.main.get_node("Hud/PauseMenu").visible)
	var tune_btn: Button = reloaded.main.get_node("Hud/PauseMenu").find_child("Tune", true, false)
	assert_false(tune_btn.is_visible_in_tree())
	reloaded.free()


func test_snapshot_validation_and_slots_stay_safe_across_tuned_limits() -> void:
	main.free()
	Tunables.url_search_override = "?tune=1"
	var screen := SlotScreen.new()
	screen.save_dir = _temp_dir
	viewport.add_child(screen)
	await wait_process_frames(1)

	# Seed a win streak so we can also confirm tuned death never breaks it or deletes the slot.
	assert_true(screen.slots.record_win(1))
	assert_eq(screen.slots.win_streak(1), 1)

	screen.open_slot(1)
	await wait_process_frames(2)
	var slot_main: Node2D = screen.main
	slot_main.settings_path = _temp_dir.path_join("settings.cfg")
	var original_seed: int = slot_main.run_seed
	var default_ap := CombatConfig.PLAYER_ACTION_POINTS
	var default_dash_cd := CombatConfig.DASH_COOLDOWN_TURNS
	var default_demon_hp := CombatConfig.BASIC_DEMON_HP

	assert_true(slot_main.turns.submit_action(TurnAction.wait()))
	assert_eq(slot_main.turns.get_turn(), 1)

	# 1. Over-cap AP, dash cooldown, and enemy HP snapshots are rejected even while tuned.
	assert_true(Tunables.set_value("combat_config.gd: PLAYER_ACTION_POINTS", default_ap + 2))
	assert_true(Tunables.set_value("combat_config.gd: DASH_COOLDOWN_TURNS", default_dash_cd + 2))
	assert_true(Tunables.set_value("combat_config.gd: BASIC_DEMON_HP", default_demon_hp + 5))

	assert_true(slot_main.turns.submit_action(TurnAction.wait()))
	var ap_snap := RunSnapshot.capture(slot_main)
	assert_eq(ap_snap["action_points"], default_ap + 2)
	assert_eq(
		RunSnapshot.validate(ap_snap),
		ERR_INVALID_DATA,
		"RunSnapshot rejects tuned over-cap AP against compiled defaults"
	)

	var dash_snap := RunSnapshot.capture(slot_main)
	dash_snap["action_points"] = default_ap
	dash_snap["upgrades"] = {"dash": 1}
	dash_snap["dash_cooldown"] = default_dash_cd + 2
	assert_eq(
		RunSnapshot.validate(dash_snap),
		ERR_INVALID_DATA,
		"RunSnapshot rejects tuned over-cap dash cooldown against compiled defaults"
	)

	var enemy_hp_snap := RunSnapshot.capture(slot_main)
	enemy_hp_snap["action_points"] = default_ap
	var mutated_enemy := false
	for row: Dictionary in enemy_hp_snap["enemies"]:
		if row["kind"] == "demon":
			row["hp"] = default_demon_hp + 5
			mutated_enemy = true
			break
	assert_true(mutated_enemy, "floor 1 snapshot includes a basic demon")
	assert_eq(
		RunSnapshot.validate(enemy_hp_snap),
		ERR_INVALID_DATA,
		"RunSnapshot rejects tuned over-cap enemy HP against compiled defaults"
	)

	# 2. Dying during a tuned run does not erase the pre-tuning slot save or break win streak.
	slot_main.apply_hit_to_player(slot_main.health.max_half_hearts, slot_main.player.cell + Vector2i.DOWN)
	assert_false(slot_main.health.is_alive())
	assert_eq(screen.slots.win_streak(1), 1, "tuned death keeps existing win streak")
	assert_eq(screen.slots.read(1)["error"], OK, "tuned death keeps existing resumable slot")

	# 3. Lowering limits below defaults while tuned still lets the clean slot read and resume.
	screen.free()
	Tunables.reset_all()
	assert_true(Tunables.set_value("combat_config.gd: PLAYER_ACTION_POINTS", 1))
	assert_true(Tunables.set_value("combat_config.gd: BASIC_DEMON_HP", 1))
	var lowered_screen := SlotScreen.new()
	lowered_screen.save_dir = _temp_dir
	viewport.add_child(lowered_screen)
	await wait_process_frames(1)
	assert_eq(
		lowered_screen.slots.read(1)["error"],
		OK,
		"clean slot still validates when tunables are lowered below defaults"
	)
	lowered_screen.open_slot(1)
	await wait_process_frames(2)
	assert_eq(lowered_screen.main.run_seed, original_seed)
	assert_eq(lowered_screen.main.turns.get_turn(), 1)
	assert_eq(lowered_screen.main.turns.action_points, default_ap)
	lowered_screen.free()

	# 4. After reload back to defaults, the same run resumes cleanly with default config.
	Tunables.reset_all()
	Tunables.url_search_override = ""
	var reloaded := SlotScreen.new()
	reloaded.save_dir = _temp_dir
	viewport.add_child(reloaded)
	await wait_process_frames(1)
	assert_eq(reloaded.slots.read(1)["error"], OK)
	reloaded.open_slot(1)
	await wait_process_frames(2)
	assert_eq(reloaded.main.run_seed, original_seed)
	assert_eq(reloaded.main.turns.get_turn(), 1)
	assert_eq(reloaded.main.turns.action_points, default_ap)
	assert_eq(reloaded.slots.win_streak(1), 1)
	reloaded.free()


func test_tuned_badge_shows_in_hud_and_share_card_only_while_tuned() -> void:
	main.free()
	Tunables.url_search_override = "?tune=1"
	main = _spawn_main()
	panel = main.get_node("Hud/TunablesPanel")
	var badge: TunedBadge = main.get_node("Hud/TunedBadge")
	await wait_process_frames(2)

	# Untuned: HUD badge hidden and ShareCard omits tuned flag.
	assert_false(badge.is_visible_in_tree())
	var untuned_record := ShareCard.record_from_main(main)
	assert_false(untuned_record["tuned"])
	assert_eq(ShareCard.describe_fields(untuned_record)["tuned"], "")
	var untuned_png := ShareCard.render_png(untuned_record)

	# Edit a value through the panel: HUD badge and ShareCard badge appear.
	_press_pause()
	_press(main.get_node("Hud/PauseMenu").find_child("Tune", true, false))
	await wait_process_frames(1)
	var melee_row := panel.find_row("combat_config.gd: MELEE_DAMAGE")
	_press(melee_row.find_child("Plus", true, false))
	_press(panel.find_child("Close", true, false))
	_press(main.get_node("Hud/PauseMenu").find_child("Resume", true, false))
	await wait_process_frames(2)

	assert_true(badge.is_visible_in_tree(), "HUD badge shows while tuned")
	var badge_rect: Rect2 = (badge.find_child("Badge", true, false) as Control).get_global_rect()
	assert_true(Rect2(Vector2.ZERO, Vector2(SCREEN)).encloses(badge_rect))
	for other_path: String in [
		"Hud/PauseCorner/Pause",
		"Hud/ActionPoints/Row",
		"Hud/Hearts/Row",
		"Hud/FloorCounter/Number",
		"Hud/CurrencyCounter/Row",
		"Hud/DebugOverlay/Label",
	]:
		var other: Control = main.get_node(other_path)
		assert_false(
			badge_rect.intersects(other.get_global_rect()),
			"HUD badge clear of %s" % other_path
		)

	var tuned_record := ShareCard.record_from_main(main)
	assert_true(tuned_record["tuned"])
	assert_eq(ShareCard.describe_fields(tuned_record)["tuned"], "TUNED")
	var tuned_png := ShareCard.render_png(tuned_record)
	assert_ne(tuned_png, untuned_png, "ShareCard PNG visibly renders the tuned badge")
	assert_eq(ShareCard.render_png(tuned_record), tuned_png, "tuned ShareCard is deterministic")

	# Returning the value to default clears both badges immediately.
	_press_pause()
	_press(main.get_node("Hud/PauseMenu").find_child("Tune", true, false))
	_press(melee_row.find_child("Minus", true, false))
	assert_false(Tunables.is_tuned())
	assert_false(badge.is_visible_in_tree(), "HUD badge hides when back at defaults")
	assert_eq(
		ShareCard.render_png(ShareCard.record_from_main(main)),
		untuned_png,
		"ShareCard returns to untuned PNG when values return to default"
	)

	# Reset button clears multiple tuned values and hides the badge.
	_press(melee_row.find_child("Plus", true, false))
	assert_true(badge.is_visible_in_tree())
	_press(panel.find_child("Reset", true, false))
	assert_false(Tunables.is_tuned())
	assert_false(badge.is_visible_in_tree(), "Reset clears tuned state and hides HUD badge")


func test_tuning_dash_range_updates_highlights_and_protects_save_slot() -> void:
	main.free()
	Tunables.url_search_override = "?tune=1"
	var screen := SlotScreen.new()
	screen.save_dir = _temp_dir
	viewport.add_child(screen)
	await wait_process_frames(1)

	screen.open_slot(1)
	await wait_process_frames(2)
	var slot_main: Node2D = screen.main
	slot_main.settings_path = _temp_dir.path_join("settings.cfg")
	slot_main._unregister_enemies()
	var original_seed: int = slot_main.run_seed
	var default_dash := CombatConfig.PLAYER_DASH_RANGE
	assert_eq(default_dash, 5)
	assert_eq(Tunables.default_value("combat_config.gd: PLAYER_DASH_RANGE"), 5)

	# Advance one clean untuned turn and prepare an open 7-tile corridor in bounds.
	assert_true(slot_main.turns.submit_action(TurnAction.wait()))
	assert_eq(slot_main.turns.get_turn(), 1)
	var start: Vector2i = slot_main.player.cell
	var step_dir := (
		Vector2i(1, 0)
		if slot_main.floor_data.grid.is_in_bounds(start + Vector2i(7, 0))
		else Vector2i(-1, 0)
	)
	for step in range(1, 8):
		var cell := start + step_dir * step
		slot_main.floor_data.grid.set_cell(cell, GridMapData.Cell.FLOOR)
		slot_main.floor_data.grid.cover.erase(cell)
	for enemy: DamageableEntity in slot_main.enemies:
		enemy.cell = Vector2i(0, 0)
	slot_main._refresh()

	var view: MovementRangeView = slot_main.get_node("World/MovementRangeView")
	assert_true(view.dash_cells.has(start + step_dir * 5))
	assert_false(view.dash_cells.has(start + step_dir * 6))

	# Tune PLAYER_DASH_RANGE up via the ?tune=1 panel -> highlight and dash reach expand live.
	var slot_panel: TunablesPanel = slot_main.get_node("Hud/TunablesPanel")
	var slot_menu: PauseMenu = slot_main.get_node("Hud/PauseMenu")
	_press_pause()
	await wait_process_frames(1)
	_press(slot_menu.find_child("Tune", true, false))
	await wait_process_frames(1)
	var dash_row := slot_panel.find_row("combat_config.gd: PLAYER_DASH_RANGE")
	assert_eq((dash_row.find_child("Value", true, false) as Label).text, "5")
	_press(dash_row.find_child("Plus", true, false))
	assert_eq(CombatConfig.PLAYER_DASH_RANGE, 6)
	assert_true(
		view.dash_cells.has(start + step_dir * 6),
		"tuned dash range refreshes highlight immediately"
	)

	_press(slot_panel.find_child("Close", true, false))
	_press(slot_menu.find_child("Resume", true, false))
	await wait_process_frames(1)

	assert_true(slot_main.movement.try_move_to(start + step_dir * 6))
	assert_eq(slot_main.player.cell, start + step_dir * 6)
	assert_eq(slot_main.turns.get_turn(), 2)
	assert_false(slot_main.autosave(), "tuned dash does not overwrite clean slot save")

	# Resetting and reloading keeps the clean slot valid and resumes at the untuned turn.
	screen.free()
	Tunables.reset_all()
	Tunables.url_search_override = ""
	var reloaded := SlotScreen.new()
	reloaded.save_dir = _temp_dir
	viewport.add_child(reloaded)
	await wait_process_frames(1)
	assert_eq(reloaded.slots.read(1)["error"], OK)
	reloaded.open_slot(1)
	await wait_process_frames(2)
	assert_eq(reloaded.main.run_seed, original_seed)
	assert_eq(reloaded.main.turns.get_turn(), 1)
	assert_eq(CombatConfig.PLAYER_DASH_RANGE, 5)
	reloaded.free()
