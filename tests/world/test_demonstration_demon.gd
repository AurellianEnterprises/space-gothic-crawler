extends GutTest


func _reachable(grid: GridMapData, start: Vector2i) -> Dictionary:
	var cells := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for neighbor in grid.get_walkable_neighbors(cell):
			if not cells.has(neighbor):
				cells[neighbor] = true
				queue.append(neighbor)
	return cells


func test_seeded_corner_preserves_every_other_cell() -> void:
	for run_seed in [0, 42, 73, 901]:
		for depth in range(1, 11):
			var main := load("res://scenes/main.tscn").instantiate() as Node2D
			main.run_seed = run_seed
			main.floor_index = depth
			add_child(main)
			var data: FloorData = main.floor_data
			var demo: DemonstrationDemon = main.demonstration
			assert_not_null(demo)
			var room := data.altar_room
			assert_true(demo.cell.x in [room.position.x, room.end.x - 1])
			assert_true(demo.cell.y in [room.position.y, room.end.y - 1])
			for enemy in main.enemies:
				assert_ne(enemy.cell, demo.cell)
			var replay := FloorGenerator.generate(run_seed, depth)
			var expected := _reachable(replay.grid, replay.start_cell)
			expected.erase(demo.cell)
			assert_eq(_reachable(data.grid, data.start_cell), expected)
			var again := DemonstrationDemon.place(replay, run_seed, depth, main.enemies)
			assert_eq(again.cell, demo.cell)
			main.free()


func test_occupied_corners_are_skipped_in_order() -> void:
	var enemies: Array[DamageableEntity] = []
	for i in 4:
		var data := FloorGenerator.generate(1, 1)
		var demo := DemonstrationDemon.place(data, 1, 1, enemies)
		for enemy in enemies:
			assert_ne(demo.cell, enemy.cell)
		if i == 0:
			assert_eq(demo.state, DemonstrationDemon.State.FEARFUL)
		enemies.append(DamageableEntity.new(demo.cell))
	assert_null(DemonstrationDemon.place(FloorGenerator.generate(1, 1), 1, 1, enemies))


func test_cage_blocks_steps_but_shots_cross_it() -> void:
	var grid := GridMapData.new(Vector2i(3, 1), GridMapData.Cell.FLOOR)
	grid.movement_blocker = Vector2i.RIGHT
	var player := PlayerState.new(Vector2i.ZERO)
	player.facing = Facing.Dir.EAST
	var turns := TurnManager.new()
	assert_false(PlayerMovement.new(grid, player, turns).try_move(Facing.Dir.EAST))
	assert_eq(turns.get_turn(), 0)
	var demon := BasicDemon.new(Vector2i(2, 0), grid, player)
	demon.awake = true
	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(2, 0))
	var attacks := PlayerAttacks.new(grid, player, turns)
	attacks.add_target(demon)
	assert_true(attacks.try_melee())
	assert_eq(demon.hp, demon.max_hp)
	assert_true(attacks.try_ranged())
	assert_lt(demon.hp, demon.max_hp)
	var board := TelegraphBoard.new()
	var ranged := RangedUnit.new(Vector2i(2, 0), grid, player, board)
	ranged.take_turn(1)
	assert_has(board.active_cells(), player.cell)


func _spawn_main(seed_value: int, depth: int) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main := load("res://scenes/main.tscn").instantiate() as Node2D
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func test_blood_pile_tracks_fearful_state_dusting_and_reload() -> void:
	# Floor 4 has ordinary enemies, an elite, and a miniboss.
	var main := _spawn_main(42, 4)
	var view: DemonstrationDemonView = main.get_node("World/DemonstrationDemon")
	var pile: Sprite2D = view.blood_pile
	assert_not_null(pile)
	assert_true(pile.show_behind_parent, "blood pile draws under the cage")
	assert_eq(pile.texture, DemonstrationDemonView.BLOOD_PILE)
	assert_eq(main.demonstration.state, DemonstrationDemon.State.MENACING)
	assert_false(pile.visible, "no blood pile while ordinary enemies and elite are alive")

	# Defeat all ordinary enemies but keep the elite alive -> still menacing, no blood pile.
	var elite: Elite
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy is Elite:
			elite = enemy
		elif main._is_normal(enemy):
			enemy.take_damage(enemy.hp)
	assert_not_null(elite)
	assert_true(elite.is_alive())
	assert_eq(main.demonstration.state, DemonstrationDemon.State.MENACING)
	assert_false(pile.visible, "no blood pile while an elite is still alive")

	# Defeat the elite while the miniboss remains pending -> fearful and blood pile appears.
	elite.take_damage(elite.hp)
	assert_false(main.is_miniboss_defeated)
	assert_not_null(main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN))
	assert_eq(main.demonstration.state, DemonstrationDemon.State.FEARFUL)
	assert_true(view.visible)
	assert_true(pile.visible, "blood pile is visible under the cage when fearful")

	# Mid-floor save and reload of the cleared floor restores the blood pile with no extra save field.
	var snap := RunSnapshot.capture(main)
	var reloaded := _spawn_main(1, 1)
	assert_eq(reloaded.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	var reloaded_view: DemonstrationDemonView = reloaded.get_node("World/DemonstrationDemon")
	assert_eq(reloaded.demonstration.state, DemonstrationDemon.State.FEARFUL)
	assert_true(reloaded_view.visible)
	assert_true(reloaded_view.blood_pile.visible, "reloaded cleared floor shows the blood pile")

	# Planting the cross turns the caged demon to dust and removes the blood pile.
	main.player.cell = main.floor_data.altar_room.get_center()
	assert_true(main._try_plant_cross())
	assert_eq(main.demonstration.state, DemonstrationDemon.State.DUST)
	assert_false(view.visible)
	assert_false(pile.visible, "blood pile disappears after the demon turns to dust")

