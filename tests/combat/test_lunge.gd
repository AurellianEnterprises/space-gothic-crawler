extends GutTest
## Unit, scene and snapshot tests for #275: Lunge utility ability.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)
const TOUGH_HP := 99


func _unit_setup(facing: Facing.Dir = Facing.Dir.EAST) -> Dictionary:
	var grid := GridMapData.new(Vector2i(11, 11), GridMapData.Cell.FLOOR)
	var player := PlayerState.new(Vector2i(5, 5), facing)
	var turns := TurnManager.new()
	var health := PlayerHealth.new()
	var upgrades := RunUpgrades.new(health)
	var attacks := PlayerAttacks.new(grid, player, turns)
	attacks.set_upgrades(upgrades)
	var utility := PlayerUtility.new(grid, player, turns, attacks)
	var lunge := LungeAbility.new(upgrades, turns)
	utility.equip(lunge)
	return {
		"grid": grid,
		"player": player,
		"turns": turns,
		"upgrades": upgrades,
		"attacks": attacks,
		"utility": utility,
		"lunge": lunge,
	}


func _scene(seed_value: int = 42, depth: int = 1) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	main._unregister_enemies()
	return {"viewport": viewport, "main": main}


func _clear_arena(main: Node2D, origin: Vector2i, facing: Facing.Dir = Facing.Dir.EAST) -> void:
	main.player.cell = origin
	main.player.facing = facing
	for enemy: DamageableEntity in main.enemies:
		enemy.cell = Vector2i(0, 0)
		enemy.awake = false
	for dy in range(-5, 6):
		for dx in range(-5, 6):
			var c := origin + Vector2i(dx, dy)
			if main.floor_data.grid.is_in_bounds(c):
				main.floor_data.grid.set_cell(c, GridMapData.Cell.FLOOR)
				main.floor_data.grid.cover.erase(c)
	main._refresh()


func _buy_lunge(main: Node2D) -> void:
	main.upgrades.apply_purchase([&"keen_edge", &"wide_sweep", &"lunge"] as Array[StringName])


func test_lunge_moves_up_to_two_tiles_in_every_facing_and_stops_at_blockers() -> void:
	for facing: Facing.Dir in Facing.Dir.values():
		var ctx := _unit_setup(facing)
		var player: PlayerState = ctx.player
		var utility: PlayerUtility = ctx.utility
		var step := Facing.offset(facing)
		assert_true(utility.try_use(), "facing %d" % facing)
		assert_eq(player.cell, Vector2i(5, 5) + step * 2, "moves 2 tiles")
		assert_eq(ctx.turns.get_turn(), 1, "lunge ends the turn")
		assert_eq(ctx.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)

	# Wall, closed door, pillar, crate and movement_blocker at tile 2 stop Lunge at tile 1.
	for blocker_kind in ["wall", "closed_door", "pillar", "crate", "movement_blocker"]:
		var ctx := _unit_setup(Facing.Dir.EAST)
		var grid: GridMapData = ctx.grid
		var blocked := Vector2i(7, 5)
		match blocker_kind:
			"wall":
				grid.set_cell(blocked, GridMapData.Cell.WALL)
			"closed_door":
				grid.set_cell(blocked, GridMapData.Cell.DOOR_CLOSED)
			"pillar":
				grid.cover[blocked] = GridMapData.Cover.PILLAR
			"crate":
				grid.cover[blocked] = GridMapData.Cover.CRATE
			"movement_blocker":
				grid.movement_blocker = blocked
		assert_true(ctx.utility.try_use(), blocker_kind)
		assert_eq(ctx.player.cell, Vector2i(6, 5), blocker_kind)

	# Open door and broken door allow lunging right through.
	for door_type in [GridMapData.Cell.DOOR_OPEN, GridMapData.Cell.DOOR_BROKEN]:
		var ctx := _unit_setup(Facing.Dir.EAST)
		ctx.grid.set_cell(Vector2i(6, 5), door_type)
		assert_true(ctx.utility.try_use())
		assert_eq(ctx.player.cell, Vector2i(7, 5))


func test_lunge_fails_without_spending_when_blocked_with_no_target() -> void:
	for blocker_kind in ["wall", "closed_door", "pillar", "crate", "movement_blocker"]:
		var ctx := _unit_setup(Facing.Dir.EAST)
		var grid: GridMapData = ctx.grid
		var blocked := Vector2i(6, 5)
		match blocker_kind:
			"wall":
				grid.set_cell(blocked, GridMapData.Cell.WALL)
			"closed_door":
				grid.set_cell(blocked, GridMapData.Cell.DOOR_CLOSED)
			"pillar":
				grid.cover[blocked] = GridMapData.Cover.PILLAR
			"crate":
				grid.cover[blocked] = GridMapData.Cover.CRATE
			"movement_blocker":
				grid.movement_blocker = blocked
		assert_false(ctx.utility.try_use(), blocker_kind)
		assert_eq(ctx.player.cell, Vector2i(5, 5), blocker_kind)
		assert_eq(ctx.turns.action_points, CombatConfig.PLAYER_ACTION_POINTS, blocker_kind)
		assert_eq(ctx.utility.cooldown_remaining, 0, blocker_kind)


func test_lunge_hits_first_enemy_once_at_each_distance_and_uses_melee_damage() -> void:
	# Distance 1 (adjacent): moves 0 tiles, hits first enemy once, ignores enemy behind it.
	var ctx1 := _unit_setup(Facing.Dir.EAST)
	ctx1.upgrades.apply_purchase([&"keen_edge"] as Array[StringName])
	var expected_damage: int = ctx1.upgrades.melee_damage()
	var front1 := DamageableEntity.new(Vector2i(6, 5), TOUGH_HP)
	var behind1 := DamageableEntity.new(Vector2i(7, 5), TOUGH_HP)
	ctx1.attacks.add_target(front1)
	ctx1.attacks.add_target(behind1)
	assert_true(ctx1.utility.try_use())
	assert_eq(ctx1.player.cell, Vector2i(5, 5))
	assert_eq(front1.hp, TOUGH_HP - expected_damage)
	assert_eq(behind1.hp, TOUGH_HP)

	# Distance 2 (in path): moves 1 tile, hits enemy at tile 2 once, ignores enemy at tile 3.
	var ctx2 := _unit_setup(Facing.Dir.EAST)
	var front2 := DamageableEntity.new(Vector2i(7, 5), TOUGH_HP)
	var behind2 := DamageableEntity.new(Vector2i(8, 5), TOUGH_HP)
	ctx2.attacks.add_target(front2)
	ctx2.attacks.add_target(behind2)
	assert_true(ctx2.utility.try_use())
	assert_eq(ctx2.player.cell, Vector2i(6, 5))
	assert_eq(front2.hp, TOUGH_HP - CombatConfig.MELEE_DAMAGE)
	assert_eq(behind2.hp, TOUGH_HP)

	# Distance 3 (directly ahead after moving 2 tiles): moves 2 tiles, hits enemy at tile 3 once.
	var ctx3 := _unit_setup(Facing.Dir.EAST)
	var front3 := DamageableEntity.new(Vector2i(8, 5), TOUGH_HP)
	ctx3.attacks.add_target(front3)
	assert_true(ctx3.utility.try_use())
	assert_eq(ctx3.player.cell, Vector2i(7, 5))
	assert_eq(front3.hp, TOUGH_HP - CombatConfig.MELEE_DAMAGE)

	# Distance 4: moves 2 tiles, does not hit enemy 2 tiles beyond landing cell.
	var ctx4 := _unit_setup(Facing.Dir.EAST)
	var far := DamageableEntity.new(Vector2i(9, 5), TOUGH_HP)
	ctx4.attacks.add_target(far)
	assert_true(ctx4.utility.try_use())
	assert_eq(ctx4.player.cell, Vector2i(7, 5))
	assert_eq(far.hp, TOUGH_HP)

	# Dead enemy on tile 1 does not block movement.
	var ctx5 := _unit_setup(Facing.Dir.EAST)
	var corpse := DamageableEntity.new(Vector2i(6, 5), 1)
	corpse.take_damage(1)
	ctx5.attacks.add_target(corpse)
	assert_true(ctx5.utility.try_use())
	assert_eq(ctx5.player.cell, Vector2i(7, 5))


func test_lunge_respects_three_turn_cooldown() -> void:
	var ctx := _unit_setup(Facing.Dir.EAST)
	var utility: PlayerUtility = ctx.utility
	var turns: TurnManager = ctx.turns

	assert_true(utility.try_use())
	assert_eq(turns.get_turn(), 1)
	assert_eq(utility.cooldown_remaining, LungeAbility.COOLDOWN)
	assert_false(utility.try_use(), "cannot use while on cooldown")

	# Three subsequent turns tick cooldown 3 -> 2 -> 1 -> 0.
	for remaining in [3, 2, 1]:
		assert_eq(utility.cooldown_remaining, remaining)
		assert_false(utility.try_use())
		assert_eq(turns.action_points, CombatConfig.PLAYER_ACTION_POINTS)
		turns.submit_action(TurnAction.wait())
	assert_eq(utility.cooldown_remaining, 0)
	assert_true(utility.try_use())
	assert_eq(utility.cooldown_remaining, LungeAbility.COOLDOWN)


func test_lunge_applies_hazards_pickups_and_elevator_in_scene() -> void:
	# 1. Active hazard mid-lunge damages knight, potion on tile 2 is picked up, enemy at tile 3 is hit.
	var ctx := _scene()
	var main: Node2D = ctx.main
	var origin := Vector2i(8, 8)
	_clear_arena(main, origin, Facing.Dir.EAST)
	_buy_lunge(main)
	assert_true(main.utility.ability is LungeAbility)
	assert_eq(main._action_buttons._utility_button.texture_normal.resource_path, LungeAbility.ICON)

	var hp_before: int = main.health.half_hearts
	var on_offset := CombatConfig.HAZARD_OFF_TURNS + CombatConfig.HAZARD_WARN_TURNS
	main.hazard_field.add(ElectricFloor.new([origin + Vector2i(1, 0)], on_offset))
	main.potions.assign([HealingPotion.new(origin + Vector2i(2, 0))])
	main.has_potion = false
	var target := DamageableEntity.new(origin + Vector2i(3, 0), TOUGH_HP)
	main.attacks.add_target(target)
	var noise_before: int = main.get_node("World/NoiseEffects").get_child_count()

	assert_true(main.utility.try_use())
	assert_eq(main.player.cell, origin + Vector2i(2, 0))
	assert_eq(main.health.half_hearts, hp_before - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_true(main.has_potion, "picked up potion along lunge path")
	assert_eq(target.hp, TOUGH_HP - main.upgrades.melee_damage(), "struck enemy ahead after lunge")
	assert_eq(main.get_node("World/NoiseEffects").get_child_count(), noise_before, "lunge is silent")

	# 1b. Active vacuum breach adjacent to tile 1 pulls knight and stops lunge early without hitting ahead.
	var ctx_breach := _scene()
	var main_b: Node2D = ctx_breach.main
	_clear_arena(main_b, origin, Facing.Dir.EAST)
	_buy_lunge(main_b)
	main_b.hazard_field.add(VacuumBreach.new(origin + Vector2i(1, 1), on_offset))
	var breach_target := DamageableEntity.new(origin + Vector2i(3, 0), TOUGH_HP)
	main_b.attacks.add_target(breach_target)
	assert_true(main_b.utility.try_use())
	assert_eq(main_b.player.cell, origin + Vector2i(1, 1), "pulled into breach and stopped")
	assert_eq(breach_target.hp, TOUGH_HP, "pulled knight does not strike past breach")

	# 2. Lethal hazard on tile 1 stops lunge before tile 2 and does not hit enemy ahead.
	var ctx2 := _scene()
	var main2: Node2D = ctx2.main
	_clear_arena(main2, origin, Facing.Dir.EAST)
	_buy_lunge(main2)
	main2.health.restore(1, main2.health.max_half_hearts, false)
	main2.hazard_field.add(ElectricFloor.new([origin + Vector2i(1, 0)], on_offset))
	var survivor := DamageableEntity.new(origin + Vector2i(2, 0), TOUGH_HP)
	main2.attacks.add_target(survivor)
	assert_true(main2.utility.try_use())
	assert_false(main2.health.is_alive())
	assert_eq(main2.player.cell, origin + Vector2i(1, 0))
	assert_eq(survivor.hp, TOUGH_HP, "dead knight does not strike after fatal hazard")

	# 3. Stepping onto the elevator during lunge stops on it and opens the elevator popup.
	var ctx3 := _scene()
	var main3: Node2D = ctx3.main
	var elev: Vector2i = main3.floor_data.elevator_cell
	_clear_arena(main3, elev + Vector2i(-2, 0), Facing.Dir.EAST)
	_buy_lunge(main3)
	assert_true(main3.utility.try_use())
	assert_eq(main3.player.cell, elev)
	assert_true(main3._elevator_popup.visible, "elevator confirmation opens on lunge entry")

	# Cancelling elevator and lunging in place against an adjacent enemy does NOT reopen popup.
	main3._elevator_popup.hide()
	main3._cancel_elevator()
	main3.utility.set_cooldown(0)
	var guard := DamageableEntity.new(elev + Vector2i(1, 0), TOUGH_HP)
	main3.attacks.add_target(guard)
	assert_true(main3.utility.try_use())
	assert_eq(main3.player.cell, elev)
	assert_eq(guard.hp, TOUGH_HP - main3.upgrades.melee_damage())
	assert_false(main3._elevator_popup.visible, "in-place lunge hit does not reopen elevator")


func test_lunge_save_restore_legacy_layout_respec_and_freeze_coexistence() -> void:
	var main: Node2D = _scene(7).main
	var legacy := RunSnapshot.capture(main)
	assert_true(legacy.skill_layout.erase("lunge"))
	var copy: Node2D = _scene(7).main
	assert_eq(copy.resume_from(legacy), OK)
	assert_true(copy.utility.ability is ShoveAbility)
	assert_eq(copy.upgrades.level(&"lunge"), 0)

	# Buy Lunge through UpgradeTable and verify icon, floor descent, and JSON save round-trip.
	var table := UpgradeTable.new(main.upgrades)
	table.unlock()
	main.currency.set_total(100)
	var parent := SkillLayout.requires_of(&"lunge")[0]
	assert_true(table.add(SkillLayout.requires_of(parent)[0]))
	assert_true(table.add(parent))
	assert_true(table.add(&"lunge"))
	assert_true(table.confirm(main.currency))
	assert_true(main.utility.ability is LungeAbility)
	assert_eq(main._action_buttons._utility_button.texture_normal.resource_path, LungeAbility.ICON)

	main.utility.set_cooldown(2)
	var snap := RunSnapshot.capture(main)
	assert_eq(snap.utility.id, "lunge")
	assert_eq(copy.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_true(copy.utility.ability is LungeAbility)
	assert_eq(copy.utility.cooldown_remaining, 2)
	assert_eq(copy._action_buttons._utility_button.texture_normal.resource_path, LungeAbility.ICON)
	assert_eq(RunSnapshot.capture(copy), snap)

	# Descending a floor keeps Lunge equipped.
	copy._descend()
	assert_true(copy.utility.ability is LungeAbility)

	# Buying Freeze while owning Lunge switches to Freeze, and save/restore remembers which is active.
	copy.upgrades.apply_purchase([&"freeze"] as Array[StringName])
	assert_true(copy.utility.ability is FreezeAbility)
	var both_freeze := RunSnapshot.capture(copy)
	var restored_freeze: Node2D = _scene(7).main
	assert_eq(restored_freeze.resume_from(JSON.parse_string(JSON.stringify(both_freeze))), OK)
	assert_true(restored_freeze.utility.ability is FreezeAbility)

	# Respec returns the utility slot to Shove.
	restored_freeze.upgrades.clear_purchases()
	restored_freeze._on_respecced()
	assert_true(restored_freeze.utility.ability is ShoveAbility)

	# Validation rejects mismatched utility id vs owned upgrades.
	var no_upgrade := snap.duplicate(true)
	no_upgrade.upgrades.erase("lunge")
	assert_eq(RunSnapshot.validate(no_upgrade), ERR_INVALID_DATA)
	# #305: Shove can be equipped again alongside Lunge, so such a save is valid.
	var shove_with_lunge := snap.duplicate(true)
	shove_with_lunge.utility.id = "shove"
	assert_eq(RunSnapshot.validate(shove_with_lunge), OK)


func test_same_seed_lunge_replays_identically() -> void:
	var results := []
	for _run in range(2):
		var main: Node2D = _scene(42).main
		_buy_lunge(main)
		var origin := Vector2i(8, 8)
		_clear_arena(main, origin, Facing.Dir.EAST)
		var target := DamageableEntity.new(origin + Vector2i(3, 0), TOUGH_HP)
		main.attacks.add_target(target)
		assert_true(main.utility.try_use())
		main.turns.submit_action(TurnAction.wait())
		results.append([main.player.cell, target.hp, main.utility.cooldown_remaining, RunSnapshot.capture(main)])
	assert_eq(results[0], results[1])
