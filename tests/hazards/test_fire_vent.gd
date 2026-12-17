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


func _vents(main: Node2D) -> Array[Hazard]:
	return main.hazard_field.hazards.filter(func(h: Hazard) -> bool: return h is FireVent)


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


func _descend(main: Node2D) -> void:
	main._unregister_enemies()
	main._descending = true
	main._on_turn_ended(main.turns.get_turn())


func test_vent_advances_only_after_last_action_point() -> void:
	var main := _scene()
	var vent := FireVent.new(main.player.cell)
	main.add_hazard(vent)
	main.turns.submit_action(TurnAction.turn())
	assert_eq(vent.tick(), 0)
	main.turns.submit_action(TurnAction.move())
	assert_eq(vent.tick(), 1)


func test_config_counts_per_floor() -> void:
	var expected := [0, 0, 1, 1, 1, 1, 2, 2, 2, 2]
	for floor_index in range(1, 11):
		assert_eq(HazardConfig.fire_vents_for_floor(floor_index), expected[floor_index - 1])
	assert_eq(HazardConfig.fire_vents_for_floor(0), 0)
	assert_eq(HazardConfig.fire_vents_for_floor(11), 0)


func test_offset_wraps_and_only_live_cell_is_dangerous() -> void:
	var field := HazardField.new()
	var vent := FireVent.new(Vector2i(3, 4), 6)
	field.add(vent)
	assert_eq(vent.cells, [Vector2i(3, 4)] as Array[Vector2i])
	assert_eq(vent.phase(), Hazard.Phase.WARN)
	assert_false(field.is_dangerous(Vector2i(3, 4)))
	vent.advance()
	assert_true(field.is_dangerous(Vector2i(3, 4)))
	assert_false(field.is_dangerous(Vector2i(4, 4)))
	vent.advance()
	assert_eq(vent.phase(), Hazard.Phase.OFF)
	assert_false(field.is_dangerous(Vector2i(3, 4)))


func test_view_and_damage_follow_turns_for_knight_and_enemy() -> void:
	var main := _scene()
	var view: HazardView = main.get_node("World/HazardView")
	var enemy: DamageableEntity = main.enemies.filter(main._is_normal)[0]
	var hp := enemy.hp
	var hearts: int = main.health.half_hearts
	main.add_hazard(FireVent.new(main.player.cell))
	main.add_hazard(FireVent.new(enemy.cell))
	assert_eq(view.get_child_count(), 2)
	assert_eq(view.get_child(0).position, WorldConfig.cell_center(main.player.cell))
	await get_tree().process_frame
	main.turns.submit_action(TurnAction.interact())
	for phase in ["off", "off", "warn", "on", "off"]:
		var texture: Texture2D = view.get_child(0).texture
		assert_true(texture.resource_path.ends_with("tile_fire_vent_%s_placeholder.svg" % phase))
		assert_eq(main.hazard_field.is_dangerous(main.player.cell), phase == "on")
		assert_eq(main.hazard_field.is_dangerous(enemy.cell), phase == "on")
		if phase == "on":
			hearts -= CombatConfig.HAZARD_DAMAGE_HALF_HEARTS
			hp -= CombatConfig.HAZARD_ENEMY_DAMAGE
		assert_eq(main.health.half_hearts, hearts)
		assert_eq(enemy.hp, hp)
		main.turns.submit_action(TurnAction.wait())

	# A lethal live vent kills the enemy and pays normal kill currency once.
	enemy.take_damage(enemy.hp - 1)
	main.add_hazard(FireVent.new(enemy.cell, 2))
	main.turns.submit_action(TurnAction.wait())
	assert_false(enemy.is_alive())
	assert_false(main.enemies.has(enemy))
	assert_eq(main.currency.total, RewardConfig.NORMAL_KILL_CURRENCY)

	main.restart()
	assert_eq(view.get_child_count(), 0)
	assert_true(main.hazard_field.hazards.is_empty())


func _trace() -> Array:
	var main := _scene()
	var vent := FireVent.new(main.player.cell, 1)
	main.add_hazard(vent)
	var trace := []
	for i in 8:
		main.turns.submit_action(TurnAction.wait())
		trace.append([main.player.cell, vent.phase(), main.health.half_hearts])
	return trace


func test_same_seed_and_actions_repeat() -> void:
	assert_eq(_trace(), _trace())


func test_vents_follow_placement_rules_across_seeds() -> void:
	for seed_value: int in SEEDS:
		for floor_index in range(1, 11):
			var data := FloorGenerator.generate(seed_value, floor_index)
			var before := data.to_ascii()
			var occupied := _occupied(data, seed_value, floor_index)
			var strips := HazardPlacer.place(data, seed_value, floor_index, occupied)
			var vents := HazardPlacer.place_fire_vents(data, seed_value, floor_index, occupied, strips)
			var label := "seed %d floor %d" % [seed_value, floor_index]
			assert_eq(vents.size(), HazardConfig.fire_vents_for_floor(floor_index), label)
			var strip_cells: Dictionary[Vector2i, bool] = {}
			for strip in strips:
				for cell in strip.cells:
					strip_cells[cell] = true
			var allowed := HazardPlacer.eligible_rooms(data, floor_index)
			var beacon := BossSpawner.beacon_room(data) if floor_index == CombatConfig.BOSS_FLOOR else Rect2i()
			var used: Dictionary[Vector2i, bool] = {}
			var ticks: Array[int] = []
			for vent in vents:
				assert_eq(vent.cells.size(), 1, label + " single cell")
				var cell := vent.cells[0]
				ticks.append(vent.tick())
				var room := _room_of(data, cell)
				assert_true(allowed.has(room), label + " allowed room")
				assert_ne(room, data.rooms.front(), label + " not start room")
				assert_ne(room, data.altar_room, label + " not altar room")
				assert_ne(room, data.upgrade_table_room, label + " not table room")
				if beacon.has_area():
					assert_ne(room, beacon, label + " not beacon room")
				assert_eq(data.grid.get_cell(cell), GridMapData.Cell.FLOOR, label + " not doorway or wall")
				assert_ne(cell, data.start_cell, label + " not start cell")
				assert_ne(cell, data.elevator_cell, label + " not elevator")
				assert_false(occupied.has(cell), label + " not on occupied cell")
				assert_false(strip_cells.has(cell), label + " does not overlap electric strip")
				assert_false(used.has(cell), label + " vents do not overlap")
				used[cell] = true
			for i in ticks.size():
				for j in range(i + 1, ticks.size()):
					assert_ne(ticks[i], ticks[j], label + " staggered phases")
			# Same seed repeats vent placement without altering terrain, spawns or electric strips.
			var replay := HazardPlacer.place_fire_vents(data, seed_value, floor_index, occupied, strips)
			assert_eq(replay.size(), vents.size(), label)
			for i in vents.size():
				assert_eq(replay[i].cells, vents[i].cells, label)
				assert_eq(replay[i].tick(), vents[i].tick(), label)
			assert_eq(data.to_ascii(), before, label)
			var strips_after := HazardPlacer.place(data, seed_value, floor_index, occupied)
			assert_eq(strips_after.size(), strips.size(), label)
			for i in strips.size():
				assert_eq(strips_after[i].cells, strips[i].cells, label)
				assert_eq(strips_after[i].tick(), strips[i].tick(), label)


func test_scene_places_vents_and_mid_floor_save_restores_vent_phases() -> void:
	var floor_one := _scene(42, 1, false)
	assert_eq(floor_one.fire_vent_count(), 0)
	_descend(floor_one)
	assert_eq(floor_one.floor_index, 2)
	assert_eq(floor_one.fire_vent_count(), 0)
	_descend(floor_one)
	assert_eq(floor_one.floor_index, 3)
	assert_eq(floor_one.fire_vent_count(), 1)

	var source := _scene(42, 7, false)
	assert_eq(source.fire_vent_count(), 2)
	var view: HazardView = source.get_node("World/HazardView")
	var vent_sprites := 0
	var electric_sprites := 0
	for child in view.get_children():
		var path: String = (child as Sprite2D).texture.resource_path
		if path.contains("tile_fire_vent_"):
			vent_sprites += 1
		elif path.contains("tile_electric_"):
			electric_sprites += 1
	assert_eq(vent_sprites, 2)
	assert_gt(electric_sprites, 0)

	for i in 3:
		source.turns.submit_action(TurnAction.wait())
	var snap := RunSnapshot.capture(source)
	assert_eq(snap.fire_vent_phases.size(), 2)
	var target := _scene(100, 1, false)
	assert_eq(target.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_eq(RunSnapshot.capture(target), snap)
	var before := _vents(source)
	var after := _vents(target)
	assert_eq(after.size(), before.size())
	for i in before.size():
		assert_eq(after[i].cells, before[i].cells)
		assert_eq(after[i].phase(), before[i].phase())
		assert_eq(after[i].tick(), before[i].tick())

	source.turns.submit_action(TurnAction.wait())
	target.turns.submit_action(TurnAction.wait())
	for i in before.size():
		assert_eq(after[i].tick(), before[i].tick())

	for bad_phases in [[0], [0, HazardConfig.fire_vent_period()], [-1, 0], [0, "1"], "bad"]:
		var bad := snap.duplicate(true)
		bad.fire_vent_phases = bad_phases
		assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)

	var legacy := snap.duplicate(true)
	legacy.erase("fire_vent_phases")
	assert_eq(RunSnapshot.validate(legacy), OK)

	var v1 := snap.duplicate(true)
	v1.format_version = 1
	for field in ["cell", "facing", "table_state", "miniboss_defeated", "enemies", "doors", "electric_phases"]:
		v1.erase(field)
	assert_eq(RunSnapshot.validate(v1), ERR_INVALID_DATA)
