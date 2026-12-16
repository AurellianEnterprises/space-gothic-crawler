extends GutTest

var _temp_dir: String
var _slots: SaveSlots
var _viewport: SubViewport


func before_each() -> void:
	var unique := "test_save_slots_%d_%d" % [Time.get_ticks_usec(), get_instance_id()]
	_temp_dir = "user://".path_join(unique)
	DirAccess.make_dir_recursive_absolute(_temp_dir)
	_slots = SaveSlots.new(_temp_dir)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1080, 1920)
	add_child_autofree(_viewport)


func after_each() -> void:
	_remove_tree(_temp_dir)


func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var dir := DirAccess.open(path)
	if dir != null:
		dir.list_dir_begin()
		var entry := dir.get_next()
		while not entry.is_empty():
			if entry != "." and entry != "..":
				var child := path.path_join(entry)
				if dir.current_is_dir():
					_remove_tree(child)
				else:
					DirAccess.remove_absolute(child)
			entry = dir.get_next()
		dir.list_dir_end()
	DirAccess.remove_absolute(path)


func _capture_snapshot(seed_value: int, depth: int, steps: int = 0) -> Dictionary:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	_viewport.add_child(main)
	for _i in steps:
		main.turns.submit_action(TurnAction.wait())
	var snap := RunSnapshot.capture(main)
	main.free()
	return snap


func _write_raw(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(text)
	file.close()


func test_default_dir_and_constants() -> void:
	var defaults := SaveSlots.new()
	assert_eq(SaveSlots.SLOT_COUNT, 3)
	assert_eq(defaults.base_dir, SaveSlots.DEFAULT_DIR)
	assert_eq(defaults.slot_path(1), "user://saves/slot_1.json")
	assert_eq(defaults.slot_path(2), "user://saves/slot_2.json")
	assert_eq(defaults.slot_path(3), "user://saves/slot_3.json")


func test_write_and_read_round_trips_all_three_slots_independently() -> void:
	var snaps: Dictionary[int, Dictionary] = {
		1: _capture_snapshot(101, 1, 1),
		2: _capture_snapshot(1797290123456, 5, 2),
		3: _capture_snapshot(909, 10, 1),
	}

	for index: int in [1, 2, 3]:
		assert_true(_slots.write(index, snaps[index]))
		assert_true(FileAccess.file_exists(_temp_dir.path_join("slot_%d.json" % index)))
		assert_false(FileAccess.file_exists(_temp_dir.path_join("slot_%d.json.tmp" % index)))

	for index: int in [1, 2, 3]:
		var result := _slots.read(index)
		assert_eq(result["error"], OK)
		assert_eq(result["floor_index"], snaps[index]["floor_index"])
		assert_gt(result["saved_at"], 0)
		assert_eq(result["snapshot"], snaps[index])
		assert_eq(JSON.stringify(result["snapshot"]), JSON.stringify(snaps[index]))

		var resumed: Node2D = load("res://scenes/main.tscn").instantiate()
		_viewport.add_child(resumed)
		assert_eq(resumed.resume_from(result["snapshot"]), OK)
		assert_eq(RunSnapshot.capture(resumed), snaps[index])
		resumed.free()

	# Overwriting slot 2 updates only slot 2 and leaves slots 1 and 3 intact.
	var updated := _capture_snapshot(202, 7, 3)
	assert_true(_slots.write(2, updated))
	assert_eq(_slots.read(1)["snapshot"], snaps[1])
	assert_eq(_slots.read(2)["snapshot"], updated)
	assert_eq(_slots.read(3)["snapshot"], snaps[3])


func test_out_of_range_indices_are_rejected() -> void:
	var snap := _capture_snapshot(42, 1)
	for bad_index: int in [-1, 0, 4, 99]:
		assert_false(SaveSlots.is_valid_index(bad_index))
		assert_eq(_slots.slot_path(bad_index), "")
		assert_false(_slots.write(bad_index, snap))
		assert_eq(_slots.read(bad_index)["error"], ERR_INVALID_PARAMETER)
		assert_eq(_slots.take(bad_index)["error"], ERR_INVALID_PARAMETER)
		assert_false(_slots.delete(bad_index))
		var info := _slots.summary(bad_index)
		assert_true(info["is_empty"])
		assert_eq(info["error"], ERR_INVALID_PARAMETER)


func test_take_returns_snapshot_once_and_clears_only_that_slot() -> void:
	var snap1 := _capture_snapshot(11, 2, 1)
	var snap2 := _capture_snapshot(22, 4, 1)
	assert_true(_slots.write(1, snap1))
	assert_true(_slots.write(2, snap2))

	var taken := _slots.take(1)
	assert_eq(taken["error"], OK)
	assert_eq(taken["snapshot"], snap1)
	assert_false(FileAccess.file_exists(_slots.slot_path(1)))

	# Second take and read report missing; list shows slot 1 empty and slot 2 intact.
	assert_eq(_slots.take(1)["error"], ERR_FILE_NOT_FOUND)
	assert_eq(_slots.read(1)["error"], ERR_FILE_NOT_FOUND)
	var summaries := _slots.list()
	assert_true(summaries[0]["is_empty"])
	assert_eq(summaries[0]["error"], OK)
	assert_false(summaries[1]["is_empty"])
	assert_eq(summaries[1]["floor_index"], 4)
	assert_eq(_slots.read(2)["snapshot"], snap2)


func test_delete_is_idempotent_and_clears_slot() -> void:
	assert_true(_slots.delete(1))
	var snap := _capture_snapshot(55, 3)
	assert_true(_slots.write(1, snap))
	assert_true(_slots.delete(1))
	assert_false(FileAccess.file_exists(_slots.slot_path(1)))
	assert_true(_slots.delete(1))


func test_list_reports_floor_numbers_and_empty_slots() -> void:
	var missing_dir := _temp_dir.path_join("nested/saves")
	var fresh_slots := SaveSlots.new(missing_dir)
	var missing_list := fresh_slots.list()
	assert_eq(missing_list.size(), SaveSlots.SLOT_COUNT)
	assert_false(DirAccess.dir_exists_absolute(missing_dir))
	assert_true(fresh_slots.write(1, _capture_snapshot(10, 2)))
	assert_true(DirAccess.dir_exists_absolute(missing_dir))

	var empty_list := _slots.list()
	assert_eq(empty_list.size(), SaveSlots.SLOT_COUNT)
	for i in SaveSlots.SLOT_COUNT:
		assert_eq(empty_list[i]["index"], i + 1)
		assert_true(empty_list[i]["is_empty"])
		assert_eq(empty_list[i]["floor_index"], 0)
		assert_eq(empty_list[i]["saved_at"], 0)
		assert_eq(empty_list[i]["error"], OK)

	assert_true(_slots.write(1, _capture_snapshot(10, 3)))
	assert_true(_slots.write(3, _capture_snapshot(30, 9)))

	var listed := _slots.list()
	assert_false(listed[0]["is_empty"])
	assert_eq(listed[0]["floor_index"], 3)
	assert_gt(listed[0]["saved_at"], 0)
	assert_eq(listed[0]["error"], OK)

	assert_true(listed[1]["is_empty"])
	assert_eq(listed[1]["floor_index"], 0)
	assert_eq(listed[1]["error"], OK)

	assert_false(listed[2]["is_empty"])
	assert_eq(listed[2]["floor_index"], 9)
	assert_gt(listed[2]["saved_at"], 0)
	assert_eq(listed[2]["error"], OK)


func test_corrupt_empty_wrong_type_and_future_version_files_give_error_summaries() -> void:
	var valid_snap := _capture_snapshot(77, 6)
	assert_true(_slots.write(3, valid_snap))

	var bad_contents: Array[String] = [
		"",
		"   \n\t ",
		"{truncated json",
		"[]",
		"\"just a string\"",
		"123",
		"{}",
		JSON.stringify({"format_version": SaveSlots.FORMAT_VERSION + 1, "saved_at": 100, "floor_index": 2, "snapshot": {}}),
		JSON.stringify({"format_version": 0, "saved_at": 100, "floor_index": 2, "snapshot": {}}),
		JSON.stringify({"format_version": "1", "saved_at": 100, "floor_index": 2, "snapshot": {}}),
		JSON.stringify({"format_version": 1, "saved_at": -5, "floor_index": 2, "snapshot": {}}),
		JSON.stringify({"format_version": 1, "saved_at": 100, "floor_index": 0, "snapshot": {}}),
		JSON.stringify({"format_version": 1, "saved_at": 100, "floor_index": CombatConfig.BOSS_FLOOR + 1, "snapshot": {}}),
		JSON.stringify({"format_version": 1, "saved_at": 100, "floor_index": 2, "snapshot": []}),
		JSON.stringify({"format_version": 1, "saved_at": 100, "floor_index": 2}),
	]

	for raw: String in bad_contents:
		_write_raw(_slots.slot_path(1), raw)
		var listed := _slots.list()
		assert_true(listed[0]["is_empty"], "corrupt payload treated as empty: %s" % raw)
		assert_ne(listed[0]["error"], OK, "corrupt payload reports error: %s" % raw)
		assert_eq(listed[0]["floor_index"], 0)
		assert_eq(listed[0]["saved_at"], 0)
		# list and take must not silently overwrite or delete the broken file.
		assert_true(FileAccess.file_exists(_slots.slot_path(1)))
		assert_ne(_slots.read(1)["error"], OK)
		assert_ne(_slots.take(1)["error"], OK)
		assert_true(FileAccess.file_exists(_slots.slot_path(1)))
		# Other slots remain healthy.
		assert_false(listed[2]["is_empty"])
		assert_eq(listed[2]["floor_index"], 6)
		assert_eq(listed[2]["error"], OK)


func test_wrapper_with_bad_or_mismatched_snapshot_is_rejected_on_read_and_take() -> void:
	# Valid wrapper header with an invalid snapshot body: list reads wrapper metadata only,
	# while read and take validate the full snapshot and leave the file untouched.
	var wrapper_bad_snap := {
		"format_version": SaveSlots.FORMAT_VERSION,
		"saved_at": 1700000000,
		"floor_index": 4,
		"snapshot": {"format_version": 999},
	}
	_write_raw(_slots.slot_path(1), JSON.stringify(wrapper_bad_snap))
	var info := _slots.summary(1)
	assert_false(info["is_empty"])
	assert_eq(info["floor_index"], 4)
	assert_eq(info["error"], OK)
	assert_eq(_slots.read(1)["error"], ERR_INVALID_DATA)
	assert_eq(_slots.take(1)["error"], ERR_INVALID_DATA)
	assert_true(FileAccess.file_exists(_slots.slot_path(1)))

	# Mismatched floor_index between wrapper and snapshot is rejected on read/take.
	var snap_floor_2 := _capture_snapshot(12, 2)
	var wrapper_mismatch := {
		"format_version": SaveSlots.FORMAT_VERSION,
		"saved_at": 1700000000,
		"floor_index": 5,
		"snapshot": snap_floor_2,
	}
	_write_raw(_slots.slot_path(2), JSON.stringify(wrapper_mismatch))
	assert_eq(_slots.read(2)["error"], ERR_INVALID_DATA)
	assert_eq(_slots.take(2)["error"], ERR_INVALID_DATA)
	assert_true(FileAccess.file_exists(_slots.slot_path(2)))


func test_failed_writes_leave_previous_file_intact() -> void:
	var original := _capture_snapshot(42, 3, 1)
	var replacement := _capture_snapshot(99, 8, 2)
	assert_true(_slots.write(1, original))

	# 1. Invalid snapshot fails before touching disk.
	assert_false(_slots.write(1, {"bad": true}))
	assert_eq(_slots.read(1)["snapshot"], original)

	# 2. Blocking the temp path (making slot_1.json.tmp a directory) causes write to fail
	#    while keeping the existing slot_1.json intact on every platform.
	var tmp_blocker := _slots.slot_path(1) + ".tmp"
	assert_eq(DirAccess.make_dir_recursive_absolute(tmp_blocker), OK)
	assert_false(_slots.write(1, replacement))
	assert_eq(_slots.read(1)["error"], OK)
	assert_eq(_slots.read(1)["snapshot"], original)
	DirAccess.remove_absolute(tmp_blocker)

	# 3. Unwritable base directory (parent is a regular file) fails cleanly.
	var file_blocker := _temp_dir.path_join("not_a_dir")
	_write_raw(file_blocker, "blocker")
	var unwritable := SaveSlots.new(file_blocker.path_join("saves"))
	assert_false(unwritable.write(1, replacement))
	assert_eq(unwritable.read(1)["error"], ERR_FILE_NOT_FOUND)
	assert_true(unwritable.summary(1)["is_empty"])

	# 4. Empty base_dir fails cleanly.
	var empty_path := SaveSlots.new("")
	assert_false(empty_path.write(1, replacement))
	assert_eq(empty_path.read(1)["error"], ERR_INVALID_PARAMETER)


func test_win_streak_tracks_independently_per_slot_and_survives_clearing_save() -> void:
	var missing_dir := _temp_dir.path_join("nested/streak_only")
	var fresh := SaveSlots.new(missing_dir)
	assert_eq(fresh.win_streak(1), 0)
	assert_false(DirAccess.dir_exists_absolute(missing_dir))
	assert_eq(SaveSlots.new().progress_path(2), "user://saves/slot_2_progress.json")

	for bad_index: int in [-1, 0, 4]:
		assert_eq(_slots.progress_path(bad_index), "")
		assert_eq(_slots.win_streak(bad_index), 0)
		assert_false(_slots.record_win(bad_index, EndingRules.Kind.CALL_OF_AID))
		assert_false(_slots.record_loss(bad_index))

	# Call of Aid and Shepherd victories add 1 to that slot only; Antichrist is ignored.
	assert_true(_slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_true(_slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_false(_slots.record_win(1, EndingRules.Kind.ANTICHRIST))
	assert_true(_slots.record_win(3, EndingRules.Kind.SHEPHERD))
	assert_eq(_slots.win_streak(1), 2)
	assert_eq(_slots.win_streak(2), 0)
	assert_eq(_slots.win_streak(3), 1)
	assert_false(FileAccess.file_exists(_slots.progress_path(1) + ".tmp"))

	# Writing, taking, and deleting run saves never clear or change the streak.
	var snap := _capture_snapshot(42, 4, 1)
	assert_true(_slots.write(1, snap))
	assert_eq(_slots.summary(1)["win_streak"], 2)
	assert_true(_slots.delete(1))
	assert_true(_slots.summary(1)["is_empty"])
	assert_eq(_slots.summary(1)["win_streak"], 2)
	assert_eq(_slots.win_streak(1), 2)

	assert_true(_slots.write(1, snap))
	assert_eq(_slots.take(1)["error"], OK)
	assert_eq(_slots.win_streak(1), 2)

	# Slot 1's Shepherd win stored a shield (#129), so the first loss only consumes it.
	assert_true(_slots.record_loss(1))
	assert_eq(_slots.win_streak(1), 2)
	# The next loss resets only that slot's streak to 0.
	assert_true(_slots.record_loss(1))
	assert_eq(_slots.win_streak(1), 0)
	assert_eq(_slots.win_streak(3), 1)


func test_corrupt_and_failed_progress_writes_fail_safely() -> void:
	assert_true(_slots.record_win(2, EndingRules.Kind.CALL_OF_AID))
	assert_true(_slots.record_win(3, EndingRules.Kind.SHEPHERD))

	var bad_contents: Array[String] = [
		"",
		"{broken",
		"[]",
		"{}",
		JSON.stringify({"format_version": SaveSlots.PROGRESS_FORMAT_VERSION + 1, "win_streak": 3}),
		JSON.stringify({"format_version": 1, "win_streak": -1}),
		JSON.stringify({"format_version": 1, "win_streak": "2"}),
	]
	for raw: String in bad_contents:
		_write_raw(_slots.progress_path(1), raw)
		assert_eq(_slots.win_streak(1), 0)
		assert_true(FileAccess.file_exists(_slots.progress_path(1)))
		assert_eq(_slots.win_streak(2), 1)
		assert_eq(_slots.win_streak(3), 1)

	# Blocked temp file leaves previous streak intact.
	var tmp_blocker := _slots.progress_path(2) + ".tmp"
	assert_eq(DirAccess.make_dir_recursive_absolute(tmp_blocker), OK)
	assert_false(_slots.record_win(2, EndingRules.Kind.CALL_OF_AID))
	assert_false(_slots.record_loss(2))
	assert_eq(_slots.win_streak(2), 1)
	DirAccess.remove_absolute(tmp_blocker)

	# Empty base_dir fails cleanly.
	var empty_path := SaveSlots.new("")
	assert_eq(empty_path.win_streak(1), 0)
	assert_false(empty_path.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_false(empty_path.record_loss(1))


func test_discovery_and_streak_updates_preserve_each_other() -> void:
	_write_raw(_slots.progress_path(1), JSON.stringify({"format_version": 1, "win_streak": 5}))
	assert_eq(_slots.discovered_upgrades(1), [])
	assert_true(_slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_true(_slots.record_purchase(1, [&"keen_edge", &"keen_edge"]))
	assert_eq(_slots.win_streak(1), 6)
	assert_true(_slots.has_shield(1))
	assert_true(_slots.record_loss(1))
	assert_true(_slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_eq(_slots.discovered_upgrades(1), ["keen_edge"])


func test_shepherd_stores_one_shield_and_extra_wins_add_streak() -> void:
	assert_false(_slots.has_shield(1))
	assert_true(_slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_eq(_slots.win_streak(1), 1)
	assert_true(_slots.has_shield(1), "first Shepherd ending stores a shield")

	# Shield already stored: +2 total, still only one shield.
	assert_true(_slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_eq(_slots.win_streak(1), 3)
	assert_true(_slots.has_shield(1))

	# Call of Aid adds 1 and keeps the stored shield without granting another.
	assert_true(_slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_eq(_slots.win_streak(1), 4)
	assert_true(_slots.has_shield(1))
	assert_true(_slots.record_win(2, EndingRules.Kind.CALL_OF_AID))
	assert_false(_slots.has_shield(2), "Call of Aid never grants a shield")
	assert_false(_slots.has_shield(3))

	# Only one shield exists, so one death consumes it and the next one breaks the streak.
	assert_true(_slots.record_loss(1))
	assert_eq(_slots.win_streak(1), 4, "the shield keeps the streak")
	assert_false(_slots.has_shield(1), "the shield is consumed")
	assert_true(_slots.record_loss(1))
	assert_eq(_slots.win_streak(1), 0)
	assert_false(_slots.has_shield(1))
	assert_eq(_slots.win_streak(2), 1)


func test_shield_is_not_retroactive_and_survives_run_save_changes() -> void:
	# A streak earned before any Shepherd ending has no shield, so death still breaks it.
	assert_true(_slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_true(_slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_true(_slots.record_loss(1))
	assert_eq(_slots.win_streak(1), 0)

	# After a shield is consumed, a new Shepherd ending stores a fresh one (+1, not +2).
	assert_true(_slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_true(_slots.record_loss(1))
	assert_true(_slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_eq(_slots.win_streak(1), 2)
	assert_true(_slots.has_shield(1))

	var snap := _capture_snapshot(42, 4, 1)
	assert_true(_slots.write(1, snap))
	assert_eq(_slots.take(1)["error"], OK)
	assert_true(_slots.write(1, snap))
	assert_true(_slots.delete(1))
	assert_true(_slots.has_shield(1), "deleting or taking a run save keeps the shield")
	assert_eq(_slots.win_streak(1), 2)


func test_progress_without_shield_field_stays_valid_and_bad_shield_is_rejected() -> void:
	# Progress files written before shields existed have no `streak_shield` key.
	_write_raw(_slots.progress_path(1), JSON.stringify({"format_version": 1, "win_streak": 5}))
	assert_eq(_slots.win_streak(1), 5)
	assert_false(_slots.has_shield(1))
	assert_true(_slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_eq(_slots.win_streak(1), 6)
	assert_true(_slots.has_shield(1))

	for bad: Variant in ["yes", 1, null]:
		_write_raw(_slots.progress_path(2), JSON.stringify(
			{"format_version": 1, "win_streak": 3, "streak_shield": bad}
		))
		assert_eq(_slots.win_streak(2), 0, "invalid shield value makes progress unreadable")
		assert_false(_slots.has_shield(2))

	var empty_path := SaveSlots.new("")
	assert_false(empty_path.has_shield(1))
	assert_false(_slots.has_shield(0))
	assert_false(_slots.has_shield(4))
