extends GutTest

const SEEDS := [1, 7, 42, 99, 321, 555, 1234, 98765]


func _scene(seed_value: int = 42, depth: int = 1, freeze_enemies: bool = true) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	if freeze_enemies:
		main._unregister_enemies()
	return main


func _occupied(data: FloorData, seed_value: int, floor_index: int) -> Array[Vector2i]:
	var roster := EnemySpawner.initial_roster(data, seed_value, floor_index,
			PlayerState.new(data.start_cell), TelegraphBoard.new())
	var demo := DemonstrationDemon.place(data, seed_value, floor_index, roster)
	return HazardPlacer.floor_start_occupied(roster, demo)


func _room_of(data: FloorData, cell: Vector2i) -> Rect2i:
	for room in data.rooms:
		if room.has_point(cell):
			return room
	return Rect2i()


func test_seeded_counts_and_exclusions() -> void:
	var counts := [0, 0, 0, 0, 1, 1, 1, 2, 2, 2]
	for seed_value: int in SEEDS:
		for depth in range(1, 11):
			var data := FloorGenerator.generate(seed_value, depth)
			var occupied := _occupied(data, seed_value, depth)
			var strips := HazardPlacer.place(data, seed_value, depth, occupied)
			var vents := HazardPlacer.place_fire_vents(data, seed_value, depth, occupied, strips)
			var breaches := HazardPlacer.place_breaches(data, seed_value, depth, occupied, strips, vents)
			var again := HazardPlacer.place_breaches(data, seed_value, depth, occupied, strips, vents)
			assert_eq(breaches.size(), counts[depth - 1])
			assert_eq(again.size(), breaches.size())
			var blocked := occupied.duplicate()
			blocked.append(data.start_cell)
			blocked.append(data.elevator_cell)
			for strip in strips:
				blocked.append_array(strip.cells)
			for vent in vents:
				blocked.append_array(vent.cells)
			for i in breaches.size():
				assert_eq(breaches[i].cells, again[i].cells)
				assert_eq(breaches[i].tick(), again[i].tick())
				assert_eq(breaches[i].cells.size(), 1)
				var cell := breaches[i].cells[0]
				assert_false(blocked.has(cell))
				assert_gt(cell.distance_squared_to(data.elevator_cell), 1)
				blocked.append(cell)
				assert_eq(data.grid.get_cell(cell), GridMapData.Cell.FLOOR)
				var room := _room_of(data, cell)
				assert_ne(room, data.rooms[0])
				assert_ne(room, data.altar_room)
				assert_ne(room, data.upgrade_table_room)
				if depth == 10:
					assert_ne(room, BossSpawner.beacon_room(data))


func test_sealed_warning_and_breached_tiles_and_pull() -> void:
	var main := _scene()
	var view: HazardView = main.get_node("World/HazardView")
	var target: Vector2i = main.player.cell + Vector2i.RIGHT
	var hp: int = main.health.half_hearts
	main.add_hazard(VacuumBreach.new(target))
	for phase in ["sealed", "sealed", "warning", "breached"]:
		var texture: Texture2D = view.get_child(0).texture
		assert_true(texture.resource_path.ends_with("tile_breach_%s_placeholder.svg" % phase))
		if phase != "breached":
			assert_ne(main.player.cell, target)
			assert_eq(main.health.half_hearts, hp)
			main.turns.submit_action(TurnAction.wait())
	assert_eq(main.player.cell, target)
	assert_eq(main.health.half_hearts, hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)


func test_occupant_blocks_pull_and_takes_one_hit() -> void:
	var player := PlayerState.new(Vector2i.ZERO)
	var enemy := DamageableEntity.new(Vector2i.RIGHT)
	var hp := enemy.hp
	var hits := []
	var hit := func(amount: int, cell: Vector2i): hits.append([amount, cell])
	var field := HazardField.new()
	field.add(VacuumBreach.new(player.cell, CombatConfig.HAZARD_OFF_TURNS))
	field.advance(player, [enemy], hit)
	assert_eq(hits, [[CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, Vector2i.ZERO]])
	assert_eq(enemy.cell, Vector2i.RIGHT)
	field.clear()
	field.add(VacuumBreach.new(enemy.cell, CombatConfig.HAZARD_OFF_TURNS))
	field.advance(player, [enemy], hit)
	assert_eq(player.cell, Vector2i.ZERO)
	assert_eq(hits.size(), 1)
	assert_eq(enemy.hp, hp - CombatConfig.HAZARD_ENEMY_DAMAGE)


func test_enemy_pulled_and_damaged_but_diagonal_player_stays() -> void:
	var player := PlayerState.new(Vector2i.ONE)
	var enemy := DamageableEntity.new(Vector2i.DOWN)
	var hp := enemy.hp
	var field := HazardField.new()
	field.add(VacuumBreach.new(Vector2i.ZERO, CombatConfig.HAZARD_OFF_TURNS))
	field.advance(player, [enemy], func(_amount, _cell): fail_test("diagonal hit"))
	assert_eq(player.cell, Vector2i.ONE)
	assert_eq(enemy.cell, Vector2i.ZERO)
	assert_eq(enemy.hp, hp - CombatConfig.HAZARD_ENEMY_DAMAGE)


func test_pull_clears_warning_at_old_origin() -> void:
	var player := PlayerState.new(Vector2i(4, 1))
	var grid := GridMapData.new(Vector2i(6, 6), GridMapData.Cell.FLOOR)
	var board := TelegraphBoard.new()
	var ranged := RangedUnit.new(Vector2i.ONE, grid, player, board)
	ranged.take_turn(1)
	assert_true(ranged.attack.is_active())
	var field := HazardField.new()
	field.add(VacuumBreach.new(Vector2i(1, 2), CombatConfig.HAZARD_OFF_TURNS))
	field.advance(player, [ranged], func(_amount, _cell): fail_test("distant hit"))
	assert_eq(ranged.cell, Vector2i(1, 2))
	assert_false(ranged.attack.is_active())
	assert_true(board.active_cells().is_empty())


func test_simultaneous_pull_preserves_distinct_cells() -> void:
	var player := PlayerState.new(Vector2i.LEFT)
	var enemy := DamageableEntity.new(Vector2i.DOWN)
	var field := HazardField.new()
	field.add(VacuumBreach.new(Vector2i.ZERO, CombatConfig.HAZARD_OFF_TURNS))
	var hits := []
	field.advance(player, [enemy], func(amount, _cell): hits.append(amount))
	assert_eq(player.cell, Vector2i.ZERO)
	assert_eq(enemy.cell, Vector2i.DOWN)
	assert_eq(hits, [CombatConfig.HAZARD_DAMAGE_HALF_HEARTS])


func test_restore_mid_cycle_and_accept_legacy_snapshot() -> void:
	var source := _scene(42, 8, false)
	source.turns.submit_action(TurnAction.wait())
	var snap := RunSnapshot.capture(source)
	assert_eq(snap.breach_phases.size(), 2)
	var target := _scene(100, 1, false)
	assert_eq(target.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_eq(RunSnapshot.capture(target), snap)
	snap.breach_phases = [0, HazardConfig.fire_vent_period()]
	assert_eq(RunSnapshot.validate(snap), ERR_INVALID_DATA)
	snap.erase("breach_phases")
	assert_eq(target.resume_from(snap), OK)
	assert_eq(RunSnapshot.capture(target).breach_phases.size(), 2)
