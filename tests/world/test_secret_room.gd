extends GutTest


func test_health_and_slot_at_entry() -> void:
	assert_eq(MinibossSpawner.secret_room_chance(2, 8, false), 1.0)
	assert_eq(MinibossSpawner.secret_room_chance(4, 8, false), 0.4)
	assert_eq(MinibossSpawner.secret_room_chance(5, 8, false), 0.1)
	assert_eq(MinibossSpawner.secret_room_chance(1, 8, true), 0.1)


func test_private_roll_uses_only_remaining_dead_ends() -> void:
	var both := false
	for level in [1, 2, 3, 7, 10]:
		for s in range(32):
			var baseline := FloorGenerator.generate(s, level, true, 1.0)
			var data := FloorGenerator.generate(s, level, true, 1.0, true, 1.0)
			assert_eq(data.to_ascii(), baseline.to_ascii())
			assert_eq(data.currency_room, baseline.currency_room)
			var options := FloorGenerator.eligible_currency_rooms(baseline)
			options.erase(baseline.currency_room)
			assert_eq(data.secret_room.has_area(), level >= 3 and not options.is_empty())
			if data.secret_room.has_area():
				assert_has(options, data.secret_room)
				both = both or data.currency_room.has_area()
			var a := FloorGenerator.generate(s, level, true, 1.0, true, 0.4)
			var b := FloorGenerator.generate(s, level, true, 1.0, true, 0.4)
			assert_eq(a.secret_door, b.secret_door)
	assert_true(both)


func _guard(main: Node2D) -> Miniboss:
	for enemy in main.enemies:
		if enemy is Miniboss and enemy.guards_secret:
			return enemy
	return null


func test_door_guard_and_loot_round_trip() -> void:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(main)
	var legacy := RunSnapshot.capture(main)
	assert_false(legacy.has("secret_room"))
	main.health.half_hearts = 1
	main.floor_index = 7
	for s in range(1, 100):
		if FloorGenerator.generate(s, 7, true, 1.0, true, 1.0).secret_room.has_area():
			main.run_seed = s
			break
	main._enter_floor()
	var data: FloorData = main.floor_data
	var marker: Sprite2D = main.get_node("World/FloorView/SecretDoor")
	assert_true(marker.visible, "marker is visible while the secret guard is pending")
	assert_null(_guard(main), "secret guard stays unspawned until the knight steps inside")
	var enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.SECRET)
	assert_not_null(enc)
	main._begin_miniboss_encounter(enc, false)
	var guard := _guard(main)
	assert_not_null(guard)
	if guard == null:
		return
	assert_true(marker.visible)
	assert_eq(marker.position, WorldConfig.cell_center(data.secret_door))
	assert_eq(marker.texture, load("res://assets/placeholder/secret_door_placeholder.svg"))
	assert_ne(marker.texture, load(WorldConfig.CURRENCY_ICON_TEXTURE))
	guard.take_damage(1)
	var live := RunSnapshot.capture(main)
	var invalid := live.duplicate(true)
	invalid.chests.append(TreasureChest.new(data.secret_chest).to_dict())
	assert_ne(RunSnapshot.restore(main, invalid), OK)
	assert_eq(RunSnapshot.restore(main, JSON.parse_string(JSON.stringify(live))), OK)
	assert_eq(main.floor_data.secret_room, data.secret_room)
	assert_true(marker.visible)
	guard = _guard(main)
	assert_eq(guard.hp, CombatConfig.MINIBOSS_HP - 1)
	var before_chests: int = main.chests.size()
	var before_potions: int = main.potions.size()
	assert_true(main.chests.all(func(c): return c.cell != data.secret_chest))
	assert_true(main.potions.all(func(p): return p.cell != data.secret_potion))
	guard.take_damage(99)
	assert_false(marker.visible)
	assert_false(main.is_miniboss_defeated)
	assert_false(main.currency_reward_granted)
	assert_eq(main.chests.size(), before_chests + 1)
	assert_eq(main.potions.size(), before_potions + 1)
	assert_eq(RunSnapshot.restore(main, RunSnapshot.capture(main)), OK)
	assert_null(_guard(main))
	var reachable: Array[Vector2i] = [data.secret_door]
	var index := 0
	while index < reachable.size():
		for neighbor in data.grid.get_walkable_neighbors(reachable[index]):
			if data.secret_room.has_point(neighbor) and neighbor not in reachable:
				reachable.append(neighbor)
		index += 1
	for tile in [data.secret_chest, data.secret_potion]:
		assert_has(reachable, tile)
		assert_true(main.floor_data.grid.is_walkable(tile))
	main.player.cell = data.secret_chest
	assert_true(main.chests.back().can_open(main.player.cell, main.player.facing))
	main.player.cell = data.secret_potion
	assert_true(main._try_pickup_potion())
	assert_eq(RunSnapshot.restore(main, legacy), OK)
	assert_false(main.floor_data.secret_room.has_area())
