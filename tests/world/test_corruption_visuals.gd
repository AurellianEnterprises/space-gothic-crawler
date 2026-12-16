extends GutTest

var _temp_dir: String
var _viewport: SubViewport


func before_each() -> void:
	_temp_dir = "user://".path_join("test_corruption_%d_%d" % [Time.get_ticks_usec(), get_instance_id()])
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


func _scene(seed_value: int = 42, depth: int = 1, difficulty: int = 0) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	main.streak_difficulty = difficulty
	_viewport.add_child(main)
	return main


func _descend(main: Node2D) -> void:
	main._unregister_enemies()
	main._descending = true
	main._on_turn_ended(main.turns.get_turn())


func _snapshot_cells(view: CorruptionView) -> Dictionary:
	var out := {}
	for cell in view.get_used_cells():
		out[cell] = view.stage_at(cell)
	return out


func test_art_asset_matches_tile_size_and_stage_count() -> void:
	var path := WorldConfig.CORRUPTION_TEXTURE
	assert_true(path.begins_with("res://assets/placeholder/"))
	assert_true(path.get_file().contains("placeholder"))
	assert_true(ResourceLoader.exists(path))
	var texture: Texture2D = load(path)
	assert_eq(
		texture.get_size(),
		Vector2(WorldConfig.TILE_SIZE * CorruptionView.STAGE_COUNT, WorldConfig.TILE_SIZE)
	)
	assert_eq(CorruptionView.STAGE_THRESHOLDS.size(), CombatConfig.MAX_STREAK_DIFFICULTY + 1)


func test_difficulty_zero_has_no_corruption_and_difficulty_seven_is_heavy() -> void:
	var intact := _scene(42, 1, 0)
	var intact_view: CorruptionView = intact.get_node("World/CorruptionView")
	assert_eq(intact_view.difficulty, 0)
	assert_eq(intact_view.corrupted_cell_count(), 0)
	assert_eq(intact_view.heavy_cell_count(), 0)
	assert_eq(intact_view.corruption_ratio(intact.floor_data.grid), 0.0)
	intact.free()

	var heavy := _scene(42, 1, CombatConfig.MAX_STREAK_DIFFICULTY)
	var heavy_view: CorruptionView = heavy.get_node("World/CorruptionView")
	var grid: GridMapData = heavy.floor_data.grid
	assert_eq(heavy_view.difficulty, CombatConfig.MAX_STREAK_DIFFICULTY)
	assert_eq(heavy_view.corruption_ratio(grid), 1.0)
	var wall_count := heavy_view.corrupted_cell_count()
	assert_gt(wall_count, 0)
	assert_gt(float(heavy_view.heavy_cell_count()) / float(wall_count), 0.7)

	# Corruption grows monotonically from 0 through 7 on the same grid.
	var prev_count := -1
	var prev_heavy := -1
	var prev_stages := {}
	for level in range(0, CombatConfig.MAX_STREAK_DIFFICULTY + 1):
		heavy_view.show_corruption(grid, level)
		var count := heavy_view.corrupted_cell_count()
		var heavies := heavy_view.heavy_cell_count()
		assert_gte(count, prev_count, "corrupted cells never shrink at difficulty %d" % level)
		assert_gte(heavies, prev_heavy, "heavy cells never shrink at difficulty %d" % level)
		if level > 0:
			assert_gt(count, prev_count, "difficulty %d adds more corruption" % level)
		for cell: Vector2i in prev_stages:
			assert_gte(heavy_view.stage_at(cell), prev_stages[cell])
		prev_count = count
		prev_heavy = heavies
		prev_stages = _snapshot_cells(heavy_view)

	# Values outside 0..7 clamp cleanly.
	heavy_view.show_corruption(grid, 12)
	assert_eq(heavy_view.difficulty, CombatConfig.MAX_STREAK_DIFFICULTY)
	assert_eq(_snapshot_cells(heavy_view), prev_stages)
	heavy_view.show_corruption(grid, -3)
	assert_eq(heavy_view.difficulty, 0)
	assert_eq(heavy_view.corrupted_cell_count(), 0)
	heavy.free()


func test_corruption_only_touches_walls_and_preserves_readability_and_sector_tints() -> void:
	var main := _scene(42, 8, CombatConfig.MAX_STREAK_DIFFICULTY)
	var world: Node2D = main.get_node("World")
	var floor_view: FloorView = main.get_node("World/FloorView")
	var corruption_view: CorruptionView = main.get_node("World/CorruptionView")
	var grid: GridMapData = main.floor_data.grid

	# Drawn above FloorView and strictly underneath landmarks, hazards, enemies and the knight.
	assert_gt(corruption_view.get_index(), floor_view.get_index())
	for name: String in ["Elevator", "Altar", "UpgradeTable", "HazardView", "TelegraphView", "Enemies", "Knight"]:
		assert_lt(corruption_view.get_index(), world.get_node(name).get_index(), name)

	# Sector tints and node modulates stay intact.
	var sector := SectorConfig.for_floor(8)
	assert_eq(floor_view.tile_tint(GridMapData.Cell.FLOOR), sector["floor_tint"])
	assert_eq(floor_view.tile_tint(GridMapData.Cell.WALL), sector["wall_tint"])
	assert_eq(corruption_view.modulate, Color.WHITE)

	# Every corrupted cell is strictly a wall, never walkable space, doors, hazards or actors.
	var used := corruption_view.get_used_cells()
	assert_gt(used.size(), 0)
	for cell in used:
		assert_eq(grid.get_cell(cell), GridMapData.Cell.WALL)
	assert_false(used.has(main.player.cell))
	assert_false(used.has(main.floor_data.elevator_cell))
	assert_false(used.has(main.floor_data.altar_room.get_center()))
	assert_false(used.has(main.floor_data.upgrade_table_room.get_center()))
	for enemy: DamageableEntity in main.enemies:
		assert_false(used.has(enemy.cell))
	for hazard: Hazard in main.hazard_field.hazards:
		for cell in hazard.cells:
			assert_false(used.has(cell))
	main.free()


func test_corruption_does_not_change_with_floor_number() -> void:
	# Difficulty 0 stays intact from floor 1 through floor 10.
	var zero := _scene(42, 1, 0)
	var zero_view: CorruptionView = zero.get_node("World/CorruptionView")
	for depth in range(1, 11):
		assert_eq(zero.floor_index, depth)
		assert_eq(zero_view.difficulty, 0)
		assert_eq(zero_view.corrupted_cell_count(), 0)
		if depth < 10:
			_descend(zero)
	zero.free()

	# Mid-difficulty keeps the same difficulty and steady wall coverage across all 10 sectors.
	var mid := _scene(42, 1, 4)
	var mid_view: CorruptionView = mid.get_node("World/CorruptionView")
	var expected_mid := CorruptionView.coverage_for_difficulty(4)
	for depth in range(1, 11):
		assert_eq(mid.floor_index, depth)
		assert_eq(mid_view.difficulty, 4)
		var ratio := mid_view.corruption_ratio(mid.floor_data.grid)
		assert_almost_eq(ratio, expected_mid, 0.12, "floor %d keeps mid-level coverage" % depth)
		if depth < 10:
			_descend(mid)
	mid.free()

	# Difficulty 7 stays heavily corrupted on every floor from 1 through 10.
	var full := _scene(42, 1, CombatConfig.MAX_STREAK_DIFFICULTY)
	var full_view: CorruptionView = full.get_node("World/CorruptionView")
	for depth in range(1, 11):
		assert_eq(full.floor_index, depth)
		assert_eq(full_view.difficulty, CombatConfig.MAX_STREAK_DIFFICULTY)
		assert_eq(full_view.corruption_ratio(full.floor_data.grid), 1.0)
		if depth < 10:
			_descend(full)
	full.free()


func test_challenge_run_uses_replayed_difficulty_and_keeps_it_across_floors_and_resume() -> void:
	var screen: SlotScreen = load("res://scenes/start.tscn").instantiate()
	screen.save_dir = _temp_dir
	_viewport.add_child(screen)

	# Build a streak of 5 on slot 1; slot 2 stays at streak 0.
	for i in 5:
		assert_true(screen.slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_eq(screen.slots.win_streak(1), 5)

	# Challenge run on slot 1 picks up difficulty 5 and draws matching corruption.
	screen.open_slot(1, true)
	var challenge_main: Node2D = screen.main
	var challenge_view: CorruptionView = challenge_main.get_node("World/CorruptionView")
	assert_eq(challenge_main.streak_difficulty, 5)
	assert_eq(challenge_view.difficulty, 5)
	var saved_cells := _snapshot_cells(challenge_view)
	assert_gt(saved_cells.size(), 0)
	assert_almost_eq(
		challenge_view.corruption_ratio(challenge_main.floor_data.grid),
		CorruptionView.coverage_for_difficulty(5),
		0.12
	)

	# Advance a turn so the challenge autosaves, exit, then break slot 1's normal streak to 0.
	challenge_main._unregister_enemies()
	challenge_main.turns.submit_action(TurnAction.wait())
	challenge_main.exit_requested.emit()
	assert_true(screen.slots.record_loss(1))
	assert_eq(screen.slots.win_streak(1), 0)

	# Resuming the challenge run still uses the difficulty it is replaying (5), not 0.
	screen.open_slot(1, true)
	var resumed_main: Node2D = screen.main
	var resumed_view: CorruptionView = resumed_main.get_node("World/CorruptionView")
	assert_eq(resumed_main.streak_difficulty, 5)
	assert_eq(resumed_view.difficulty, 5)
	assert_eq(_snapshot_cells(resumed_view), saved_cells)

	# Descending inside that challenge run keeps difficulty 5 corruption on floor 2.
	_descend(resumed_main)
	assert_eq(resumed_main.floor_index, 2)
	assert_eq(resumed_main.streak_difficulty, 5)
	assert_eq(resumed_view.difficulty, 5)
	assert_almost_eq(
		resumed_view.corruption_ratio(resumed_main.floor_data.grid),
		CorruptionView.coverage_for_difficulty(5),
		0.12
	)
	resumed_main.exit_requested.emit()

	# A challenge run on a fresh slot (streak 0) shows no corruption.
	screen.open_slot(2, true)
	var clean_view: CorruptionView = screen.main.get_node("World/CorruptionView")
	assert_eq(screen.main.streak_difficulty, 0)
	assert_eq(clean_view.difficulty, 0)
	assert_eq(clean_view.corrupted_cell_count(), 0)
	screen.main.exit_requested.emit()
	await wait_process_frames(2)
	screen.free()


func test_same_seed_and_difficulty_repeat_identically() -> void:
	var first := _scene(99, 3, 6)
	var second := _scene(99, 3, 6)
	var first_view: CorruptionView = first.get_node("World/CorruptionView")
	var second_view: CorruptionView = second.get_node("World/CorruptionView")
	assert_eq(_snapshot_cells(first_view), _snapshot_cells(second_view))
	first.free()
	second.free()
