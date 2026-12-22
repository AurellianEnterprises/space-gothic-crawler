extends GutTest

const TRACK: Array[Vector2i] = [Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3)]


func _blade(start: int = 0, direction: int = 1) -> MovingHazard:
	return MovingHazard.new(TRACK, start, direction)


func _no_hit() -> Callable:
	return func(_amount: int, _cell: Vector2i) -> void: pass


func test_moves_one_cell_per_turn_and_reverses_at_track_ends() -> void:
	var blade := _blade()
	var seen: Array[Vector2i] = [blade.cells[0]]
	for _i in 6:
		blade.advance()
		seen.append(blade.cells[0])
	assert_eq(seen, [TRACK[0], TRACK[1], TRACK[2], TRACK[1], TRACK[0], TRACK[1], TRACK[2]])
	assert_eq(blade.phase(), Hazard.Phase.ON, "the blade is always live")
	var short: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, 2)]
	var pair := MovingHazard.new(short, 1, 1)
	assert_eq(pair.next_cell(), short[0], "a blade at the end turns back")
	pair.advance()
	assert_eq(pair.cells[0], short[0])
	assert_eq(pair.direction, -1)


func test_next_cell_is_warned_one_turn_ahead() -> void:
	var blade := _blade(1, -1)
	assert_eq(blade.next_cell(), TRACK[0])
	var warned := blade.next_cell()
	blade.advance()
	assert_eq(blade.cells[0], warned)
	assert_eq(blade.next_cell(), TRACK[1])


func test_blade_moving_onto_units_damages_knight_and_enemies_once() -> void:
	var player := PlayerState.new(TRACK[1])
	var demon := DamageableEntity.new(TRACK[2])
	var enemies: Array[DamageableEntity] = [demon]
	var field := HazardField.new()
	field.add(_blade())
	var hits: Array[int] = []
	var hit := func(amount: int, _cell: Vector2i) -> void: hits.append(amount)
	var start_hp := demon.hp
	field.advance(player, enemies, hit)
	assert_eq(hits, [CombatConfig.HAZARD_DAMAGE_HALF_HEARTS], "blade moved onto the knight")
	assert_eq(demon.hp, start_hp, "the enemy is not on the blade yet")
	field.advance(player, enemies, hit)
	assert_eq(hits.size(), 1, "the blade left the knight")
	assert_eq(demon.hp, start_hp - CombatConfig.HAZARD_ENEMY_DAMAGE, "blade moved onto the enemy")


func test_units_can_walk_onto_the_blade_and_take_damage() -> void:
	var blade := _blade()
	var field := HazardField.new()
	field.add(blade)
	var grid := GridMapData.new(Vector2i(7, 7), GridMapData.Cell.FLOOR)
	grid.hazard_blocks_enemy = field.blocks_enemy
	for cell in TRACK:
		assert_true(grid.is_walkable(cell), "the track never blocks movement")
	# Knight steps onto the blade mid-turn: hit once, not again when the turn ends.
	var player := PlayerState.new(TRACK[0] + Vector2i.UP)
	var no_enemies: Array[DamageableEntity] = []
	var hits := [0]
	var hit := func(_amount: int, _cell: Vector2i) -> void: hits[0] += 1
	player.cell = TRACK[0]
	field.resolve_player_step(player, no_enemies, hit)
	assert_eq(hits[0], 1)
	field.resolve_player_step(player, no_enemies, hit)
	assert_eq(hits[0], 1, "standing still on the blade is not a second entry")
	field.advance(player, no_enemies, hit)
	assert_eq(hits[0], 1, "the blade moves off the knight")
	# An enemy that walked onto the blade's cell during its turn is cut before the blade moves.
	var demon := DamageableEntity.new(blade.cells[0])
	var enemies: Array[DamageableEntity] = [demon]
	var start_hp := demon.hp
	field.advance(PlayerState.new(Vector2i(6, 6)), enemies, _no_hit())
	assert_eq(demon.hp, start_hp - CombatConfig.HAZARD_ENEMY_DAMAGE)


func test_enemies_do_not_avoid_the_blade_but_still_avoid_other_hazards() -> void:
	var blade := _blade(1, 1)
	var field := HazardField.new()
	field.add(blade)
	assert_false(field.blocks_enemy(blade.cells[0]), "current cell is not enemy-blocked")
	assert_false(field.blocks_enemy(blade.next_cell()), "warned cell is not enemy-blocked")
	var spike_cell := Vector2i(5, 5)
	field.add(SpikeTrap.new(spike_cell))
	assert_true(field.blocks_enemy(spike_cell), "other hazards still block enemies")
	# A spike on the same cell as the blade still blocks.
	field.add(SpikeTrap.new(blade.cells[0]))
	assert_true(field.blocks_enemy(blade.cells[0]))


func test_awake_demon_paths_onto_the_blade_and_is_cut() -> void:
	var grid := GridMapData.new(Vector2i(7, 7), GridMapData.Cell.FLOOR)
	var field := HazardField.new()
	grid.hazard_blocks_enemy = field.blocks_enemy
	var player := PlayerState.new(Vector2i(1, 3))
	var blade_track: Array[Vector2i] = [Vector2i(2, 3), Vector2i(2, 4)]
	var blade := MovingHazard.new(blade_track, 0, 1)
	field.add(blade)
	var demon := BasicDemon.new(Vector2i(3, 3), grid, player)
	demon.awake = true
	var start_hp := demon.hp
	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(2, 3), "the demon takes the straight step onto the blade")
	var enemies: Array[DamageableEntity] = [demon]
	field.advance(player, enemies, _no_hit())
	assert_eq(demon.hp, start_hp - CombatConfig.HAZARD_ENEMY_DAMAGE)


func test_restore_keeps_position_and_direction() -> void:
	var blade := _blade()
	blade.advance()
	blade.advance()
	blade.advance()
	var copy := _blade()
	copy.restore(blade.index, blade.direction)
	assert_eq(copy.cells, blade.cells)
	assert_eq(copy.direction, blade.direction)
	for _i in 5:
		blade.advance()
		copy.advance()
		assert_eq(copy.cells, blade.cells)


func test_placement_is_deterministic_gated_by_floor_and_safe() -> void:
	var occupied: Array[Vector2i] = []
	var none: Array[Hazard] = []
	for floor_index in [1, 4]:
		var early := FloorGenerator.generate(41, floor_index)
		assert_null(HazardPlacer.place_sawblade(early, 41, floor_index, occupied, none))
	var placed := 0
	for seed_value in [7, 41, 1234, 99991]:
		for floor_index in [5, 7, 10]:
			var data := FloorGenerator.generate(seed_value, floor_index)
			var first := HazardPlacer.place_sawblade(data, seed_value, floor_index, occupied, none)
			var again := HazardPlacer.place_sawblade(
				FloorGenerator.generate(seed_value, floor_index), seed_value, floor_index, occupied, none
			)
			if first == null:
				assert_null(again)
				continue
			placed += 1
			assert_eq(first.track, again.track)
			assert_eq(first.cells, again.cells)
			assert_eq(first.direction, again.direction)
			_assert_safe(data, first, floor_index)
	assert_gt(placed, 0, "some floors should get a sawblade")


func _assert_safe(data: FloorData, blade: MovingHazard, floor_index: int) -> void:
	assert_between(blade.track.size(), HazardConfig.SAWBLADE_MIN_TRACK, HazardConfig.SAWBLADE_MAX_TRACK)
	var forbidden: Array[Rect2i] = [data.rooms[0], data.altar_room, data.upgrade_table_room, data.currency_room]
	if floor_index == CombatConfig.BOSS_FLOOR:
		forbidden.append(BossSpawner.beacon_room(data))
	var step := blade.track[1] - blade.track[0]
	assert_true(step in [Vector2i.RIGHT, Vector2i.DOWN], "track is a straight line")
	for i in blade.track.size():
		var cell := blade.track[i]
		assert_eq(cell, blade.track[0] + step * i)
		assert_ne(cell, data.start_cell)
		assert_ne(cell, data.elevator_cell)
		assert_eq(data.grid.get_cell(cell), GridMapData.Cell.FLOOR)
		for room in forbidden:
			assert_false(room.has_area() and room.has_point(cell), "%s in a reserved room" % cell)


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


func _scene_with_sawblade(depth: int) -> Node2D:
	for seed_value in [7, 41, 42, 1234, 99991]:
		var main := _scene(seed_value, depth)
		if main.sawblade() != null:
			return main
	return null


func test_snapshot_round_trip_keeps_position_and_direction() -> void:
	var main := _scene_with_sawblade(6)
	assert_not_null(main, "a listed seed should place a sawblade")
	if main == null:
		return
	var blade: MovingHazard = main.sawblade()
	main.turns.submit_action(TurnAction.wait())
	var snap := RunSnapshot.capture(main)
	assert_eq(snap.sawblade, {"index": blade.index, "direction": blade.direction})
	var target := _scene(main.run_seed, 1)
	assert_eq(target.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	var restored: MovingHazard = target.sawblade()
	assert_not_null(restored)
	if restored == null:
		return
	assert_eq(restored.track, blade.track)
	assert_eq(restored.cells, blade.cells)
	assert_eq(restored.direction, blade.direction)
	assert_eq(RunSnapshot.capture(target), snap)
	var bad := snap.duplicate(true)
	bad.sawblade = {"index": 0, "direction": 2}
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
	bad.sawblade = {"index": 99, "direction": 1}
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
	snap.erase("sawblade")
	assert_eq(target.resume_from(snap), OK)
	assert_null(target.sawblade(), "older saves restore with no sawblade")
