extends GutTest

const SCREEN := Vector2i(1080, 1920)
const PNG_MAGIC := [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]

var _viewport: SubViewport
var _temp_dir: String


func before_each() -> void:
	_viewport = SubViewport.new()
	_viewport.size = SCREEN
	add_child_autofree(_viewport)
	_temp_dir = "user://".path_join(
		"test_share_card_%d_%d" % [Time.get_ticks_usec(), get_instance_id()]
	)


func after_each() -> void:
	var dir := DirAccess.open(_temp_dir)
	if dir != null:
		for file: String in dir.get_files():
			DirAccess.remove_absolute(_temp_dir.path_join(file))
		DirAccess.remove_absolute(_temp_dir)


func _spawn_main(seed_value: int = 42, depth: int = 1, difficulty: int = 0) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	main.streak_difficulty = difficulty
	_viewport.add_child(main)
	return main


func _click(control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		_viewport.push_input(event, true)


func _kill_boss(main: Node2D) -> void:
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy is FinalBoss:
			enemy.take_damage(enemy.hp)
			return
	fail_test("Missing final boss")


func _assert_valid_png(png: PackedByteArray) -> Image:
	assert_gt(png.size(), PNG_MAGIC.size())
	assert_eq(Array(png.slice(0, PNG_MAGIC.size())), PNG_MAGIC, "output must start with PNG magic bytes")
	var img := Image.new()
	assert_eq(img.load_png_from_buffer(png), OK, "PNG buffer must decode cleanly")
	assert_eq(img.get_size(), Vector2i(ShareCard.CARD_WIDTH, ShareCard.CARD_HEIGHT))
	return img


func _count_corruption_pixels(img: Image, min_y: int, max_y: int) -> int:
	# Sample a clear left strip inside the inner chamber (x = 44..68) that sits outside
	# the header/ledger plates and frame pillars so corruption pixels are directly measurable.
	var count := 0
	for y in range(min_y, max_y, 2):
		for x in range(44, 68, 2):
			var c := img.get_pixel(x, y)
			# Corruption flood colors (#30101e..#913355) are crimson-magenta (R > B > G),
			# distinct from slate/navy background (B > R) and gold accents (R > G > B).
			if c.r > c.b and c.b > c.g + 0.02 and c.r > 0.16:
				count += 1
	return count


func test_victory_screen_offers_share_button_and_exports_call_of_aid_png() -> void:
	var main := _spawn_main(7777, 10, 3)
	var exported: Array[Dictionary] = []
	main.share_exporter = func(png: PackedByteArray, filename: String, record: Dictionary) -> void:
		exported.append({"png": png, "filename": filename, "record": record})

	main.apply_hit_to_player(3, main.player.cell + Vector2i.UP)
	# Kill one regular enemy plus the Final Boss.
	for enemy: DamageableEntity in main.enemies.duplicate():
		if not (enemy is FinalBoss):
			enemy.take_damage(enemy.hp)
			break
	_kill_boss(main)
	for depth in [1, 3, 5, 10]:
		main.sanctification.plant(depth)
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main._try_interact())
	assert_true(main.is_run_won)

	var ending: EndingScreen = main.get_node("Hud/Ending")
	await wait_process_frames(2)
	var share_btn: TextureButton = ending.find_child("ShareButton", true, false)
	var restart_btn: TextureButton = ending.find_child("RestartButton", true, false)
	assert_not_null(share_btn)
	assert_true(share_btn.is_visible_in_tree())
	assert_ne(share_btn.texture_normal, null)
	assert_gte(share_btn.size.x, float(InputConfig.BUTTON_SIZE))
	assert_gte(share_btn.size.y, float(InputConfig.BUTTON_SIZE))
	assert_true(Rect2(Vector2.ZERO, Vector2(SCREEN)).encloses(share_btn.get_global_rect()))
	assert_false(share_btn.get_global_rect().intersects(restart_btn.get_global_rect()))

	watch_signals(main)
	_click(share_btn)
	assert_signal_emit_count(main, "share_card_exported", 1)
	assert_eq(exported.size(), 1)
	assert_eq(exported[0]["filename"], "debrief-seed-7777-d3-call-of-aid.png")
	var record: Dictionary = exported[0]["record"]
	assert_eq(record["seed"], 7777)
	assert_eq(record["difficulty"], 3)
	assert_eq(record["enemies_killed"], 2)
	assert_eq(record["floors_sanctified"], 4)
	assert_eq(record["damage_taken"], 3)
	assert_true(record["won"])
	assert_eq(record["ending"], EndingRules.Kind.CALL_OF_AID)
	_assert_valid_png(exported[0]["png"])


func test_shepherd_victory_uses_shepherd_outcome_and_distinct_frame() -> void:
	var main := _spawn_main(9001, 10, 5)
	var exported: Array[Dictionary] = []
	main.share_exporter = func(png: PackedByteArray, filename: String, record: Dictionary) -> void:
		exported.append({"png": png, "filename": filename, "record": record})

	_kill_boss(main)
	for depth in range(1, CombatConfig.BOSS_FLOOR + 1):
		main.sanctification.plant(depth)
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main._try_interact())
	await wait_process_frames(2)

	var ending: EndingScreen = main.get_node("Hud/Ending")
	_click(ending.find_child("ShareButton", true, false))
	assert_eq(exported.size(), 1)
	assert_eq(exported[0]["filename"], "debrief-seed-9001-d5-shepherd.png")
	var shepherd_record: Dictionary = exported[0]["record"]
	assert_eq(shepherd_record["ending"], EndingRules.Kind.SHEPHERD)
	assert_eq(ShareCard.outcome_label(shepherd_record), "SHEPHERD")

	var shepherd_img := _assert_valid_png(exported[0]["png"])
	var aid_record := shepherd_record.duplicate(true)
	aid_record["ending"] = EndingRules.Kind.CALL_OF_AID
	var aid_img := ShareCard.render_image(aid_record)
	# Frame border and corner cross pixels must visibly differ between Shepherd and Call of Aid.
	assert_ne(shepherd_img.get_pixel(16, 16), aid_img.get_pixel(16, 16))
	assert_ne(shepherd_img.get_pixel(52, 52), aid_img.get_pixel(52, 52))


func test_game_over_screen_offers_share_button_and_marks_death() -> void:
	var main := _spawn_main(31415, 1, 0)
	var exported: Array[Dictionary] = []
	main.share_exporter = func(png: PackedByteArray, filename: String, record: Dictionary) -> void:
		exported.append({"png": png, "filename": filename, "record": record})

	main.enemies[0].take_damage(main.enemies[0].hp)
	main.apply_hit_to_player(main.health.half_hearts, main.player.cell + Vector2i.UP)

	var game_over: GameOverScreen = main.get_node("Hud/GameOver")
	assert_true(game_over.visible)
	await wait_process_frames(2)
	var share_btn: TextureButton = game_over.find_child("ShareButton", true, false)
	var restart_btn: TextureButton = game_over.find_child("RestartButton", true, false)
	assert_not_null(share_btn)
	assert_true(share_btn.is_visible_in_tree())
	assert_ne(share_btn.texture_normal, null)
	assert_gte(share_btn.size.x, float(InputConfig.BUTTON_SIZE))
	assert_gte(share_btn.size.y, float(InputConfig.BUTTON_SIZE))
	assert_true(Rect2(Vector2.ZERO, Vector2(SCREEN)).encloses(share_btn.get_global_rect()))
	assert_false(share_btn.get_global_rect().intersects(restart_btn.get_global_rect()))

	_click(share_btn)
	assert_eq(exported.size(), 1)
	assert_eq(exported[0]["filename"], "debrief-seed-31415-d0-death.png")
	var record: Dictionary = exported[0]["record"]
	assert_eq(record["seed"], 31415)
	assert_eq(record["difficulty"], 0)
	assert_eq(record["enemies_killed"], 1)
	assert_eq(record["floors_sanctified"], 0)
	assert_eq(record["damage_taken"], CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS)
	assert_false(record["won"])
	assert_eq(record["ending"], ShareCard.OUTCOME_DEATH)
	assert_eq(ShareCard.describe_fields(record)["outcome"], "DEATH")
	assert_eq(ShareCard.describe_fields(record)["outcome_key"], "OUTCOME")
	_assert_valid_png(exported[0]["png"])


func test_rendered_png_reflects_every_debrief_field_and_is_deterministic() -> void:
	var base := {
		"seed": 123456,
		"difficulty": 2,
		"enemies_killed": 14,
		"floors_sanctified": 6,
		"sanctified_floors": [1, 2, 3, 4, 5, 6],
		"damage_taken": 5,
		"won": true,
		"ending": EndingRules.Kind.CALL_OF_AID,
	}
	var fields := ShareCard.describe_fields(base)
	assert_eq(fields["seed"], "123456")
	assert_eq(fields["difficulty"], "2/7")
	assert_eq(fields["enemies_killed"], "14")
	assert_eq(fields["floors_sanctified"], "6/10")
	assert_eq(fields["damage_taken"], "2.5")
	assert_eq(fields["outcome"], "CALL OF AID")

	var base_png := ShareCard.render_png(base)
	_assert_valid_png(base_png)
	assert_eq(ShareCard.render_png(base), base_png, "same record produces identical PNG bytes")

	var variants := [
		{"seed": 654321},
		{"difficulty": 6},
		{"enemies_killed": 29},
		{"floors_sanctified": 9, "sanctified_floors": [1, 2, 3, 4, 5, 6, 7, 8, 9]},
		{"damage_taken": 8},
		{"ending": EndingRules.Kind.SHEPHERD},
		{"won": false},
	]
	for patch: Dictionary in variants:
		var mutated := base.duplicate(true)
		mutated.merge(patch, true)
		var mutated_png := ShareCard.render_png(mutated)
		_assert_valid_png(mutated_png)
		assert_ne(mutated_png, base_png, "mutating %s must change rendered PNG pixels" % str(patch.keys()))


func test_corruption_rises_with_difficulty_from_zero_to_seven() -> void:
	var base := {
		"seed": 42,
		"enemies_killed": 5,
		"floors_sanctified": 3,
		"damage_taken": 2,
		"won": true,
		"ending": EndingRules.Kind.CALL_OF_AID,
	}
	var img_0 := ShareCard.render_image(base.merged({"difficulty": 0}, true))
	var img_3 := ShareCard.render_image(base.merged({"difficulty": 3}, true))
	var img_7 := ShareCard.render_image(base.merged({"difficulty": 7}, true))

	var low_0 := _count_corruption_pixels(img_0, 120, 920)
	var low_3 := _count_corruption_pixels(img_3, 120, 920)
	var low_7 := _count_corruption_pixels(img_7, 120, 920)
	assert_eq(low_0, 0, "difficulty 0 shows no corruption")
	assert_gt(low_3, 0, "difficulty 3 shows rising corruption")
	assert_gt(low_7, low_3, "difficulty 7 has more corruption than difficulty 3")
	assert_gt(_count_corruption_pixels(img_7, 140, 320), 0, "difficulty 7 corruption reaches near top")


func test_run_counters_save_restore_ignore_dusting_and_reset_on_restart() -> void:
	var source := _spawn_main(404, 1, 2)
	source.apply_hit_to_player(2, source.player.cell + Vector2i.UP)
	source.enemies[0].take_damage(source.enemies[0].hp)
	assert_eq(source.damage_taken, 2)
	assert_eq(source.enemies_killed, 1)

	# Sanctifying dusts normal enemies without firing `died`, so kills stay at 1.
	source.player.cell = source.floor_data.altar_room.get_center()
	assert_true(source._try_interact())
	assert_eq(source.enemies_killed, 1)

	var snap := RunSnapshot.capture(source)
	assert_eq(snap["damage_taken"], 2)
	assert_eq(snap["enemies_killed"], 1)
	source.free()

	var target := _spawn_main(1, 1, 0)
	assert_eq(RunSnapshot.restore(target, snap), OK)
	assert_eq(target.damage_taken, 2)
	assert_eq(target.enemies_killed, 1)

	# Legacy snapshots without counters remain valid and default both to 0.
	var legacy := snap.duplicate(true)
	legacy.erase("damage_taken")
	legacy.erase("enemies_killed")
	assert_eq(RunSnapshot.restore(target, legacy), OK)
	assert_eq(target.damage_taken, 0)
	assert_eq(target.enemies_killed, 0)

	# Negative counters are rejected.
	var bad := snap.duplicate(true)
	bad["enemies_killed"] = -1
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
	bad = snap.duplicate(true)
	bad["damage_taken"] = -2
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)

	# Restart zeroes both counters.
	target.damage_taken = 4
	target.enemies_killed = 9
	target.restart()
	assert_eq(target.damage_taken, 0)
	assert_eq(target.enemies_killed, 0)


func test_desktop_export_writes_valid_png_file() -> void:
	var record := {
		"seed": 88,
		"difficulty": 4,
		"enemies_killed": 7,
		"floors_sanctified": 5,
		"damage_taken": 1,
		"won": true,
		"ending": EndingRules.Kind.CALL_OF_AID,
	}
	var png := ShareCard.render_png(record)
	var filename := ShareCard.filename_for(record)
	var saved_path := ShareCard.export_png(png, filename, _temp_dir)
	assert_eq(saved_path, _temp_dir.path_join(filename))
	assert_true(FileAccess.file_exists(saved_path))
	assert_eq(FileAccess.get_file_as_bytes(saved_path), png)
