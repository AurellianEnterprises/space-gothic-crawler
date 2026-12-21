extends GutTest

const MAIN_SCENE := "res://scenes/main.tscn"


func _scene(seed_value: int = 42, depth: int = 1) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	main._unregister_enemies()
	for enemy: DamageableEntity in main.enemies.duplicate():
		main._remove_enemy(enemy)
	return main


func _carve_rect(grid: GridMapData, origin: Vector2i, width: int, height: int) -> void:
	for dy in height:
		for dx in width:
			grid.set_cell(origin + Vector2i(dx, dy), GridMapData.Cell.FLOOR)


func _wake_marker_for(main: Node2D, enemy: DamageableEntity) -> WakeMarker:
	var view: Sprite2D = main._enemy_views[enemy]
	return view.get_node(^"WakeMarker") as WakeMarker


func test_marker_uses_bone_and_void_palette_and_stays_upright() -> void:
	assert_eq(WakeMarker.MARK_COLOR, Color("#d9cfc1"))
	assert_eq(WakeMarker.OUTLINE_COLOR, Color("#14151c"))
	var main := _scene()
	var base: Vector2i = main.player.cell
	_carve_rect(main.floor_data.grid, base, 5, 1)
	var demon := BasicDemon.new(base + Vector2i(3, 0), main.floor_data.grid, main.player)
	main.register_enemy(demon, DemonView.new())
	var marker := _wake_marker_for(main, demon)
	assert_false(marker.visible)

	main.turns.submit_action(TurnAction.wait())
	assert_true(demon.awake)
	assert_true(marker.visible)
	var view: Sprite2D = main._enemy_views[demon]
	assert_almost_eq(view.rotation + marker.rotation, 0.0, 0.001)


func test_marker_appears_on_sight_wake_and_disappears_next_turn() -> void:
	var main := _scene()
	var base: Vector2i = main.player.cell
	_carve_rect(main.floor_data.grid, base, 5, 1)

	# Test both BasicDemon and RangedUnit (which gained woke_up in #204).
	var demon := BasicDemon.new(base + Vector2i(3, 0), main.floor_data.grid, main.player)
	var ranged := RangedUnit.new(
		base + Vector2i(4, 0), main.floor_data.grid, main.player, main.telegraph_board
	)
	main.register_enemy(demon, DemonView.new())
	main.register_enemy(ranged, RangedView.new())
	var demon_marker := _wake_marker_for(main, demon)
	var ranged_marker := _wake_marker_for(main, ranged)
	assert_false(demon_marker.visible)
	assert_false(ranged_marker.visible)

	# Turn 1: both spot the knight and wake -> markers appear.
	main.turns.submit_action(TurnAction.wait())
	assert_true(demon.awake)
	assert_true(ranged.awake)
	assert_true(demon_marker.visible)
	assert_true(ranged_marker.visible)

	# Turn 2: markers disappear on the next turn.
	main.turns.submit_action(TurnAction.wait())
	assert_false(demon_marker.visible)
	assert_false(ranged_marker.visible)


func test_marker_appears_on_noise_wake_and_disappears_next_turn() -> void:
	var main := _scene()
	var base: Vector2i = main.player.cell
	# Place a wall between player and listeners so they cannot see the knight, only hear a shot.
	_carve_rect(main.floor_data.grid, base - Vector2i(1, 1), 6, 4)
	for dy in range(-1, 3):
		main.floor_data.grid.set_cell(base + Vector2i(1, dy), GridMapData.Cell.WALL)

	var ranged := RangedUnit.new(
		base + Vector2i(2, 0), main.floor_data.grid, main.player, main.telegraph_board
	)
	var elite := Elite.new(
		base + Vector2i(2, 1), main.floor_data.grid, main.player, main.telegraph_board
	)
	var swarm := SwarmUnit.new(base + Vector2i(2, 2), main.floor_data.grid, main.player)
	swarm.awake = false # Exercise the wake marker independently of spawn.
	main.register_enemy(ranged, RangedView.new())
	main.register_enemy(elite, DemonView.new())
	main.register_enemy(swarm, SwarmView.new())

	var ranged_marker := _wake_marker_for(main, ranged)
	var elite_marker := _wake_marker_for(main, elite)
	var swarm_marker := _wake_marker_for(main, swarm)
	assert_false(ranged_marker.visible)
	assert_false(elite_marker.visible)
	assert_false(swarm_marker.visible)

	# Turn 1: fire a ranged shot (emits noise before TurnManager resolves the turn).
	main.player.facing = Facing.Dir.WEST
	assert_true(main.attacks.try_ranged())
	assert_true(ranged.awake)
	assert_true(elite.awake)
	assert_true(swarm.awake)
	assert_true(ranged_marker.visible)
	assert_true(elite_marker.visible)
	assert_true(swarm_marker.visible)

	# Turn 2: markers disappear on the next turn.
	main.turns.submit_action(TurnAction.wait())
	assert_false(ranged_marker.visible)
	assert_false(elite_marker.visible)
	assert_false(swarm_marker.visible)


func test_marker_appears_on_ally_alert_and_disappears_next_turn() -> void:
	var main := _scene()
	var base: Vector2i = main.player.cell
	# L-shaped corridor:
	# Knight at base, spotter at base + (2, 0), ally at base + (2, 2).
	# Wall at base + (1, 1) and (0, 1) blocks direct LOS from knight to ally,
	# while spotter sees both knight and ally.
	_carve_rect(main.floor_data.grid, base, 4, 4)
	main.floor_data.grid.set_cell(base + Vector2i(0, 1), GridMapData.Cell.WALL)
	main.floor_data.grid.set_cell(base + Vector2i(1, 1), GridMapData.Cell.WALL)
	main.floor_data.grid.set_cell(base + Vector2i(1, 2), GridMapData.Cell.WALL)

	var spotter := BasicDemon.new(base + Vector2i(2, 0), main.floor_data.grid, main.player)
	var ally_demon := BasicDemon.new(base + Vector2i(2, 2), main.floor_data.grid, main.player)
	var ally_ranged := RangedUnit.new(
		base + Vector2i(2, 3), main.floor_data.grid, main.player, main.telegraph_board
	)
	assert_true(BasicDemon.has_line_of_sight(main.floor_data.grid, spotter.cell, main.player.cell))
	assert_false(BasicDemon.has_line_of_sight(main.floor_data.grid, ally_demon.cell, main.player.cell))
	assert_false(BasicDemon.has_line_of_sight(main.floor_data.grid, ally_ranged.cell, main.player.cell))
	assert_true(BasicDemon.has_line_of_sight(main.floor_data.grid, ally_demon.cell, spotter.cell))
	assert_true(BasicDemon.has_line_of_sight(main.floor_data.grid, ally_ranged.cell, spotter.cell))

	main.register_enemy(spotter, DemonView.new())
	main.register_enemy(ally_demon, DemonView.new())
	main.register_enemy(ally_ranged, RangedView.new())

	var ally_demon_marker := _wake_marker_for(main, ally_demon)
	var ally_ranged_marker := _wake_marker_for(main, ally_ranged)
	assert_false(ally_demon_marker.visible)
	assert_false(ally_ranged_marker.visible)

	# Turn 1: AggroSpread alerts both allies -> markers appear.
	main.turns.submit_action(TurnAction.wait())
	assert_true(ally_demon.awake)
	assert_true(ally_ranged.awake)
	assert_true(ally_demon_marker.visible)
	assert_true(ally_ranged_marker.visible)

	# Turn 2: markers disappear on the next turn.
	main.turns.submit_action(TurnAction.wait())
	assert_false(ally_demon_marker.visible)
	assert_false(ally_ranged_marker.visible)


func test_wake_marker_is_not_saved_on_reload() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = 42
	main.floor_index = 1
	viewport.add_child(main)
	# Place one of the floor's real demons on a walkable cell visible from the knight.
	var demon: DamageableEntity = main.enemies.filter(
		func(e: DamageableEntity) -> bool: return e is BasicDemon
	)[0]
	var room: Rect2i = main.floor_data.rooms[0]
	var spot: Vector2i = main.player.cell
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var candidate := Vector2i(x, y)
			if candidate != main.player.cell and main.floor_data.grid.is_walkable(candidate):
				if BasicDemon.has_line_of_sight(main.floor_data.grid, candidate, main.player.cell):
					spot = candidate
					break
		if spot != main.player.cell:
			break
	assert_ne(spot, main.player.cell)
	demon.cell = spot
	demon.awake = false
	main.turns.submit_action(TurnAction.wait())
	assert_true(demon.awake)
	assert_true(_wake_marker_for(main, demon).visible)

	var snap := RunSnapshot.capture(main)
	var restored: Node2D = load(MAIN_SCENE).instantiate()
	assert_eq(restored.resume_from(snap), OK)
	viewport.add_child(restored)
	var restored_awake: Array = restored.enemies.filter(
		func(e: DamageableEntity) -> bool: return e is BasicDemon and e.awake
	)
	assert_gt(restored_awake.size(), 0)
	for enemy: DamageableEntity in restored_awake:
		assert_false(_wake_marker_for(restored, enemy).visible)
	restored.free()


func test_warden_and_boss_show_marker_above_pips_for_one_turn() -> void:
	var main := _scene()
	var base: Vector2i = main.player.cell
	_carve_rect(main.floor_data.grid, base, 6, 3)
	var room := Rect2i(base, Vector2i(6, 3))
	var warden := Miniboss.new(
		base + Vector2i(3, 0), main.floor_data.grid, main.player, main.telegraph_board, room
	)
	var boss := FinalBoss.new(
		base + Vector2i(4, 1), main.floor_data.grid, main.player, main.telegraph_board, room,
		base + Vector2i(5, 2)
	)
	main.register_enemy(warden, MinibossView.new(), RewardConfig.Tier.MINIBOSS)
	main.register_enemy(boss, BossView.new(), RewardConfig.Tier.BOSS)
	var warden_marker := _wake_marker_for(main, warden)
	var boss_marker := _wake_marker_for(main, boss)
	assert_false(warden_marker.visible)
	assert_false(boss_marker.visible)

	main.turns.submit_action(TurnAction.wait())
	assert_true(warden.awake)
	assert_true(boss.awake)
	assert_true(warden_marker.visible)
	assert_true(boss_marker.visible)

	main.turns.submit_action(TurnAction.wait())
	assert_false(warden_marker.visible)
	assert_false(boss_marker.visible)
