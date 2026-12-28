extends GutTest
## Scene tests for HealthPips over the Warden, the final boss, and normal enemies.

var viewport: SubViewport
var main: Node2D


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _load_main(floor_index: int) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.floor_index = floor_index
	viewport.add_child(main)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _view_for(enemy: DamageableEntity) -> Sprite2D:
	return main.get_node("World/Enemies").get_child(main.enemies.find(enemy))


func _pips_for(enemy: DamageableEntity) -> HealthPips:
	return _view_for(enemy).get_node_or_null(^"HealthPips") as HealthPips


func _warden() -> Miniboss:
	for enemy: DamageableEntity in main.enemies:
		if enemy is Miniboss and not enemy.is_optional():
			return enemy as Miniboss
	var enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if enc != null and enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(enc, false)
		return enc.enemy
	return null


func _boss() -> FinalBoss:
	for enemy: DamageableEntity in main.enemies:
		if enemy is FinalBoss:
			return enemy as FinalBoss
	return null


func test_normal_enemies_have_no_health_pips() -> void:
	# Floors 1..4 spawn BasicDemon, SwarmUnit, RangedUnit and RushCrawler.
	var checked_normal := 0
	for floor_index in [1, 2, 3, 4]:
		_load_main(floor_index)
		for enemy: DamageableEntity in main.enemies:
			var pips := _pips_for(enemy)
			if enemy is Miniboss or enemy is FinalBoss:
				assert_not_null(pips, "floor %d multi-hit enemy should have pips" % floor_index)
			else:
				assert_null(pips, "floor %d normal enemy should have no pips" % floor_index)
				checked_normal += 1
	assert_gt(checked_normal, 0)


func test_warden_pips_reveal_on_sight_drop_on_hits_and_vanish_on_death() -> void:
	_load_main(1)
	var warden := _warden()
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy != warden:
			enemy.take_damage(99)
	var pips := _pips_for(warden)
	assert_not_null(pips)
	assert_eq(pips.total_pips, 3)
	assert_eq(pips.filled_pips, 3)
	assert_false(
		BasicDemon.has_line_of_sight(main.floor_data.grid, warden.cell, main.player.cell),
		"seed 42 floor 1 starts without line of sight to the Warden"
	)
	assert_false(pips.visible, "hidden before the knight sees or damages the Warden")

	# Face off in the Warden's room and wait a turn so it sees the knight and wakes.
	var room: Rect2i = main.floor_data.upgrade_table_room
	warden.cell = room.position
	warden.facing = Facing.Dir.EAST
	main.player.cell = warden.cell + Vector2i.DOWN
	main.player.facing = Facing.Dir.NORTH
	_key(KEY_SPACE)
	assert_true(warden.awake)
	assert_true(pips.visible)
	assert_almost_eq(pips.global_rotation, 0.0, 0.001, "pips stay upright when Warden turns")

	# One ranged shot (1 dmg -> 11 HP) keeps 3 pips; four shots total (8 HP) drops to 2.
	assert_true(main.attacks.try_ranged_at(warden.cell))
	assert_eq(warden.hp, 11)
	assert_eq(pips.filled_pips, 3)
	warden.take_damage(3)
	assert_eq(warden.hp, 8)
	assert_eq(pips.filled_pips, 2)

	# One melee hit (4 dmg -> 4 HP) drops to 1; second melee kills it and removes view + pips.
	_key(KEY_J)
	assert_eq(warden.hp, 4)
	assert_eq(pips.filled_pips, 1)
	_key(KEY_J)
	assert_false(warden.is_alive())
	assert_false(is_instance_valid(pips), "pips vanish when Warden dies")


func test_boss_pips_update_when_buying_melee_upgrade_and_drop_to_death() -> void:
	_load_main(CombatConfig.BOSS_FLOOR)
	var warden := _warden()
	var boss := _boss()
	assert_not_null(boss)
	var pips := _pips_for(boss)
	assert_not_null(pips)
	assert_eq(pips.total_pips, 6)
	assert_eq(pips.filled_pips, 6)

	# Kill the Warden to unlock the floor-10 upgrade table, then buy Keen Edge (+1 melee).
	warden.take_damage(99)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.OPEN)
	assert_true(main.upgrade_table.add(&"keen_edge"))
	assert_true(main.upgrade_table.confirm(main.currency))
	assert_eq(main.upgrades.melee_damage(), 5)
	assert_eq(pips.total_pips, 5, "buying Keen Edge recomputes boss total pips")
	assert_eq(pips.filled_pips, 5)

	# Second Keen Edge level (+2 total -> melee 6): 24 / 6 = 4 pips.
	var second_keen: Array[StringName] = [&"keen_edge"]
	main.upgrades.apply_purchase(second_keen)
	assert_eq(main.upgrades.melee_damage(), 6)
	assert_eq(pips.total_pips, 4)
	assert_eq(pips.filled_pips, 4)

	# Damaging the unseen boss immediately reveals its pips and drops them on boundaries.
	boss.take_damage(1) # 23 HP -> ceil(23 / 6) = 4
	assert_true(pips.visible)
	assert_eq(pips.filled_pips, 4)
	boss.take_damage(5) # 18 HP -> ceil(18 / 6) = 3
	assert_eq(pips.filled_pips, 3)
	boss.take_damage(18) # 0 HP -> dead
	assert_false(boss.is_alive())
	assert_false(is_instance_valid(pips))


func test_snapshot_restore_preserves_boss_pip_count_and_visibility() -> void:
	_load_main(CombatConfig.BOSS_FLOOR)
	var boss := _boss()
	var keen: Array[StringName] = [&"keen_edge"]
	main.upgrades.apply_purchase(keen) # melee = 5
	boss.awake = true
	boss.take_damage(5) # 19 HP -> ceil(19 / 5) = 4 of 5
	var snap := RunSnapshot.capture(main)

	var restored: Node2D = load("res://scenes/main.tscn").instantiate()
	assert_eq(restored.resume_from(snap), OK)
	viewport.add_child(restored)
	var restored_boss: FinalBoss = restored.enemies.filter(
		func(e: Object) -> bool: return e is FinalBoss
	)[0]
	var restored_view: Sprite2D = restored.get_node("World/Enemies").get_child(
		restored.enemies.find(restored_boss)
	)
	var pips := restored_view.get_node_or_null(^"HealthPips") as HealthPips
	assert_not_null(pips)
	assert_true(pips.visible)
	assert_eq(pips.total_pips, 5)
	assert_eq(pips.filled_pips, 4)
	restored.free()


func test_gun_hits_tint_each_boss_and_drain_a_quarter_pip_per_shot() -> void:
	for depth in [1, CombatConfig.BOSS_FLOOR]:
		_load_main(depth)
		main._unregister_enemies()
		var target: DamageableEntity = _warden() if depth == 1 else _boss()
		var view := _view_for(target)
		var bar := _pips_for(target)
		var last := bar.total_pips - 1
		main.player.facing = Facing.Dir.EAST
		target.cell = main.player.cell + Vector2i.RIGHT
		main.floor_data.grid.set_cell(target.cell, GridMapData.Cell.FLOOR)
		main.floor_data.grid.cover.erase(target.cell)
		assert_eq(bar.pip_fill(last), 1.0)
		for i in range(1, 5):
			assert_true(main.attacks.try_ranged_at(target.cell))
			assert_lt(view.self_modulate.g, 0.25)
			assert_gt(view.self_modulate.r, 1.0)
			assert_true(bar.visible)
			assert_eq(bar.pip_fill(last), 1.0 - i * 0.25)
			assert_eq(bar.pip_fill(last - 1), 1.0)
