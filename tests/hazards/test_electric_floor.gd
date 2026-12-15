extends GutTest


func _scene() -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = 42
	viewport.add_child(main)
	# Keep the real roster and death signals but hold actors on the test cells.
	main._unregister_enemies()
	return main


func test_offset_wraps_and_only_live_cells_are_dangerous() -> void:
	var field := HazardField.new()
	var plate := ElectricFloor.new([Vector2i.ZERO, Vector2i.RIGHT], 6)
	field.add(plate)
	assert_eq(plate.phase(), Hazard.Phase.WARN)
	assert_false(field.is_dangerous(Vector2i.RIGHT))
	plate.advance()
	assert_true(field.is_dangerous(Vector2i.ZERO))
	assert_true(field.is_dangerous(Vector2i.RIGHT))
	assert_false(field.is_dangerous(Vector2i.UP))
	plate.advance()
	assert_eq(plate.phase(), Hazard.Phase.OFF)
	assert_false(field.is_dangerous(Vector2i.RIGHT))


func test_view_and_damage_follow_turns_only() -> void:
	var main := _scene()
	var view: HazardView = main.get_node("World/HazardView")
	var enemy: DamageableEntity = main.enemies[0]
	var hp := enemy.hp
	var hearts: int = main.health.half_hearts
	var plate := ElectricFloor.new([main.player.cell, enemy.cell])
	main.add_hazard(plate)
	assert_eq(view.get_child_count(), 2)
	assert_eq(view.get_child(0).position, WorldConfig.cell_center(main.player.cell))
	await get_tree().process_frame
	main.turns.submit_action(TurnAction.interact())
	for phase in ["off", "off", "warn", "on", "off"]:
		var texture: Texture2D = view.get_child(0).texture
		assert_true(texture.resource_path.ends_with("electric_%s_placeholder.svg" % phase))
		assert_eq(main.hazard_field.is_dangerous(enemy.cell), phase == "on")
		if phase == "on":
			hearts -= CombatConfig.HAZARD_DAMAGE_HALF_HEARTS
			hp -= CombatConfig.HAZARD_ENEMY_DAMAGE
		assert_eq(main.health.half_hearts, hearts)
		assert_eq(enemy.hp, hp)
		main.turns.submit_action(TurnAction.wait())
	main.restart()
	assert_eq(view.get_child_count(), 0)
	assert_true(main.hazard_field.hazards.is_empty())


func test_hazard_kill_pays_normal_reward_once() -> void:
	var main := _scene()
	var enemy: DamageableEntity = main.enemies.filter(main._is_normal)[0]
	enemy.take_damage(enemy.hp - 1)
	main.add_hazard(ElectricFloor.new([enemy.cell], 2))
	main.turns.submit_action(TurnAction.wait())
	assert_false(enemy.is_alive())
	assert_false(main.enemies.has(enemy))
	assert_eq(main.currency.total, RewardConfig.NORMAL_KILL_CURRENCY)


func _trace() -> Array:
	var main := _scene()
	var plate := ElectricFloor.new([main.player.cell], 1)
	main.add_hazard(plate)
	var trace := []
	for i in 8:
		main.turns.submit_action(TurnAction.wait())
		trace.append([main.player.cell, plate.phase(), main.health.half_hearts])
	return trace


func test_same_seed_and_actions_repeat() -> void:
	assert_eq(_trace(), _trace())
