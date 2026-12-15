extends GutTest

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_main(seed_value: int, depth: int) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func _electric(main: Node2D) -> Array[Hazard]:
	return main.hazard_field.hazards.filter(func(h: Hazard) -> bool: return h is ElectricFloor)


func _descend(main: Node2D) -> void:
	main._unregister_enemies()
	main._descending = true
	main._on_turn_ended(main.turns.get_turn())


func test_floor_with_hazards_shows_strips_and_count() -> void:
	var main := _spawn_main(42, 5)
	var strips := _electric(main)
	assert_eq(strips.size(), HazardConfig.hazards_for_floor(5))
	assert_eq(main.electric_floor_count(), strips.size())
	var cell_count := 0
	for strip in strips:
		cell_count += strip.cells.size()
	assert_gte(main.get_node("World/HazardView").get_child_count(), cell_count)
	var overlay: Label = main.get_node("Hud/DebugOverlay/Label")
	assert_string_ends_with(overlay.text, "hazards %d" % strips.size())
	# Same seed, rebuilt from scratch, gives the same strips.
	var terrain := FloorGenerator.generate(42, 5)
	var roster := EnemySpawner.initial_roster(terrain, 42, 5,
			PlayerState.new(terrain.start_cell), TelegraphBoard.new())
	var demo := DemonstrationDemon.place(terrain, 42, 5, roster)
	var expected := HazardPlacer.place(terrain, 42, 5, HazardPlacer.floor_start_occupied(roster, demo))
	assert_eq(expected.size(), strips.size())
	for i in strips.size():
		assert_eq(strips[i].cells, expected[i].cells)


func test_floor_one_is_clear_and_descending_replaces_strips() -> void:
	var main := _spawn_main(42, 1)
	assert_eq(main.electric_floor_count(), 0)
	_descend(main)
	assert_eq(main.floor_index, 2)
	assert_eq(main.electric_floor_count(), HazardConfig.hazards_for_floor(2))
	_descend(main)
	assert_eq(main.floor_index, 3)
	assert_eq(main.electric_floor_count(), HazardConfig.hazards_for_floor(3))
	for strip in _electric(main):
		for cell in strip.cells:
			assert_true(main.floor_data.grid.get_cell(cell) == GridMapData.Cell.FLOOR)


func test_restart_leaves_no_hazards_behind() -> void:
	var main := _spawn_main(42, 8)
	assert_eq(main.electric_floor_count(), 3)
	main.restart()
	assert_eq(main.floor_index, 1)
	assert_true(main.hazard_field.hazards.is_empty())


func test_mid_floor_save_restores_strip_phases() -> void:
	var source := _spawn_main(42, 5)
	for i in 3:
		source.turns.submit_action(TurnAction.wait())
	var snap := RunSnapshot.capture(source)
	assert_eq(snap.electric_phases.size(), 2)
	var target := _spawn_main(100, 1)
	assert_eq(target.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_eq(RunSnapshot.capture(target), snap)
	var before := _electric(source)
	var after := _electric(target)
	assert_eq(after.size(), before.size())
	for i in before.size():
		assert_eq(after[i].cells, before[i].cells)
		assert_eq(after[i].phase(), before[i].phase())
	# Both keep pulsing in step.
	source.turns.submit_action(TurnAction.wait())
	target.turns.submit_action(TurnAction.wait())
	for i in before.size():
		assert_eq(after[i].tick(), before[i].tick())

	var bad := snap.duplicate(true)
	bad.electric_phases = [0]
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
	bad.electric_phases = [0, HazardConfig.electric_period()]
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
	bad.electric_phases = [0, "1"]
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
	var legacy := snap.duplicate(true)
	legacy.erase("electric_phases")
	assert_eq(RunSnapshot.validate(legacy), OK)
	var v1 := snap.duplicate(true)
	v1.format_version = 1
	for field in ["cell", "facing", "table_state", "miniboss_defeated", "enemies", "doors"]:
		v1.erase(field)
	assert_eq(RunSnapshot.validate(v1), ERR_INVALID_DATA)
