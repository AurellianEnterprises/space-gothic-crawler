extends GutTest

var _temp_dir := ""
var _viewport: SubViewport


func before_each() -> void:
	_temp_dir = "user://test_antichrist_ending_%d_%d" % [Time.get_ticks_usec(), get_instance_id()]
	DirAccess.make_dir_recursive_absolute(_temp_dir)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1080, 1920)
	add_child_autofree(_viewport)


func after_each() -> void:
	var dir := DirAccess.open(_temp_dir)
	if dir != null:
		for file: String in dir.get_files():
			DirAccess.remove_absolute(_temp_dir.path_join(file))
		for sub: String in dir.get_directories():
			DirAccess.remove_absolute(_temp_dir.path_join(sub))
	DirAccess.remove_absolute(_temp_dir)


func _spawn_floor_10(seed_value: int = 42, slots: SaveSlots = null, slot_index: int = 0) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = CombatConfig.BOSS_FLOOR
	main.settings_path = _temp_dir.path_join("settings.json")
	if slots != null:
		main.save_slots = slots
		main.active_slot = slot_index
	_viewport.add_child(main)
	return main


func _find_boss(main: Node2D) -> FinalBoss:
	for enemy: DamageableEntity in main.enemies:
		if enemy is FinalBoss:
			return enemy
	fail_test("Missing final boss")
	return null


func _click(control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		_viewport.push_input(event, true)


func _trigger_and_resolve_offer(main: Node2D, accept: bool) -> FinalBoss:
	var boss := _find_boss(main)
	main._open_offer(boss)
	assert_true(main._offer_popup.visible)
	if accept:
		main._offer_popup._confirm()
	else:
		main._offer_popup._cancel()
	assert_false(main._offer_popup.visible)
	return boss


func test_accepting_offer_then_lighting_beacon_gives_antichrist_ending_and_hellscape_sequence() -> void:
	var main := _spawn_floor_10(42)
	watch_signals(main)
	# Even with all 10 floors sanctified, accepting the offer triggers Antichrist.
	for depth in range(1, CombatConfig.BOSS_FLOOR + 1):
		main.sanctification.plant(depth)
	var boss := _trigger_and_resolve_offer(main, true)
	assert_true(main.offer_accepted)
	assert_true(boss.passive)
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main._try_light_beacon())
	assert_true(main.is_run_won)
	assert_eq(
		get_signal_parameters(main, "run_won"),
		[EndingRules.Kind.ANTICHRIST, CombatConfig.BOSS_FLOOR]
	)

	var ending: EndingScreen = main.get_node("Hud/Ending")
	assert_true(ending.visible)
	assert_eq(ending.ending_kind(), EndingRules.Kind.ANTICHRIST)
	assert_eq(ending.antichrist_frame(), 0, "starts on the peaceful false all-clear frame")
	assert_eq(ending.color, EndingScreen._DEFAULT_BG)

	await wait_seconds(
		EndingScreen.ANTICHRIST_HOLD_SECONDS + EndingScreen.ANTICHRIST_SHIFT_SECONDS + 0.2
	)
	assert_eq(
		ending.antichrist_frame(),
		EndingScreen.ANTICHRIST_FRAMES - 1,
		"ends on the biomechanical hellscape frame"
	)
	assert_eq(ending.color, EndingScreen._HELLSCAPE_BG)

	# Reloading a won Antichrist snapshot re-opens the Antichrist ending screen.
	var snap := RunSnapshot.capture(main)
	var copy := _spawn_floor_10(1)
	assert_eq(RunSnapshot.restore(copy, JSON.parse_string(JSON.stringify(snap))), OK)
	var copy_ending: EndingScreen = copy.get_node("Hud/Ending")
	assert_true(copy_ending.visible)
	assert_eq(copy_ending.ending_kind(), EndingRules.Kind.ANTICHRIST)


func test_antichrist_ending_breaks_streak_consumes_shield_and_leaves_challenge_unchanged() -> void:
	# 1. Normal run with streak and no shield: Antichrist resets streak to 0.
	var normal_slots := SaveSlots.new(_temp_dir, false)
	for _i in 3:
		assert_true(normal_slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_eq(normal_slots.win_streak(1), 3)
	assert_false(normal_slots.has_shield(1))

	var run_break := _spawn_floor_10(101, normal_slots, 1)
	_trigger_and_resolve_offer(run_break, true)
	run_break.player.cell = run_break.floor_data.elevator_cell
	assert_true(run_break._try_light_beacon())
	assert_eq(normal_slots.win_streak(1), 0, "Antichrist breaks an unshielded streak")
	run_break.free()

	# 2. Normal run with a stored Shepherd shield: shield is consumed and keeps the streak.
	assert_true(normal_slots.record_win(2, EndingRules.Kind.CALL_OF_AID))
	assert_true(normal_slots.record_win(2, EndingRules.Kind.SHEPHERD))
	assert_eq(normal_slots.win_streak(2), 2)
	assert_true(normal_slots.has_shield(2))

	var run_shield := _spawn_floor_10(202, normal_slots, 2)
	_trigger_and_resolve_offer(run_shield, true)
	run_shield.player.cell = run_shield.floor_data.elevator_cell
	assert_true(run_shield._try_light_beacon())
	assert_eq(normal_slots.win_streak(2), 2, "stored shield keeps the streak on Antichrist")
	assert_false(normal_slots.has_shield(2), "stored shield is consumed")
	run_shield.free()

	# 3. Challenge run: neither streak nor shield changes.
	assert_true(normal_slots.record_win(3, EndingRules.Kind.CALL_OF_AID))
	assert_true(normal_slots.record_win(3, EndingRules.Kind.SHEPHERD))
	var challenge_slots := SaveSlots.new(_temp_dir, true)
	var run_challenge := _spawn_floor_10(303, challenge_slots, 3)
	_trigger_and_resolve_offer(run_challenge, true)
	run_challenge.player.cell = run_challenge.floor_data.elevator_cell
	assert_true(run_challenge._try_light_beacon())
	assert_eq(normal_slots.win_streak(3), 2, "challenge Antichrist leaves streak unchanged")
	assert_true(normal_slots.has_shield(3), "challenge Antichrist leaves shield unchanged")


func test_antichrist_share_card_has_label_slug_and_distinct_visuals() -> void:
	var main := _spawn_floor_10(6660)
	main.streak_difficulty = 4
	var exported: Array[Dictionary] = []
	main.share_exporter = func(png: PackedByteArray, filename: String, record: Dictionary) -> void:
		exported.append({"png": png, "filename": filename, "record": record})

	_trigger_and_resolve_offer(main, true)
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main._try_light_beacon())
	await wait_process_frames(2)

	var ending: EndingScreen = main.get_node("Hud/Ending")
	_click(ending.find_child("ShareButton", true, false))
	assert_eq(exported.size(), 1)
	assert_eq(exported[0]["filename"], "debrief-seed-6660-d4-antichrist.png")

	var record: Dictionary = exported[0]["record"]
	assert_true(record["won"])
	assert_eq(record["ending"], EndingRules.Kind.ANTICHRIST)
	assert_eq(ShareCard.outcome_label(record), "ANTICHRIST")
	assert_eq(ShareCard.describe_fields(record)["outcome"], "ANTICHRIST")

	var anti_img := Image.new()
	assert_eq(anti_img.load_png_from_buffer(exported[0]["png"]), OK)
	assert_eq(anti_img.get_size(), Vector2i(ShareCard.CARD_WIDTH, ShareCard.CARD_HEIGHT))

	var aid_record := record.duplicate(true)
	aid_record["ending"] = EndingRules.Kind.CALL_OF_AID
	var shepherd_record := record.duplicate(true)
	shepherd_record["ending"] = EndingRules.Kind.SHEPHERD
	var death_record := record.duplicate(true)
	death_record["won"] = false
	death_record["ending"] = ShareCard.OUTCOME_DEATH

	for other_img: Image in [
		ShareCard.render_image(aid_record),
		ShareCard.render_image(shepherd_record),
		ShareCard.render_image(death_record),
	]:
		assert_ne(anti_img.get_pixel(16, 16), other_img.get_pixel(16, 16))


func test_rejecting_offer_and_defeating_boss_still_gives_call_of_aid_and_shepherd() -> void:
	var slots := SaveSlots.new(_temp_dir, false)

	# Reject + defeat boss without full sanctification -> Call of Aid, streak +1.
	var aid_run := _spawn_floor_10(501, slots, 1)
	watch_signals(aid_run)
	var aid_boss := _trigger_and_resolve_offer(aid_run, false)
	assert_false(aid_run.offer_accepted)
	aid_boss.take_damage(aid_boss.hp)
	aid_run.player.cell = aid_run.floor_data.elevator_cell
	assert_true(aid_run._try_light_beacon())
	assert_eq(get_signal_parameters(aid_run, "run_won"), [EndingRules.Kind.CALL_OF_AID, 0])
	assert_eq(slots.win_streak(1), 1)
	var aid_ending: EndingScreen = aid_run.get_node("Hud/Ending")
	assert_eq(
		aid_ending.find_child("Emblem", true, false).texture.resource_path,
		WorldConfig.AID_TEXTURE
	)
	aid_run.free()

	# Reject + defeat boss with all 10 floors sanctified -> Shepherd, streak +1 and shield.
	var shep_run := _spawn_floor_10(502, slots, 1)
	watch_signals(shep_run)
	var shep_boss := _trigger_and_resolve_offer(shep_run, false)
	shep_boss.take_damage(shep_boss.hp)
	for depth in range(1, CombatConfig.BOSS_FLOOR + 1):
		shep_run.sanctification.plant(depth)
	shep_run.player.cell = shep_run.floor_data.elevator_cell
	assert_true(shep_run._try_light_beacon())
	assert_eq(
		get_signal_parameters(shep_run, "run_won"),
		[EndingRules.Kind.SHEPHERD, CombatConfig.BOSS_FLOOR]
	)
	assert_eq(slots.win_streak(1), 2)
	assert_true(slots.has_shield(1))
	var shep_ending: EndingScreen = shep_run.get_node("Hud/Ending")
	assert_eq(
		shep_ending.find_child("Emblem", true, false).texture.resource_path,
		WorldConfig.SHEPHERD_TEXTURE
	)
