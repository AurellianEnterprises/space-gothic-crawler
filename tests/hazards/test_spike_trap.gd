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


func test_seeded_placement_and_exclusions() -> void:
	for seed_value: int in SEEDS:
		for depth in range(1, 11):
			var data := FloorGenerator.generate(seed_value, depth)
			var occupied := _occupied(data, seed_value, depth)
			var strips := HazardPlacer.place(data, seed_value, depth, occupied)
			var vents := HazardPlacer.place_fire_vents(data, seed_value, depth, occupied, strips)
			var breaches := HazardPlacer.place_breaches(data, seed_value, depth, occupied, strips, vents)
			var spikes := HazardPlacer.place_spikes(
				data, seed_value, depth, occupied, strips, vents, breaches
			)
			var again := HazardPlacer.place_spikes(
				data, seed_value, depth, occupied, strips, vents, breaches
			)
			assert_eq(spikes.size(), [0, 0, 1, 1, 1, 1, 1, 2, 2, 2, 2][depth])
			assert_eq(again.size(), spikes.size())
			var blocked := occupied.duplicate()
			blocked.append(data.start_cell)
			blocked.append(data.elevator_cell)
			for group in [strips, vents, breaches]:
				for hazard: Hazard in group:
					blocked.append_array(hazard.cells)
			for i in spikes.size():
				assert_eq(spikes[i].cells, again[i].cells)
				var cell := spikes[i].cells[0]
				assert_false(blocked.has(cell))
				blocked.append(cell)
				assert_eq(data.grid.get_cell(cell), GridMapData.Cell.FLOOR)
				assert_false(data.rooms[0].has_point(cell))
				assert_false(data.altar_room.has_point(cell))
				assert_false(data.upgrade_table_room.has_point(cell))
				if depth == 10:
					assert_false(BossSpawner.beacon_room(data).has_point(cell))


func test_damage_once_per_entry_including_occupant_swap() -> void:
	var field := HazardField.new()
	field.add(SpikeTrap.new(Vector2i.ZERO))
	var player := PlayerState.new(Vector2i.LEFT)
	var enemy := DamageableEntity.new(Vector2i.RIGHT, 20)
	var hits := []
	var hit := func(amount, cell): hits.append([amount, cell])
	field.advance(player, [enemy], hit)
	for visit in [1, 2]:
		player.cell = Vector2i.ZERO
		enemy.cell = Vector2i.RIGHT
		for turn in 5:
			field.advance(player, [enemy], hit)
			assert_true(field.is_dangerous(Vector2i.ZERO))
			assert_eq(hits.size(), visit)
			assert_eq(hits.back(), [CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, Vector2i.ZERO])
		player.cell = Vector2i.LEFT
		enemy.cell = Vector2i.ZERO
		for turn in 5:
			field.advance(player, [enemy], hit)
			assert_eq(enemy.hp, 20 - visit * CombatConfig.HAZARD_ENEMY_DAMAGE)


func test_empty_tile_rearms_and_stays_visible() -> void:
	var main := _scene()
	var start: Vector2i = main.player.cell
	main.add_hazard(SpikeTrap.new(start + Vector2i.RIGHT))
	var view: HazardView = main.get_node("World/HazardView")
	var hp: int = main.health.half_hearts
	for visit in [1, 2]:
		main.player.cell = start + Vector2i.RIGHT
		for turn in 2:
			main.turns.submit_action(TurnAction.wait())
			assert_eq(main.health.half_hearts, hp - visit * CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
			assert_eq(view.get_child(0).texture, HazardView.SPIKES)
		main.player.cell = start
		main.turns.submit_action(TurnAction.wait())


func test_restore_occupied_spike_and_legacy_floor() -> void:
	var source := _scene(42, 8, false)
	var snap := RunSnapshot.capture(source)
	assert_eq(snap.spike_cells.size(), 2)
	snap.cell = snap.spike_cells[0].duplicate()
	var target := _scene()
	assert_eq(target.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_eq(RunSnapshot.capture(target), snap)
	var hp: int = target.health.half_hearts
	target._unregister_enemies()
	target.turns.submit_action(TurnAction.wait())
	assert_eq(target.health.half_hearts, hp)
	snap.spike_cells[0] = [-1, -1]
	assert_eq(RunSnapshot.validate(snap), ERR_INVALID_DATA)
	snap.erase("spike_cells")
	assert_eq(target.resume_from(snap), OK)
	assert_true(RunSnapshot.capture(target).spike_cells.is_empty())


func test_knight_step_elsewhere_preserves_enemy_spike_damage_and_knight_reentry() -> void:
	var spike_cell := Vector2i(2, 0)
	var hits_without_step := []
	var hits_with_step := []

	# Baseline: enemy enters spike with no knight step before turn end.
	var field_a := HazardField.new()
	field_a.add(SpikeTrap.new(spike_cell))
	var player_a := PlayerState.new(Vector2i.ZERO)
	var enemy_a := DamageableEntity.new(spike_cell, 10)
	field_a.advance(player_a, [enemy_a], func(amount, cell): hits_without_step.append([amount, cell]))
	assert_eq(enemy_a.hp, 10 - CombatConfig.HAZARD_ENEMY_DAMAGE)
	assert_true(hits_without_step.is_empty())

	# With a knight step elsewhere between enemy placement (e.g. Shove) and turn end.
	var field_b := HazardField.new()
	field_b.add(SpikeTrap.new(spike_cell))
	var player_b := PlayerState.new(Vector2i.ZERO)
	var enemy_b := DamageableEntity.new(spike_cell, 10)
	var hit_b := func(amount, cell): hits_with_step.append([amount, cell])
	player_b.cell = Vector2i.LEFT
	field_b.resolve_player_step(player_b, [enemy_b], hit_b)
	assert_eq(enemy_b.hp, 10, "step elsewhere must not damage enemy early")
	field_b.advance(player_b, [enemy_b], hit_b)
	assert_eq(enemy_b.hp, enemy_a.hp, "enemy still takes spike damage at turn end")
	assert_true(hits_with_step.is_empty())

	# Remaining on the spike next turn still does not repeat damage even if knight steps elsewhere.
	player_b.cell = Vector2i.ZERO
	field_b.resolve_player_step(player_b, [enemy_b], hit_b)
	field_b.advance(player_b, [enemy_b], hit_b)
	assert_eq(enemy_b.hp, enemy_a.hp)

	# Knight steps onto spike (immediate hit), steps off (rearms), and steps back on (immediate hit).
	enemy_b.cell = Vector2i(5, 0)
	player_b.cell = spike_cell
	field_b.resolve_player_step(player_b, [enemy_b], hit_b)
	assert_eq(hits_with_step.size(), 1)
	player_b.cell = Vector2i(1, 0)
	field_b.resolve_player_step(player_b, [enemy_b], hit_b)
	assert_eq(hits_with_step.size(), 1)
	player_b.cell = spike_cell
	field_b.resolve_player_step(player_b, [enemy_b], hit_b)
	assert_eq(hits_with_step.size(), 2, "knight exit and re-entry triggers immediate damage")
	field_b.advance(player_b, [enemy_b], hit_b)
	assert_eq(hits_with_step.size(), 2, "turn end does not double-hit knight already hurt on step")
