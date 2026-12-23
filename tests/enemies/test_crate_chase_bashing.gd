extends GutTest
## Chasing melee enemies bash a crate between them and the knight (#272).

const ENEMY_CELL := Vector2i(2, 5)
const CRATE_CELL := Vector2i(3, 5)
# Off the enemy's row so no straight-line lane, jump or swing reaches the knight.
const KNIGHT_CELL := Vector2i(6, 6)
const ROOM := Rect2i(0, 0, 11, 11)

var grid: GridMapData
var player: PlayerState
var board: TelegraphBoard


func before_each() -> void:
	grid = GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	player = PlayerState.new(KNIGHT_CELL)
	board = TelegraphBoard.new()


func _place(cell: Vector2i, kind: GridMapData.Cover) -> void:
	grid.set_cell(cell, GridMapData.Cell.WALL)
	grid.cover[cell] = kind


func _demon(at: Vector2i = ENEMY_CELL) -> BasicDemon:
	var demon := BasicDemon.new(at, grid, player)
	demon.awake = true
	return demon


func _elite() -> Elite:
	var elite := Elite.new(ENEMY_CELL, grid, player, board)
	elite.awake = true
	return elite


## Every eligible chasing melee enemy, awake at ENEMY_CELL, with the half-points one bash deals.
func _eligible_enemies() -> Array:
	var swarm := SwarmUnit.new(ENEMY_CELL, grid, player)
	var crawler := RushCrawler.new(ENEMY_CELL, grid, player, board)
	crawler.awake = true
	var swipe := SlowSwipe.new(ENEMY_CELL, grid, player)
	swipe.awake = true
	swipe.facing = Facing.Dir.EAST
	var carrier := Carrier.new(ENEMY_CELL, grid, player, board)
	carrier.awake = true
	var warden := Miniboss.new(ENEMY_CELL, grid, player, board, ROOM)
	warden.awake = true
	var boss := FinalBoss.new(ENEMY_CELL, grid, player, board, ROOM, Vector2i(9, 9))
	boss.awake = true
	return [
		[_demon(), 3], [swarm, 3], [crawler, 3], [swipe, 3],
		[carrier, 6], [_elite(), 6], [warden, 6], [boss, 6],
	]


func test_each_eligible_enemy_bashes_instead_of_moving() -> void:
	for row: Array in _eligible_enemies():
		grid.cover.clear()
		grid.crate_hp.clear()
		grid.broken_crates.clear()
		_place(CRATE_CELL, GridMapData.Cover.CRATE)
		var enemy: DamageableEntity = row[0]
		var expected: int = row[1]
		var label: String = enemy.get_script().get_global_name()
		enemy.take_turn(1)
		assert_eq(enemy.cell, ENEMY_CELL, "%s spends its turn bashing" % label)
		assert_eq(grid.get_crate_hp(CRATE_CELL), CombatConfig.crate_max_half_points() - expected,
			"%s deals its attack damage x 1.5" % label)
		assert_eq(enemy.get("facing"), Facing.Dir.EAST, "%s faces the crate" % label)


func test_one_half_heart_enemy_breaks_crate_in_six_bashes_then_walks_through() -> void:
	_place(CRATE_CELL, GridMapData.Cover.CRATE)
	var demon := _demon()
	var broken: Array[Vector2i] = []
	grid.crate_broken.connect(func(cell: Vector2i) -> void: broken.append(cell))
	for i in 5:
		demon.take_turn(i)
	assert_eq(grid.get_crate_hp(CRATE_CELL), 1)
	assert_eq(broken.size(), 0)
	demon.take_turn(5)
	assert_eq(broken, [CRATE_CELL] as Array[Vector2i])
	assert_eq(grid.get_cell(CRATE_CELL), GridMapData.Cell.FLOOR)
	assert_eq(demon.cell, ENEMY_CELL, "the breaking bash spends the turn")
	demon.take_turn(6)
	assert_eq(demon.cell, CRATE_CELL, "then it chases through the broken crate")


func test_elite_breaks_crate_in_three_bashes() -> void:
	_place(CRATE_CELL, GridMapData.Cover.CRATE)
	var elite := _elite()
	elite.take_turn(1)
	elite.take_turn(2)
	assert_eq(grid.get_crate_hp(CRATE_CELL), 4)
	elite.take_turn(3)
	assert_eq(grid.get_cell(CRATE_CELL), GridMapData.Cell.FLOOR)
	assert_eq(elite.cell, ENEMY_CELL)
	elite.take_turn(4)
	assert_eq(elite.cell, CRATE_CELL)


func test_sleeping_enemy_does_not_bash() -> void:
	_place(CRATE_CELL, GridMapData.Cover.CRATE)
	var demon := BasicDemon.new(ENEMY_CELL, grid, player)
	demon.take_turn(1)
	assert_false(demon.awake)
	assert_eq(grid.get_crate_hp(CRATE_CELL), CombatConfig.crate_max_half_points())


func test_patrolling_or_investigating_elite_does_not_bash() -> void:
	_place(CRATE_CELL, GridMapData.Cover.CRATE)
	var patroller := _elite()
	patroller.patrolling = true
	patroller.investigate_cell = ENEMY_CELL
	patroller.take_turn(1)
	assert_eq(grid.get_crate_hp(CRATE_CELL), CombatConfig.crate_max_half_points())

	var investigator := _elite()
	investigator.investigating = true
	investigator.investigate_cell = Vector2i(6, 5)
	investigator.take_turn(1)
	assert_eq(grid.get_crate_hp(CRATE_CELL), CombatConfig.crate_max_half_points())
	assert_ne(investigator.cell, ENEMY_CELL, "it walks around the crate instead")


func test_pillar_is_never_bashed() -> void:
	_place(CRATE_CELL, GridMapData.Cover.PILLAR)
	var demon := _demon()
	demon.take_turn(1)
	assert_true(grid.cover.has(CRATE_CELL))
	assert_eq(grid.get_cell(CRATE_CELL), GridMapData.Cell.WALL)
	assert_ne(demon.cell, ENEMY_CELL, "it paths around the pillar")


func test_crate_off_the_line_to_the_knight_is_not_bashed() -> void:
	var beside := ENEMY_CELL + Vector2i.UP
	_place(beside, GridMapData.Cover.CRATE)
	var demon := _demon()
	demon.take_turn(1)
	assert_eq(grid.get_crate_hp(beside), CombatConfig.crate_max_half_points())
	assert_ne(demon.cell, ENEMY_CELL, "it steps toward the knight as usual")


func test_crate_toward_follows_the_longer_axis_and_diagonals_only_when_boxed_in() -> void:
	_place(CRATE_CELL, GridMapData.Cover.CRATE)
	assert_eq(CrateBashing.crate_toward(grid, ENEMY_CELL, Vector2i(6, 5)), CRATE_CELL)
	assert_eq(CrateBashing.crate_toward(grid, ENEMY_CELL, Vector2i(5, 7)), CRATE_CELL)
	# Longer axis is vertical: the crate east is not on the line.
	assert_eq(CrateBashing.crate_toward(grid, ENEMY_CELL, Vector2i(3, 8)), ENEMY_CELL)
	# Knight behind the enemy: never.
	assert_eq(CrateBashing.crate_toward(grid, ENEMY_CELL, Vector2i(0, 5)), ENEMY_CELL)
	# Exact diagonal with the other side open: step around, don't bash.
	assert_eq(CrateBashing.crate_toward(grid, ENEMY_CELL, Vector2i(4, 7)), ENEMY_CELL)
	# Exact diagonal with the other side walled: bash.
	grid.set_cell(ENEMY_CELL + Vector2i.DOWN, GridMapData.Cell.WALL)
	assert_eq(CrateBashing.crate_toward(grid, ENEMY_CELL, Vector2i(4, 7)), CRATE_CELL)


func test_same_bashes_give_same_crate_state() -> void:
	var runs: Array = []
	for attempt in 2:
		before_each()
		_place(CRATE_CELL, GridMapData.Cover.CRATE)
		var demon := _demon()
		for i in 4:
			demon.take_turn(i)
		runs.append([grid.get_crate_hp(CRATE_CELL), demon.cell])
	assert_eq(runs[0], runs[1])


func _find_crate(drop: CrateDrops.Drop) -> Dictionary:
	for depth in range(3, CombatConfig.BOSS_FLOOR):
		for seed_value in range(1, 200):
			var data := FloorGenerator.generate(seed_value, depth)
			var crates: Array[Vector2i] = []
			for cell: Vector2i in data.grid.cover:
				if data.grid.cover[cell] == GridMapData.Cover.CRATE:
					crates.append(cell)
			crates.sort()
			for cell in crates:
				if CrateDrops.roll(seed_value, depth, cell) == drop:
					return {"seed": seed_value, "depth": depth, "cell": cell}
	return {}


func test_crate_broken_by_bashing_drops_its_normal_reward() -> void:
	for drop: CrateDrops.Drop in [CrateDrops.Drop.POTION, CrateDrops.Drop.CURRENCY]:
		var found := _find_crate(drop)
		assert_false(found.is_empty(), "found floor with crate drop %d" % drop)
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1080, 1920)
		add_child_autofree(viewport)
		var main: Node2D = load("res://scenes/main.tscn").instantiate()
		main.run_seed = found["seed"]
		main.floor_index = found["depth"]
		viewport.add_child(main)
		var crate: Vector2i = found["cell"]
		var floor_grid: GridMapData = main.floor_data.grid
		var from := Vector2i(-1, -1)
		var step := Vector2i.ZERO
		for dir: Facing.Dir in Facing.Dir.values():
			step = Facing.offset(dir)
			if floor_grid.is_walkable(crate - step):
				from = crate - step
				break
		assert_ne(from, Vector2i(-1, -1), "crate has an open side")
		# A lone demon on the real floor; only its positions matter for the bash.
		var target := PlayerState.new(crate + step * 3)
		var demon := BasicDemon.new(from, floor_grid, target)
		demon.awake = true
		floor_grid.crate_hp[crate] = 3
		var potions_before: int = main.potions.size()
		var currency_before: int = main.currency.total
		demon.take_turn(1)
		assert_eq(floor_grid.get_cell(crate), GridMapData.Cell.FLOOR)
		if drop == CrateDrops.Drop.POTION:
			assert_eq(main.potions.size() - potions_before, 1)
			assert_eq(main.potions[-1].cell, crate)
			assert_eq(main.currency.total, currency_before)
		else:
			assert_eq(main.potions.size(), potions_before)
			assert_eq(main.currency.total - currency_before, RewardConfig.CRATE_KILL_CURRENCY)


func test_non_breaking_bash_plays_crate_hit_not_enemy_hit() -> void:
	var found := _find_crate(CrateDrops.Drop.NONE)
	assert_false(found.is_empty())
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = found["seed"]
	main.floor_index = found["depth"]
	viewport.add_child(main)
	var crate: Vector2i = found["cell"]
	var floor_grid: GridMapData = main.floor_data.grid
	var from := Vector2i(-1, -1)
	var step := Vector2i.ZERO
	for dir: Facing.Dir in Facing.Dir.values():
		step = Facing.offset(dir)
		if floor_grid.is_walkable(crate - step):
			from = crate - step
			break
	assert_ne(from, Vector2i(-1, -1), "crate has an open side")
	var target := PlayerState.new(crate + step * 3)
	var demon := BasicDemon.new(from, floor_grid, target)
	demon.awake = true
	main.sound.clear_history()
	demon.take_turn(1)
	assert_eq(floor_grid.get_crate_hp(crate), CombatConfig.crate_max_half_points() - 3)
	assert_eq(main.sound.last_played.count(&"crate_hit"), 1)
	assert_eq(main.sound.last_played.count(&"enemy_hit"), 0)
	assert_eq(main.sound.last_played.count(&"crate_break"), 0)
