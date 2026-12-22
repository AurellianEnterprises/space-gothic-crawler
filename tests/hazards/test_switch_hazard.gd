extends GutTest

const STRIP: Array[Vector2i] = [Vector2i(3, 3), Vector2i(4, 3)]
const CONSOLE := Vector2i(2, 3)


func _machinery() -> SwitchHazard:
	return SwitchHazard.new(STRIP, CONSOLE)


func test_dormant_switch_hazard_never_turns_on() -> void:
	var machinery := _machinery()
	for _i in machinery.period() * 4:
		assert_eq(machinery.phase(), Hazard.Phase.OFF)
		assert_eq(machinery.next_phase(), Hazard.Phase.OFF)
		machinery.advance()
	assert_eq(machinery.tick(), 0)


func test_console_usable_when_standing_on_or_facing_it() -> void:
	var machinery := _machinery()
	assert_true(machinery.can_use(CONSOLE, Facing.Dir.NORTH))
	assert_true(machinery.can_use(CONSOLE + Vector2i.LEFT, Facing.Dir.EAST))
	assert_false(machinery.can_use(CONSOLE + Vector2i.LEFT, Facing.Dir.WEST))
	machinery.activate()
	assert_false(machinery.can_use(CONSOLE, Facing.Dir.NORTH))


func test_activation_starts_at_warn_then_cycles() -> void:
	var machinery := _machinery()
	assert_true(machinery.activate())
	assert_false(machinery.activate())
	assert_eq(machinery.phase(), Hazard.Phase.WARN)
	var seen_on := 0
	var seen_off := 0
	for _i in machinery.period() * 3:
		machinery.advance()
		if machinery.phase() == Hazard.Phase.ON:
			seen_on += 1
		elif machinery.phase() == Hazard.Phase.OFF:
			seen_off += 1
	assert_gt(seen_on, 0)
	assert_gt(seen_off, 0)


func test_active_switch_hazard_damages_knight_and_enemies() -> void:
	var player := PlayerState.new(STRIP[0])
	var demon := DamageableEntity.new(STRIP[1])
	var enemies: Array[DamageableEntity] = [demon]
	var field := HazardField.new()
	var machinery := _machinery()
	field.add(machinery)
	var hits := [0]
	var hit := func(_amount: int, _cell: Vector2i) -> void: hits[0] += 1
	var start_hp := demon.hp
	for _i in machinery.period():
		field.advance(player, enemies, hit)
	assert_eq(hits[0], 0, "dormant machinery never hurts the knight")
	assert_eq(demon.hp, start_hp)
	machinery.activate()
	while machinery.phase() != Hazard.Phase.ON:
		field.advance(player, enemies, hit)
	assert_gt(hits[0], 0)
	assert_lt(demon.hp, start_hp)


func test_restore_keeps_dormant_or_active_state_and_tick() -> void:
	var machinery := _machinery()
	machinery.activate()
	machinery.advance()
	var copy := _machinery()
	copy.restore(machinery.active, machinery.tick())
	assert_true(copy.active)
	assert_eq(copy.tick(), machinery.tick())
	assert_eq(copy.phase(), machinery.phase())
	var dormant := _machinery()
	dormant.restore(false, 0)
	assert_false(dormant.active)
	assert_eq(dormant.phase(), Hazard.Phase.OFF)


func test_placement_is_deterministic_and_gated_by_floor() -> void:
	var occupied: Array[Vector2i] = []
	var none: Array[Hazard] = []
	var early := FloorGenerator.generate(41, 3)
	assert_null(HazardPlacer.place_switch(early, 41, 3, occupied, none))
	var placed := 0
	for seed_value in [7, 41, 1234, 99991]:
		for floor_index in [4, 6, 9]:
			var data := FloorGenerator.generate(seed_value, floor_index)
			var first := HazardPlacer.place_switch(data, seed_value, floor_index, occupied, none)
			var again := HazardPlacer.place_switch(
				FloorGenerator.generate(seed_value, floor_index), seed_value, floor_index, occupied, none
			)
			if first == null:
				assert_null(again)
				continue
			placed += 1
			assert_eq(first.cells, again.cells)
			assert_eq(first.console, again.console)
			_assert_safe(data, first, floor_index)
	assert_gt(placed, 0, "some floors should get a switch hazard")


func _assert_safe(data: FloorData, machinery: SwitchHazard, floor_index: int) -> void:
	var forbidden: Array[Rect2i] = [data.altar_room, data.upgrade_table_room, data.currency_room]
	if floor_index == CombatConfig.BOSS_FLOOR:
		forbidden.append(BossSpawner.beacon_room(data))
	var all_cells: Array[Vector2i] = machinery.cells.duplicate()
	all_cells.append(machinery.console)
	for cell in all_cells:
		assert_ne(cell, data.start_cell)
		assert_ne(cell, data.elevator_cell)
		assert_eq(data.grid.get_cell(cell), GridMapData.Cell.FLOOR)
		for room in forbidden:
			assert_false(room.has_area() and room.has_point(cell), "%s in a reserved room" % cell)
	assert_false(machinery.active)
	# Machinery never changes walkability, so the elevator stays reachable from the start.
	assert_true(_reachable(data.grid, data.start_cell, data.elevator_cell))


func _reachable(grid: GridMapData, from: Vector2i, to: Vector2i) -> bool:
	var frontier: Array[Vector2i] = [from]
	var seen := {from: true}
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_front()
		if cell == to:
			return true
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := cell + step
			if seen.has(next):
				continue
			var kind := grid.get_cell(next)
			if grid.is_walkable(next) or kind == GridMapData.Cell.DOOR_CLOSED:
				seen[next] = true
				frontier.append(next)
	return false


func _scene(seed_value: int, depth: int) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	main._unregister_enemies()
	return main


## First seed from a fixed list whose floor gets a switch hazard.
func _scene_with_switch(depth: int) -> Node2D:
	for seed_value in [7, 41, 42, 1234, 99991]:
		var main := _scene(seed_value, depth)
		if main.switch_hazard() != null:
			return main
	return null


func test_console_interact_activates_and_snapshot_round_trips() -> void:
	var main := _scene_with_switch(6)
	assert_not_null(main, "a listed seed should place a switch hazard")
	if main == null:
		return
	var snap := RunSnapshot.capture(main)
	assert_eq(snap.switch_hazard, {"active": false, "tick": 0})
	var machinery: SwitchHazard = main.switch_hazard()
	main.player.cell = machinery.console
	assert_true(main.can_interact())
	assert_true(main._try_interact())
	assert_true(machinery.active)
	assert_false(main._can_use_console())
	main.turns.submit_action(TurnAction.wait())
	snap = RunSnapshot.capture(main)
	assert_true(snap.switch_hazard.active)
	assert_eq(snap.switch_hazard.tick, machinery.tick())
	var target := _scene(main.run_seed, 1)
	assert_eq(target.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	var restored: SwitchHazard = target.switch_hazard()
	assert_not_null(restored)
	assert_true(restored.active)
	assert_eq(restored.tick(), machinery.tick())
	assert_eq(restored.cells, machinery.cells)
	assert_eq(restored.console, machinery.console)
	assert_eq(RunSnapshot.capture(target), snap)
	var bad := snap.duplicate(true)
	bad.switch_hazard = {"active": false, "tick": 2}
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
	snap.erase("switch_hazard")
	assert_eq(target.resume_from(snap), OK)
	assert_null(target.switch_hazard(), "older saves restore with no switch hazard")
