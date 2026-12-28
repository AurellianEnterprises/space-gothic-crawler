extends GutTest

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_main(seed_value: int = 42, depth: int = 1) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _buy(main: Node2D, picks: Array[StringName]) -> void:
	main.upgrades.apply_purchase(picks)


func test_slow_swipe_mid_floor_reload() -> void:
	var main := _spawn_main(42, 6)
	var enemy: SlowSwipe = main.enemies.filter(func(e): return e is SlowSwipe).front()
	enemy.alert_from_ally()
	enemy.take_damage(4)
	enemy._next_move_turn = 2
	var copy := _spawn_main()
	assert_eq(copy.resume_from(RunSnapshot.capture(main)), OK)
	var restored: SlowSwipe = copy.enemies.filter(func(e): return e is SlowSwipe).front()
	assert_eq(restored.to_dict(), enemy.to_dict())


func test_partial_turn_hud_cooldown_and_save() -> void:
	var main := _spawn_main()
	var row := main.get_node("Hud/ActionPoints/Row")
	assert_eq(row.get_child_count(), 2)
	assert_eq(row.get_child(1).modulate.a, 1.0)
	main.utility.set_cooldown(2)
	main.turns.submit_action(TurnAction.turn())
	assert_eq(main.utility.cooldown_remaining, 2)
	assert_eq(row.get_child(0).modulate.a, 1.0)
	assert_lt(row.get_child(1).modulate.a, 0.5)
	main.has_potion = true
	assert_true(main._try_drink_potion())
	assert_eq(main.turns.action_points, 1)
	assert_eq(main.turns.get_turn(), 0)
	var snap := RunSnapshot.capture(main)
	var copy := _spawn_main()
	assert_eq(copy.resume_from(snap), OK)
	assert_eq(copy.turns.action_points, 1)
	var restored := copy.get_node("Hud/ActionPoints/Row")
	assert_lt(restored.get_child(1).modulate.a, 0.5)
	copy.turns.submit_action(TurnAction.move())
	assert_eq(copy.turns.get_turn(), 1)
	assert_eq(copy.utility.cooldown_remaining, 1)
	assert_eq(restored.get_child(1).modulate.a, 1.0)


func test_partial_shove_cooldown_survives_reload() -> void:
	var main := _spawn_main()
	main.utility.set_cooldown(3, true)
	main.turns.submit_action(TurnAction.utility({&"ability": &"shove"}))
	var copy := _spawn_main()
	assert_eq(copy.resume_from(RunSnapshot.capture(main)), OK)
	assert_eq(copy.turns.action_points, 1)
	copy.turns.submit_action(TurnAction.wait())
	assert_eq(copy.utility.cooldown_remaining, 3)
	copy.turns.submit_action(TurnAction.wait())
	assert_eq(copy.utility.cooldown_remaining, 2)


func test_invalid_and_legacy_action_points() -> void:
	var main := _spawn_main()
	var snap := RunSnapshot.capture(main)
	for invalid in [-1, 0, 3, 1.5, "1", true, null]:
		snap.action_points = invalid
		assert_eq(main.resume_from(snap), ERR_INVALID_DATA)
	snap.erase("action_points")
	snap.utility.erase("used_this_turn")
	for row in snap.enemies:
		row.erase("interrupted")
	main.turns.submit_action(TurnAction.move())
	assert_eq(main.resume_from(snap), OK)
	assert_eq(main.turns.action_points, 2)


func test_capture_and_restore_preserves_run_state_and_derived_stats() -> void:
	var source := _spawn_main(777, 5)
	source.turns.submit_action(TurnAction.wait())
	source.turns.submit_action(TurnAction.wait())
	source.turns.submit_action(TurnAction.wait())
	_buy(source, [
		&"extra_heart",
		&"steadfast",
		&"keen_edge",
		&"keen_edge",
		&"wide_sweep",
		&"true_aim",
		&"piercing_shot",
		&"quick_shove",
		&"dash",
	])
	source.health.take_hit(3, source.player.cell + Vector2i.DOWN, source.player)
	source.currency.set_total(27)
	source.sanctification.plant(1)
	source.sanctification.plant(3)
	source.sanctification.plant(4)
	source.utility.set_cooldown(2)

	var snap := RunSnapshot.capture(source)
	source.free()

	var target := _spawn_main(111, 1)
	assert_eq(RunSnapshot.restore(target, snap), OK)

	assert_eq(target.run_seed, 777)
	assert_eq(target.floor_index, 5)
	assert_eq(target.turns.get_turn(), 3)
	assert_eq(target.health.max_half_hearts, 8)
	assert_eq(target.health.half_hearts, 5)
	assert_true(target.health.directional_defense)
	assert_eq(target.currency.total, 27)
	assert_eq(target.get_node("Hud/CurrencyCounter").find_child("Number", true, false).text, "27")
	assert_eq(target.sanctification.sanctified_floors(), [1, 3, 4])

	assert_eq(target.upgrades.level(&"extra_heart"), 1)
	assert_eq(target.upgrades.level(&"steadfast"), 1)
	assert_eq(target.upgrades.level(&"keen_edge"), 2)
	assert_eq(target.upgrades.level(&"wide_sweep"), 1)
	assert_eq(target.upgrades.level(&"true_aim"), 1)
	assert_eq(target.upgrades.level(&"piercing_shot"), 1)
	assert_eq(target.upgrades.level(&"quick_shove"), 1)
	assert_eq(target.upgrades.level(&"dash"), 1)
	assert_eq(target.upgrades.melee_damage(), CombatConfig.MELEE_DAMAGE + 2)
	assert_eq(target.upgrades.ranged_damage(), CombatConfig.RANGED_DAMAGE + 1)
	assert_eq(target.upgrades.shove_cooldown_turns(), CombatConfig.SHOVE_COOLDOWN_TURNS - 1)
	assert_eq(target.upgrades.bonus_half_hearts(), 2)
	assert_eq(target.attacks.get_melee_cells().size(), 5)

	assert_true(target.utility.ability is ShoveAbility)
	assert_eq(target.utility.ability.id, &"shove")
	assert_eq(target.utility.cooldown_remaining, 2)

	# Cooldown ticks down on the next turn.
	target.turns.submit_action(TurnAction.wait())
	assert_eq(target.turns.get_turn(), 4)
	assert_eq(target.utility.cooldown_remaining, 1)

	# Directional defense still caps a frontal 2-damage hit to 1 half-heart.
	var front := Facing.cell_front(target.player.cell, target.player.facing)
	assert_eq(target.health.take_hit(2, front, target.player), 1)

	# Buying another Extra Heart adds only the new delta (+2 half-hearts).
	var max_before: int = target.health.max_half_hearts
	_buy(target, [&"extra_heart"])
	assert_eq(target.health.max_half_hearts, max_before + 2)


func test_restored_floor_matches_fresh_floor_on_floors_1_5_and_10() -> void:
	for depth: int in [1, 5, 10]:
		var fresh := _spawn_main(12345, depth)
		var expected_ascii: String = fresh.floor_data.to_ascii()
		var expected_cell: Vector2i = fresh.player.cell
		var expected_facing: Facing.Dir = fresh.player.facing
		var expected_table_state: UpgradeTable.State = fresh.upgrade_table.state
		var expected_miniboss: bool = fresh.is_miniboss_defeated
		var expected_boss: bool = fresh.is_boss_defeated
		var expected_enemies: Array[Dictionary] = []
		for enemy: DamageableEntity in fresh.enemies:
			expected_enemies.append({
				"script": enemy.get_script(),
				"cell": enemy.cell,
				"hp": enemy.hp,
			})
		var snap := RunSnapshot.capture(fresh)
		fresh.free()

		var target := _spawn_main(999, 2)
		assert_eq(RunSnapshot.restore(target, snap), OK, "floor %d should restore" % depth)
		assert_eq(target.floor_data.to_ascii(), expected_ascii)
		assert_eq(target.player.cell, expected_cell)
		assert_eq(target.player.facing, expected_facing)
		assert_eq(target.upgrade_table.state, expected_table_state)
		assert_eq(target.is_miniboss_defeated, expected_miniboss)
		assert_eq(target.is_boss_defeated, expected_boss)
		assert_eq(target.enemies.size(), expected_enemies.size())
		for i in expected_enemies.size():
			assert_eq(target.enemies[i].get_script(), expected_enemies[i]["script"])
			assert_eq(target.enemies[i].cell, expected_enemies[i]["cell"])
			assert_eq(target.enemies[i].hp, expected_enemies[i]["hp"])

		var exit_sprite: Sprite2D = target.get_node("World/Elevator")
		if depth == CombatConfig.BOSS_FLOOR:
			assert_eq(exit_sprite.texture.resource_path, WorldConfig.BEACON_TEXTURE)
			if not expected_boss:
				assert_ne(exit_sprite.modulate, Color.WHITE)
		else:
			assert_eq(exit_sprite.texture.resource_path, WorldConfig.ELEVATOR_TEXTURE)
			assert_eq(exit_sprite.modulate, Color.WHITE)
		target.free()


func test_sanctified_current_floor_stays_sanctified_on_restore() -> void:
	var source := _spawn_main(42, 5)
	source.sanctification.plant(2)
	source.sanctification.plant(5)
	var snap := RunSnapshot.capture(source)
	source.free()

	var target := _spawn_main(99, 1)
	assert_eq(target.resume_from(snap), OK)
	assert_true(target.sanctification.is_sanctified(5))
	assert_true(target.sanctification.is_sanctified(2))
	assert_false(
		target.sanctification.can_plant(
			target.floor_data.altar_room.get_center(), Facing.Dir.NORTH,
			target.floor_data.altar_room.get_center(), 5
		)
	)
	var altar_sprite: Sprite2D = target.get_node("World/Altar")
	assert_eq(altar_sprite.texture.resource_path, WorldConfig.ALTAR_SANCTIFIED_TEXTURE)
	if target.demonstration != null:
		assert_eq(target.demonstration.state, DemonstrationDemon.State.DUST)
		assert_eq(target.floor_data.grid.movement_blocker, Vector2i(-1, -1))


func test_json_round_trip_with_large_seed_has_no_loss() -> void:
	var source := _spawn_main(1797290123456, 5)
	source.turns.set_turn(42)
	_buy(source, [&"extra_heart", &"quick_shove", &"keen_edge"])
	source.health.take_hit(2, source.player.cell + Vector2i.UP, source.player)
	source.currency.set_total(19)
	source.sanctification.plant(4)
	source.sanctification.plant(1)
	source.utility.set_cooldown(1)

	var snap := RunSnapshot.capture(source)
	source.free()

	var json_text := JSON.stringify(snap)
	var decoded: Variant = JSON.parse_string(json_text)
	assert_typeof(decoded, TYPE_DICTIONARY)

	var target := _spawn_main(1, 1)
	assert_eq(RunSnapshot.restore(target, decoded), OK)

	var recaptured := RunSnapshot.capture(target)
	assert_eq(recaptured, snap)
	assert_eq(JSON.stringify(recaptured), json_text)
	assert_true(target.utility.ability is ShoveAbility)
	assert_eq(target.utility.cooldown_remaining, 1)


func test_captures_boss_defeated_and_run_won_flags_without_respawning_the_boss() -> void:
	var source := _spawn_main(42, 10)
	var before := RunSnapshot.capture(source)
	assert_false(before["boss_defeated"])
	assert_false(before["run_won"])

	for enemy: DamageableEntity in source.enemies:
		if enemy is FinalBoss:
			enemy.take_damage(CombatConfig.BOSS_HP)
			break
	var after_boss := RunSnapshot.capture(source)
	assert_true(after_boss["boss_defeated"])
	assert_false(after_boss["run_won"])

	source.player.cell = source.floor_data.elevator_cell
	_key(KEY_SPACE)
	var after_win := RunSnapshot.capture(source)
	assert_true(after_win["boss_defeated"])
	assert_true(after_win["run_won"])
	source.free()

	var target := _spawn_main(1, 1)
	assert_eq(target.resume_from(after_win), OK)
	assert_eq(target.floor_index, 10)
	assert_true(target.is_run_won)
	assert_true(target.is_boss_defeated)
	assert_true(target.get_node("Hud/Ending").visible)
	assert_eq(RunSnapshot.capture(target), after_win)
	assert_false(target.enemies.any(func(e: DamageableEntity) -> bool: return e is FinalBoss))

	# Version 1 only knew how to rebuild a fresh floor, even after victory.
	var legacy := after_win.duplicate(true)
	legacy.format_version = 1
	for field in ["cell", "facing", "table_state", "miniboss_defeated", "enemies", "doors", "sealed_doors", "pending_minibosses", "locked_minibosses", "chests", "potions", "electric_phases", "fire_vent_phases", "breach_phases", "spike_cells"]:
		legacy.erase(field)
	assert_eq(target.resume_from(legacy), OK)
	assert_false(target.is_run_won)
	assert_false(target.is_boss_defeated)
	assert_false(target.get_node("Hud/Ending").visible)
	assert_true(target.enemies.any(func(e: DamageableEntity) -> bool: return e is FinalBoss))


func test_pre_ready_resume_from_skips_default_start_run() -> void:
	var source := _spawn_main(555, 5)
	source.turns.set_turn(11)
	source.currency.set_total(14)
	source.sanctification.plant(3)
	_buy(source, [&"extra_heart", &"dash"])
	source.utility.set_cooldown(3)
	var snap := RunSnapshot.capture(source)
	source.free()

	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	assert_eq(main.resume_from({"format_version": 999}), ERR_INVALID_DATA)
	assert_eq(main.resume_from(snap), OK)
	# Bad data after a queued valid resume does not overwrite it.
	assert_eq(main.resume_from("corrupt"), ERR_INVALID_DATA)
	viewport.add_child(main)

	assert_eq(main.run_seed, 555)
	assert_eq(main.floor_index, 5)
	assert_eq(main.turns.get_turn(), 11)
	assert_eq(main.currency.total, 14)
	assert_eq(main.health.max_half_hearts, 8)
	assert_eq(main.sanctification.sanctified_floors(), [3])
	assert_true(main.utility.ability is ShoveAbility)
	assert_eq(main.utility.cooldown_remaining, 3)


func test_bad_data_is_rejected_without_side_effects() -> void:
	var main := _spawn_main(321, 3)
	main.turns.set_turn(4)
	main.currency.set_total(11)
	main.health.take_hit(2, main.player.cell + Vector2i.UP, main.player)
	main.sanctification.plant(1)
	_buy(main, [&"keen_edge"])

	var baseline := RunSnapshot.capture(main)
	var baseline_cell: Vector2i = main.player.cell
	var baseline_enemy_count: int = main.enemies.size()

	var invalid_payloads: Array[Variant] = [
		null,
		42,
		"not a dictionary",
		[],
		{},
	]

	# Unknown or wrong-type format_version.
	for bad_ver: Variant in [0, 1, 3, "1", 1.5, true, null]:
		var d := baseline.duplicate(true)
		d["format_version"] = bad_ver
		invalid_payloads.append(d)

	# Remove each required top-level key in turn, excluding optional fields for older saves.
	for key: String in baseline.keys():
		if key in [
			"pinned", "swarm_rooms", "doors", "chests", "potions", "has_potion", "electric_phases", "fire_vent_phases", "breach_phases", "spike_cells",
			"currency_reward_granted", "currency_chance", "difficulty", "action_points", "damage_taken", "enemies_killed", "play_time_seconds", "skill_layout", "respec_used",
		]:
			continue
		var d := baseline.duplicate(true)
		d.erase(key)
		invalid_payloads.append(d)

	# Missing sub-keys.
	for sub_key: String in ["current", "max", "directional_defense"]:
		var d := baseline.duplicate(true)
		d["health"].erase(sub_key)
		invalid_payloads.append(d)
	for sub_key: String in ["id", "cooldown"]:
		var d := baseline.duplicate(true)
		d["utility"].erase(sub_key)
		invalid_payloads.append(d)

	# Wrong types and out-of-range values.
	var mutations: Array[Array] = [
		["run_seed", "321"],
		["run_seed", 1.5],
		["run_seed", true],
		["floor_index", 0],
		["floor_index", CombatConfig.BOSS_FLOOR + 1],
		["floor_index", "3"],
		["pinned", true],
		["pinned", 1],
		["swarm_rooms", 1],
		["turn", -1],
		["turn", 2.5],
		["currency_reward_granted", 1],
		["currency_chance", -0.1],
		["currency_chance", 1.1],
		["currency_chance", "0.5"],
		["currency_chance", true],
		["currency_chance", NAN],
		["chests", "bad"],
		["chests", [{"cell": [0, 0], "opened": false}]],
		["potions", "bad"],
		["potions", [[0, 0]]],
		["has_potion", 1],
		["chests", [{"cell": [1, 1], "opened": 1}]],
		["currency", -1],
		["currency", "11"],
		["health", "bad"],
		["sanctified_floors", "bad"],
		["sanctified_floors", [0]],
		["sanctified_floors", [CombatConfig.BOSS_FLOOR + 1]],
		["sanctified_floors", [2, 2]],
		["sanctified_floors", ["1"]],
		["upgrades", []],
		["upgrades", {"unknown_upgrade": 1}],
		["upgrades", {"run_and_gun": 2}],
		["dash_used", 1],
		["dash_cooldown", 2],
		["attacked_this_turn", true],
		["upgrades", {"keen_edge": -1}],
		["upgrades", {"keen_edge": 99}],
		["upgrades", {"keen_edge": "1"}],
		["utility", "shove"],
		["boss_defeated", 0],
		["run_won", "false"],
		["difficulty", -1],
		["difficulty", CombatConfig.MAX_STREAK_DIFFICULTY + 1],
		["difficulty", "3"],
		["difficulty", 1.5],
		["difficulty", true],
		["damage_taken", -1],
		["damage_taken", "2"],
		["damage_taken", 1.5],
		["damage_taken", true],
		["enemies_killed", -1],
		["enemies_killed", "3"],
		["enemies_killed", 1.5],
		["enemies_killed", true],
		["play_time_seconds", -1],
		["play_time_seconds", -0.5],
		["play_time_seconds", "12"],
		["play_time_seconds", true],
		["play_time_seconds", NAN],
		["play_time_seconds", INF],
		["skill_layout", "bad"],
		["respec_used", 1],
		["skill_layout", {}],
		["skill_layout", {"keen_edge": [0, 0]}],
	]
	for pair in mutations:
		var d := baseline.duplicate(true)
		d[pair[0]] = pair[1]
		invalid_payloads.append(d)

	var health_mutations: Array[Array] = [
		["current", -1],
		["current", 99],
		["max", 0],
		["max", 5],
		["max", "6"],
		["directional_defense", 1],
	]
	for pair in health_mutations:
		var d := baseline.duplicate(true)
		d["health"][pair[0]] = pair[1]
		invalid_payloads.append(d)

	var utility_mutations: Array[Array] = [
		["id", "fireball"],
		["id", 123],
		["cooldown", -1],
		["cooldown", 1.5],
		["used_this_turn", 1],
	]
	for pair in utility_mutations:
		var d := baseline.duplicate(true)
		d["utility"][pair[0]] = pair[1]
		invalid_payloads.append(d)

	for bad: Variant in invalid_payloads:
		assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
		assert_eq(RunSnapshot.restore(main, bad), ERR_INVALID_DATA)
		assert_eq(main.resume_from(bad), ERR_INVALID_DATA)

	assert_eq(RunSnapshot.capture(main), baseline)
	assert_eq(main.player.cell, baseline_cell)
	assert_eq(main.enemies.size(), baseline_enemy_count)


func _acid(main: Node2D) -> Array[Hazard]:
	return main.hazard_field.hazards.filter(func(h: Hazard) -> bool: return h is AcidPool)


func _round_trip(source: Node2D) -> Node2D:
	var snap := RunSnapshot.capture(source)
	var target := _spawn_main(100, 1)
	assert_eq(target.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_eq(RunSnapshot.capture(target), snap)
	assert_eq(target.demonstration.cell, source.demonstration.cell)
	return target


func test_midfloor_replay_with_pending_lane_and_all_enemy_kinds() -> void:
	var source := _spawn_main(42, 10)
	var move := PlayerMovement.new(source.floor_data.grid, source.player, source.turns)
	for dir: Facing.Dir in Facing.Dir.values():
		if move.try_move(dir):
			break
	assert_ne(source.player.cell, source.floor_data.start_cell)
	for enc: MinibossEncounter in source.miniboss_encounters:
		if enc.state == MinibossEncounter.State.PENDING:
			source._begin_miniboss_encounter(enc, false)
	var kinds := {}
	var shooter: RangedUnit
	for enemy in source.enemies:
		kinds[enemy.to_dict().kind] = true
		if enemy is RangedUnit and not enemy is DiagonalShooter:
			shooter = enemy
		if enemy is Miniboss or enemy is FinalBoss or enemy is BasicDemon:
			enemy.awake = true
			enemy.take_damage(1)
	assert_eq(kinds.size(), 12)
	assert_has(kinds, "slow_swipe")
	assert_has(kinds, "diagonal")
	assert_has(kinds, "currency_miniboss")
	assert_has(kinds, "elite")
	assert_has(kinds, "carrier")
	assert_has(kinds, "grenadier")
	# Put a shooter beside the knight and let its regular AI aim.
	shooter.cell = source.floor_data.start_cell
	assert_true(source.turns.submit_action(TurnAction.wait()))
	assert_true(shooter.attack.is_active())
	var before: int = source.health.half_hearts
	var target := _round_trip(source)
	assert_eq(target.telegraph_board.active_cells(), source.telegraph_board.active_cells())
	assert_has(target.telegraph_board.active_cells(), target.player.cell)
	for step in 3:
		for scene in [source, target]:
			if step == 1:
				var movement := PlayerMovement.new(scene.floor_data.grid, scene.player, scene.turns)
				assert_true(movement.try_turn(Facing.opposite(scene.player.facing)))
			else:
				assert_true(scene.turns.submit_action(TurnAction.wait()))
		assert_eq(RunSnapshot.capture(target), RunSnapshot.capture(source))
		assert_eq(target.telegraph_board.active_cells(), source.telegraph_board.active_cells())
		if step == 0:
			assert_false(shooter.attack.is_active())
			assert_eq(target.health.half_hearts, before - CombatConfig.RANGED_UNIT_DAMAGE_HALF_HEARTS)


func test_swarm_peers_relinked_after_a_death() -> void:
	var source := _spawn_main(42, 5)
	var swarm: Array = source.enemies.filter(func(e): return e is SwarmUnit)
	swarm[0].take_damage(1)
	var target := _round_trip(source)
	for scene in [source, target]:
		var survivors: Array = scene.enemies.filter(func(e): return e is SwarmUnit)
		for member in survivors:
			assert_true(member.awake)
			member.awake = false # Exercise peer links independently of spawn state.
		survivors[0].wake()
		assert_true(survivors[1].awake)
		assert_false(survivors.back().awake)
		survivors[1].take_damage(1)
	assert_eq(RunSnapshot.capture(target), RunSnapshot.capture(source))


func test_open_basket_used_table_and_sanctified_empty_floor() -> void:
	var source := _spawn_main(42, 5)
	for enc: MinibossEncounter in source.miniboss_encounters:
		if enc.state == MinibossEncounter.State.PENDING:
			source._begin_miniboss_encounter(enc, false)
	for enemy in source.enemies.duplicate():
		if enemy is Miniboss:
			enemy.take_damage(enemy.hp)
	source.currency.set_total(100)
	source.player.cell = source.floor_data.upgrade_table_room.get_center()
	assert_true(source._try_open_upgrade_table())
	assert_true(source.upgrade_table.add(&"extra_heart"))
	var target := _round_trip(source)
	assert_true(target.upgrade_table.basket().is_empty())
	assert_false(target.get_node("Hud/UpgradeScreen").visible)
	assert_eq(target.upgrade_table.state, UpgradeTable.State.OPEN)
	assert_true(target.upgrade_table.add(&"extra_heart"))
	assert_true(target.upgrade_table.confirm(target.currency))
	target.player.cell = target.floor_data.altar_room.get_center()
	assert_true(target._try_plant_cross())
	var resumed := _round_trip(target)
	assert_true(resumed.is_miniboss_defeated)
	assert_eq(resumed.upgrade_table.state, UpgradeTable.State.USED)
	assert_true(resumed.enemies.is_empty())
	assert_eq(resumed.demonstration.state, DemonstrationDemon.State.DUST)


func test_respec_survives_reload_and_resets_next_floor() -> void:
	var source := _spawn_main(42, 5)
	for enc: MinibossEncounter in source.miniboss_encounters:
		if enc.state == MinibossEncounter.State.PENDING:
			source._begin_miniboss_encounter(enc, false)
	for enemy in source.enemies.duplicate():
		if enemy is Miniboss:
			enemy.take_damage(enemy.hp)
	source.currency.set_total(100)
	assert_true(source.upgrade_table.add(&"extra_heart"))
	assert_true(source.upgrade_table.confirm(source.currency))
	var legacy := RunSnapshot.capture(source)
	legacy.erase("respec_used")
	assert_eq(source.resume_from(legacy), OK)
	assert_true(source.upgrade_table.offers_respec())
	_buy(source, [&"dash", &"keen_edge"])
	assert_true(source._knight.get_node("keen_edge").visible)
	source.turns.dash.cooldown = 1
	assert_true(source.upgrade_table.respec(source.currency))
	assert_eq(source.turns.dash.cooldown, 0)
	assert_false(source._knight.get_node("keen_edge").visible)
	var reopened := _round_trip(source)
	assert_true(reopened.upgrade_table.add(&"extra_heart"))
	assert_true(reopened.upgrade_table.confirm(reopened.currency))
	var resumed := _round_trip(reopened)
	assert_true(resumed.upgrade_table.respec_used)
	assert_false(resumed.upgrade_table.respec(resumed.currency))
	assert_false(resumed.upgrade_table.offers_respec())
	resumed._descend()
	assert_false(resumed.upgrade_table.respec_used)


func test_invalid_actor_or_warning_does_not_replace_live_scene() -> void:
	var source := _spawn_main(42, 5)
	var snap := RunSnapshot.capture(source)
	var original_turns: TurnManager = source.turns
	var required_fields: Array = snap.enemies[0].keys()
	required_fields.erase("interrupted") # Optional on pre-AP saves, covered above.
	for field in required_fields:
		var bad := snap.duplicate(true)
		bad.enemies[0].erase(field)
		assert_eq(source.resume_from(bad), ERR_INVALID_DATA)
	for pair in [["hp", 0], ["kind", "unknown"], ["cell", snap.cell], ["cell", [0.5, 1]],
			["facing", 99], ["tier", 3], ["awake", 1], ["interrupted", 1], ["group", 0]]:
		var bad := snap.duplicate(true)
		bad.enemies[0][pair[0]] = pair[1]
		assert_eq(source.resume_from(bad), ERR_INVALID_DATA)
	for field in ["origin", "cells", "damage", "due"]:
		var bad := snap.duplicate(true)
		for row in bad.enemies:
			if row.kind == "ranged":
				row.awake = true
				row.warning = {"origin": row.cell, "cells": [snap.cell], "damage": 1, "due": 1}
				row.warning.erase(field)
		assert_eq(source.resume_from(bad), ERR_INVALID_DATA)
	assert_same(source.turns, original_turns)
	assert_eq(RunSnapshot.capture(source), snap)


func test_paused_rush_crawler_round_trips_jump_line_and_telegraph() -> void:
	var source := _spawn_main(42, CombatConfig.RUSH_FIRST_FLOOR)
	var crawler: RushCrawler
	for enemy in source.enemies:
		if enemy is RushCrawler:
			crawler = enemy
			break
	assert_not_null(crawler)
	# Find a real 4-cell straight walkable line on the generated floor with no other enemies.
	var occupied: Dictionary[Vector2i, bool] = {}
	for other in source.enemies:
		if other != crawler:
			occupied[other.cell] = true
			other.awake = other is SwarmUnit
	var line_start := Vector2i(-1, -1)
	var line_step := Vector2i.RIGHT
	for room: Rect2i in source.floor_data.rooms:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var candidate := Vector2i(x, y)
				for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
					var ok := true
					for i in 4:
						var c := candidate + step * i
						if not source.floor_data.grid.is_walkable(c) or occupied.has(c):
							ok = false
							break
					if ok:
						line_start = candidate
						line_step = step
						break
				if line_start != Vector2i(-1, -1):
					break
			if line_start != Vector2i(-1, -1):
				break
		if line_start != Vector2i(-1, -1):
			break
	assert_ne(line_start, Vector2i(-1, -1), "floor must have a clear 4-cell line")
	source.player.cell = line_start + line_step * 3
	crawler.cell = line_start
	crawler.awake = true
	# Turn 1: crawler pauses and marks the 2 gap tiles + knight tile red.
	assert_true(source.turns.submit_action(TurnAction.wait()))
	assert_true(crawler.paused)
	assert_eq(crawler.cell, line_start)
	assert_eq(crawler.jump_landing_cell(), line_start + line_step * 2)
	assert_eq(crawler.jump_target_cell(), line_start + line_step * 3)
	for i in range(1, 4):
		assert_has(source.telegraph_board.active_cells(), line_start + line_step * i)

	# Round-trip through JSON while paused.
	var snap := RunSnapshot.capture(source)
	var decoded: Variant = JSON.parse_string(JSON.stringify(snap))
	var target := _spawn_main(1, 1)
	assert_eq(target.resume_from(decoded), OK)
	assert_eq(RunSnapshot.capture(target), snap)
	assert_eq(target.telegraph_board.active_cells(), source.telegraph_board.active_cells())

	var restored: RushCrawler
	for enemy in target.enemies:
		if enemy is RushCrawler and enemy.paused:
			restored = enemy
			break
	assert_not_null(restored)
	assert_eq(restored.jump_landing_cell(), line_start + line_step * 2)
	assert_eq(restored.jump_target_cell(), line_start + line_step * 3)

	# Validate bad rush snapshot payloads are rejected.
	var bad_paused_asleep := snap.duplicate(true)
	for row in bad_paused_asleep.enemies:
		if row.kind == "rush" and row.paused:
			row.awake = false
	assert_eq(RunSnapshot.validate(bad_paused_asleep), ERR_INVALID_DATA)

	var bad_jump_target := snap.duplicate(true)
	for row in bad_jump_target.enemies:
		if row.kind == "rush" and row.paused:
			row.jump.target = [row.cell[0], row.cell[1]]
	assert_eq(RunSnapshot.validate(bad_jump_target), ERR_INVALID_DATA)

	# Turn 2: both original and restored crawlers jump and hit identically.
	var hearts_before: int = target.health.half_hearts
	assert_true(source.turns.submit_action(TurnAction.wait()))
	assert_true(target.turns.submit_action(TurnAction.wait()))
	assert_false(restored.paused)
	assert_eq(restored.cell, line_start + line_step * 2)
	assert_eq(target.health.half_hearts, hearts_before - CombatConfig.RUSH_CRAWLER_DAMAGE_HALF_HEARTS)
	assert_eq(RunSnapshot.capture(target), RunSnapshot.capture(source))


func _carrier(main: Node2D) -> Carrier:
	for enemy in main.enemies:
		if enemy is Carrier:
			return enemy
	return null


func test_carrier_warning_burst_and_acid_resume() -> void:
	var main := _spawn_main(42, 5)
	var carrier := _carrier(main)
	carrier.cell = main.floor_data.grid.get_walkable_neighbors(main.player.cell)[0]
	main.turns.submit_action(TurnAction.wait())
	assert_true(carrier.attack.is_active())
	var resumed := _round_trip(main)
	var hp: int = resumed.health.half_hearts
	# Other enemies may already have died to floor hazards on the first turn.
	var currency_before: int = resumed.currency.total
	var alive_before: int = resumed.enemies.size()
	resumed.turns.submit_action(TurnAction.wait())
	assert_eq(resumed.health.half_hearts, hp - CombatConfig.CARRIER_BURST_HALF_HEARTS)
	assert_true(resumed.hazard_field.is_dangerous(carrier.cell))
	assert_eq(resumed.enemies.size(), alive_before - 1, "only the carrier dies in its burst")
	assert_eq(resumed.currency.total - currency_before, RewardConfig.value_for(RewardConfig.Tier.NORMAL))
	var after := _round_trip(resumed)
	assert_eq(_acid(after)[0].remaining, 2)
	for i in 2:
		after.turns.submit_action(TurnAction.wait())
	assert_true(_acid(after).is_empty())


func test_carrier_kill_leaves_acid_but_dusting_does_not() -> void:
	var main := _spawn_main(42, 5)
	var carrier := _carrier(main)
	carrier.take_damage(carrier.hp)
	assert_true(main.hazard_field.is_dangerous(carrier.cell))
	var bad := RunSnapshot.capture(main)
	bad.acid_pools[0].remaining = -1
	assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)
	var other := _spawn_main(42, 5)
	var legacy := RunSnapshot.capture(other)
	assert_false(legacy.has("acid_pools"))
	legacy.enemies = legacy.enemies.filter(func(row: Dictionary) -> bool:
		return row.kind != "carrier" and row.kind != "currency_miniboss"
	)
	if legacy.has("pending_minibosses"):
		legacy.pending_minibosses = legacy.pending_minibosses.filter(func(row: Dictionary) -> bool:
			return row.kind != "currency"
		)
	legacy.erase("currency_reward_granted")
	assert_eq(main.resume_from(legacy), OK)
	assert_false(main.currency_reward_granted)
	assert_false(main.get_node("World/FloorView/CurrencyDoor").visible)
	assert_true(_acid(main).is_empty())
	other._dust_normal_enemies()
	assert_true(_acid(other).is_empty())
	assert_eq(other.currency.total, 0)


func test_elite_patrol_resumes_same_route_and_accepts_legacy_save() -> void:
	var main := _spawn_main(42, 4)
	var elite: Elite
	for enemy in main.enemies:
		if enemy is Elite:
			elite = enemy
	elite.on_noise(elite.cell, 10)
	elite.take_turn(1)
	assert_true(elite.patrolling)
	var resumed := _round_trip(main)
	var restored: Elite
	for enemy in resumed.enemies:
		if enemy is Elite:
			restored = enemy
	assert_true(restored.patrolling)
	for turn in range(2, 8):
		elite.take_turn(turn)
		restored.take_turn(turn)
		assert_eq(restored.to_dict(), elite.to_dict())

	var legacy := RunSnapshot.capture(resumed)
	for row in legacy.enemies:
		if row.kind == "elite":
			row.erase("patrolling")
			row.investigate = []
	assert_eq(_spawn_main().resume_from(legacy), OK)


func test_elite_restores_investigation_and_reward() -> void:
	var main := _spawn_main(42, 4)
	var elite: Elite
	for enemy in main.enemies:
		if enemy is Elite:
			elite = enemy
	assert_not_null(elite)
	elite.take_damage(1)
	main.noise_bus.emit_noise(main.player.cell, 1000)
	assert_true(elite.investigating)
	var resumed := _round_trip(main)
	var restored: Elite
	for enemy in resumed.enemies:
		if enemy is Elite:
			restored = enemy
	assert_not_null(restored)
	assert_eq(restored.to_dict(), elite.to_dict())
	restored.take_damage(restored.hp)
	assert_eq(resumed.currency.total, RewardConfig.elite_value_for_rank(restored.rank))

	# Restored higher-rank elite awards its rank's kill currency.
	var rank2_seed := -1
	for seed_value in range(1, 101):
		if EnemySpawner.choose_elite_rank(seed_value, 6, 0) == 2:
			rank2_seed = seed_value
			break
	assert_ne(rank2_seed, -1, "expected a rank-2 elite seed on floor 6")
	var rank2_main := _spawn_main(rank2_seed, 6)
	var rank2_resumed := _round_trip(rank2_main)
	var rank2_restored: Elite
	for enemy in rank2_resumed.enemies:
		if enemy is Elite:
			rank2_restored = enemy
	assert_not_null(rank2_restored)
	assert_eq(rank2_restored.rank, 2)
	rank2_restored.take_damage(rank2_restored.hp)
	assert_eq(rank2_resumed.currency.total, RewardConfig.ELITE_RANK2_KILL_CURRENCY)


func test_ranged_investigation_survives_midfloor_save() -> void:
	var source := _spawn_main(42, 10)
	var shooter: RangedUnit
	for enemy in source.enemies:
		if enemy is RangedUnit:
			shooter = enemy
			break
	assert_not_null(shooter)
	shooter.on_noise(source.player.cell, 1)
	var target := _round_trip(source)
	var restored: RangedUnit
	for enemy in target.enemies:
		if enemy is RangedUnit and enemy.cell == shooter.cell:
			restored = enemy
	assert_not_null(restored)
	assert_true(restored.investigating)
	assert_eq(restored.investigate_cell, source.player.cell)
	for scene in [source, target]:
		assert_true(scene.turns.submit_action(TurnAction.wait()))
	assert_eq(RunSnapshot.capture(target), RunSnapshot.capture(source))
	var snap := RunSnapshot.capture(source)
	for bad_value in [[1], "x", [0.5, 1]]:
		var bad := snap.duplicate(true)
		for row in bad.enemies:
			if row.kind == "ranged":
				row.investigate = bad_value
		assert_eq(source.resume_from(bad), ERR_INVALID_DATA)


func test_ranged_patrol_resumes_same_route_and_accepts_legacy_save() -> void:
	var source := _spawn_main(42, 10)
	var shooter: RangedUnit
	for enemy in source.enemies:
		if enemy is RangedUnit and not BasicDemon.has_line_of_sight(source.floor_data.grid, enemy.cell, source.player.cell):
			shooter = enemy
			break
	assert_not_null(shooter)
	shooter.on_noise(shooter.cell, 10)
	shooter.take_turn(1)
	assert_true(shooter.patrolling)
	var resumed := _round_trip(source)
	var restored: RangedUnit
	for enemy in resumed.enemies:
		if enemy is RangedUnit and enemy.cell == shooter.cell:
			restored = enemy
			break
	assert_not_null(restored)
	assert_true(restored.patrolling)
	assert_eq(restored.investigate_cell, shooter.investigate_cell)
	for turn in range(2, 8):
		shooter.take_turn(turn)
		restored.take_turn(turn)
		assert_eq(restored.to_dict(), shooter.to_dict())

	# Legacy saves without "patrolling" (or without "investigate") still load.
	var pre_patrol := RunSnapshot.capture(resumed)
	for row in pre_patrol.enemies:
		if row.kind == "ranged":
			row.erase("patrolling")
	assert_eq(_spawn_main().resume_from(pre_patrol), OK)
	var pre_investigate := RunSnapshot.capture(resumed)
	for row in pre_investigate.enemies:
		if row.kind == "ranged":
			row.erase("patrolling")
			row.erase("investigate")
	assert_eq(_spawn_main().resume_from(pre_investigate), OK)

	# Invalid patrolling payloads are rejected.
	var snap := RunSnapshot.capture(resumed)
	for mutation in [
		func(row: Dictionary) -> void: row.investigate = [],
		func(row: Dictionary) -> void: row.awake = false,
		func(row: Dictionary) -> void: row.patrolling = "yes",
	]:
		var bad := snap.duplicate(true)
		for row in bad.enemies:
			if row.kind == "ranged" and row.get("patrolling", false):
				mutation.call(row)
		assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)


func _safe_short_move_target(main: Node2D) -> Vector2i:
	var hazard_cells: Dictionary[Vector2i, bool] = {}
	for hazard: Hazard in main.hazard_field.hazards:
		for tile in hazard.cells:
			hazard_cells[tile] = true
	var fallback := Vector2i(-1, -1)
	for candidate: Vector2i in main.movement.reachable_cells()["short_move"]:
		var path: Array[Vector2i] = main.movement.find_path(candidate)
		var clean := not path.is_empty()
		for step_cell in path:
			if hazard_cells.has(step_cell) or step_cell == main.floor_data.elevator_cell:
				clean = false
				break
		if not clean:
			continue
		if path.size() == CombatConfig.PLAYER_SHORT_MOVE_RANGE:
			return candidate
		if fallback == Vector2i(-1, -1):
			fallback = candidate
	return fallback


func test_midturn_acid_short_move_resume_matches_uninterrupted_and_keeps_standing_damage() -> void:
	var uninterrupted := _spawn_main(42, 5)
	var target := _safe_short_move_target(uninterrupted)
	assert_ne(target, Vector2i(-1, -1), "floor 5 must have a clean short-move tile")

	var acid := AcidPool.new(target, CombatConfig.ACID_TURNS)
	uninterrupted.add_hazard(acid)
	var start_hp: int = uninterrupted.health.half_hearts

	# Turn 1, AP 1: short-move onto acid -> immediate hit, 1 AP left, timer unchanged.
	assert_true(uninterrupted.movement.try_move_to(target))
	assert_eq(uninterrupted.player.cell, target)
	assert_eq(uninterrupted.turns.get_turn(), 0)
	assert_eq(uninterrupted.turns.action_points, 1)
	assert_eq(uninterrupted.health.half_hearts, start_hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_eq(acid.remaining, CombatConfig.ACID_TURNS)

	# Mid-turn autosave snapshot preserves step_hit on the acid pool.
	var mid_turn_snap := RunSnapshot.capture(uninterrupted)
	assert_eq(mid_turn_snap.acid_pools.size(), 1)
	assert_true(mid_turn_snap.acid_pools[0].get("step_hit", false))

	# Reject invalid step_hit payloads without mutating the scene.
	for bad_flag in [1, "true", null, []]:
		var bad := mid_turn_snap.duplicate(true)
		bad.acid_pools[0]["step_hit"] = bad_flag
		assert_eq(RunSnapshot.validate(bad), ERR_INVALID_DATA)

	var resumed := _round_trip(uninterrupted)
	assert_eq(resumed.turns.action_points, 1)
	assert_eq(resumed.health.half_hearts, uninterrupted.health.half_hearts)
	assert_eq(_acid(resumed)[0].remaining, CombatConfig.ACID_TURNS)

	# Turn 1, AP 2: turning in place ends turn 1 without charging a second acid hit.
	var turn_dir := Facing.turned_right(uninterrupted.player.facing)
	assert_true(uninterrupted.movement.try_turn(turn_dir))
	assert_true(resumed.movement.try_turn(turn_dir))
	assert_eq(uninterrupted.turns.get_turn(), 1)
	assert_eq(resumed.turns.get_turn(), 1)
	assert_eq(uninterrupted.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(resumed.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(uninterrupted.health.half_hearts, start_hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_eq(resumed.health.half_hearts, uninterrupted.health.half_hearts)
	assert_eq(_acid(uninterrupted)[0].remaining, CombatConfig.ACID_TURNS - 1)
	assert_eq(_acid(resumed)[0].remaining, _acid(uninterrupted)[0].remaining)
	assert_eq(RunSnapshot.capture(resumed), RunSnapshot.capture(uninterrupted))
	assert_false(RunSnapshot.capture(resumed).acid_pools[0].has("step_hit"))

	# Turn 2: knight already began the turn on acid and never stepped onto it.
	# Turning in place (AP 1) -> resume -> turning in place (AP 2) must still deal acid damage.
	var turn2_dir1 := Facing.turned_right(uninterrupted.player.facing)
	assert_true(uninterrupted.movement.try_turn(turn2_dir1))
	assert_eq(uninterrupted.turns.action_points, 1)
	var standing_snap := RunSnapshot.capture(uninterrupted)
	assert_false(standing_snap.acid_pools[0].has("step_hit"))
	var resumed_standing := _round_trip(uninterrupted)

	var turn2_dir2 := Facing.turned_right(uninterrupted.player.facing)
	assert_true(uninterrupted.movement.try_turn(turn2_dir2))
	assert_true(resumed_standing.movement.try_turn(turn2_dir2))
	assert_eq(uninterrupted.turns.get_turn(), 2)
	assert_eq(resumed_standing.turns.get_turn(), 2)
	assert_eq(uninterrupted.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(resumed_standing.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
	assert_eq(uninterrupted.health.half_hearts, start_hp - 2 * CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_eq(resumed_standing.health.half_hearts, uninterrupted.health.half_hearts)
	assert_eq(_acid(uninterrupted)[0].remaining, CombatConfig.ACID_TURNS - 2)
	assert_eq(_acid(resumed_standing)[0].remaining, _acid(uninterrupted)[0].remaining)
	assert_eq(RunSnapshot.capture(resumed_standing), RunSnapshot.capture(uninterrupted))


func test_spirit_partial_turn_round_trip() -> void:
	var source := _spawn_main(321, 1)
	_buy(source, [&"dash", &"run_and_gun"])
	source.turns.dash.cooldown = 2
	assert_true(source.attacks.try_ranged())
	var snap := RunSnapshot.capture(source)
	var target := _spawn_main(111, 1)
	assert_eq(RunSnapshot.restore(target, snap), OK)
	assert_eq(target.upgrades.level(&"run_and_gun"), 1)
	assert_eq(target.turns.action_points, 1)
	assert_false(target.attacks.try_melee())
	assert_eq(target.turns.dash.cooldown, 2)
	assert_true(target.movement.try_turn(Facing.turned_right(target.player.facing)))
	assert_eq(target.turns.dash.cooldown, 1)
	for bad in [-1, 5, "2", 1.5]:
		snap.dash_cooldown = bad
		assert_eq(RunSnapshot.restore(target, snap), ERR_INVALID_DATA)
	snap.dash_cooldown = 4
	snap.attacked_this_turn = 1
	assert_eq(RunSnapshot.restore(target, snap), ERR_INVALID_DATA)
	snap.attacked_this_turn = false
	snap.dash_used = true
	assert_eq(RunSnapshot.restore(target, snap), OK)
	target.turns.submit_action(TurnAction.wait())
	assert_eq(target.turns.dash.cooldown, 4)


func test_legacy_dash_utility_becomes_passive_discount() -> void:
	var main := _spawn_main(321, 1)
	_buy(main, [&"dash"])
	var snap := RunSnapshot.capture(main)
	for key in ["dash_cooldown", "dash_used", "attacked_this_turn"]:
		snap.erase(key)
	snap.utility = {"id": "dash", "cooldown": 3}
	assert_eq(RunSnapshot.restore(main, snap), OK)
	assert_true(main.utility.ability is ShoveAbility)
	assert_eq(main.utility.cooldown_remaining, 0)
	assert_eq(main.turns.dash.cooldown, 3)


func test_pre_pack_floor_resumes_and_keeps_legacy_placement_on_resave() -> void:
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/core/pre_pack_save.json"))
	var main := _spawn_main()
	assert_eq(main.resume_from(old), OK)
	var saved := RunSnapshot.capture(main)
	assert_false(saved.demon_packs)
	assert_false(saved.swarm_rooms)
	for row in old.enemies:
		if row.kind == "swarm":
			row.awake = true
	assert_eq(JSON.parse_string(JSON.stringify(saved.enemies)), old.enemies)
	var copy := _spawn_main()
	assert_eq(copy.resume_from(saved), OK)
	assert_eq(RunSnapshot.capture(copy), saved)


func test_pin_survives_reload_and_clears_both_marks_after_one_action() -> void:
	var main := _spawn_main()
	main.turns.action_points = 1
	main.turns.pinned = true
	var snap := RunSnapshot.capture(main)
	var copy := _spawn_main()
	assert_eq(copy.resume_from(snap), OK)
	assert_eq(copy.turns.action_points, 1)
	assert_true(copy.turns.pinned)
	var pip := copy.get_node("Hud/ActionPoints/Row").get_child(1)
	assert_eq(pip.modulate, KnightView.SNARE_COLOR)
	assert_true(pip.get_node("Slash").visible)
	assert_true(copy._knight.snare.visible)
	copy.turns.submit_action(TurnAction.turn())
	assert_false(copy._knight.snare.visible)
	assert_false(pip.get_node("Slash").visible)
	assert_eq(pip.modulate, Color.WHITE)
	snap.erase("pinned")
	assert_eq(copy.resume_from(snap), OK)
	assert_false(copy.turns.pinned)
	assert_eq(copy.turns.action_points, 1)


func test_freeze_purchase_frost_and_save_compatibility() -> void:
	var main := _spawn_main()
	var legacy := RunSnapshot.capture(main)
	legacy.skill_layout.erase("freeze")
	var copy := _spawn_main()
	assert_eq(copy.resume_from(legacy), OK)
	assert_true(copy.utility.ability is ShoveAbility)
	assert_eq(copy.enemies[0].frozen_turns, 0)
	var table := UpgradeTable.new(main.upgrades)
	table.unlock()
	main.currency.set_total(100)
	var parent := SkillLayout.requires_of(&"freeze")[0]
	assert_true(table.add(SkillLayout.requires_of(parent)[0]))
	assert_true(table.add(parent))
	assert_true(table.add(&"freeze"))
	assert_true(table.confirm(main.currency))
	assert_eq(main._action_buttons._utility_button.texture_normal.resource_path, FreezeAbility.ICON)
	var enemy: DamageableEntity = main.enemies[0]
	enemy.frozen_turns = 1
	main.utility.set_cooldown(3)
	var snap := RunSnapshot.capture(main)
	assert_eq(copy.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_true(copy.utility.ability is FreezeAbility)
	assert_eq(copy.utility.cooldown_remaining, 3)
	var restored: DamageableEntity = copy.enemies[0]
	assert_eq(restored.frozen_turns, 1)
	assert_true(copy._enemy_views[restored].get_node("Frost").visible)
	copy.turns.submit_action(TurnAction.wait())
	assert_false(copy._enemy_views[restored].get_node("Frost").visible)
	copy.upgrades.clear_purchases()
	copy._on_respecced()
	assert_true(copy.utility.ability is ShoveAbility)
	snap.enemies[0].frozen_turns = 3
	assert_eq(RunSnapshot.validate(snap), ERR_INVALID_DATA)


func test_freeze_front_target_skips_two_turns_and_delays_warning() -> void:
	var main := _spawn_main()
	_buy(main, [&"freeze"])
	var points: int = main.turns.action_points
	assert_false(main.utility.try_use())
	var front := Facing.cell_front(main.player.cell, main.player.facing)
	var enemy := Elite.new(front, main.floor_data.grid, main.player, TelegraphBoard.new())
	enemy.shove_immune = true
	main.attacks.add_target(enemy)
	main.turns.register_actor(enemy)
	assert_false(main.utility.try_use())
	assert_eq(main.turns.action_points, points)
	assert_eq(main.utility.cooldown_remaining, 0)
	enemy.shove_immune = false
	enemy.awake = true
	assert_true(enemy.attack.begin(front, [main.player.cell], 1, 0, 1))
	assert_true(main.utility.try_use())
	assert_eq(enemy.frozen_turns, 1)
	assert_eq(enemy.take_damage(1), 1)
	assert_eq(main.utility.cooldown_remaining, 4)
	assert_false(main.utility.try_use())
	main.turns.submit_action(TurnAction.wait())
	assert_eq(enemy.frozen_turns, 0)
	assert_true(enemy.attack.is_active())
	assert_eq(enemy.attack.to_dict().due, 3)
	main.turns.submit_action(TurnAction.wait())
	assert_false(enemy.attack.is_active())
	for remaining in [2, 1]:
		assert_eq(main.utility.cooldown_remaining, remaining)
		assert_false(main.utility.try_use())
		main.turns.submit_action(TurnAction.wait())
	assert_eq(main.utility.cooldown_remaining, 0)


func test_same_seed_freeze_replays_identically() -> void:
	var results := []
	for attempt in range(2):
		var main := _spawn_main(42)
		_buy(main, [&"freeze"])
		var enemy: DamageableEntity = main.enemies[0]
		main.player.cell = enemy.cell - Facing.offset(main.player.facing)
		assert_true(main.utility.try_use())
		var states := [RunSnapshot.capture(main).enemies]
		for turn in range(2):
			main.turns.submit_action(TurnAction.wait())
			states.append(RunSnapshot.capture(main).enemies)
		results.append(states)
	assert_eq(results[0], results[1])
