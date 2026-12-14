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
