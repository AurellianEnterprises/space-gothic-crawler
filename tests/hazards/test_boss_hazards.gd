extends GutTest
## Tests for issue #279: Final Boss lane strip, Warden vent, allied enemy routing
## around/through boss hazards, and snapshot save/restore.


func _open_grid(size: Vector2i = Vector2i(9, 9)) -> GridMapData:
	return GridMapData.new(size, GridMapData.Cell.FLOOR)


func _corridor_grid(length: int = 6) -> GridMapData:
	var grid := GridMapData.new(Vector2i(length, 3), GridMapData.Cell.WALL)
	for x in length:
		grid.set_cell(Vector2i(x, 1), GridMapData.Cell.FLOOR)
	return grid


func _scene(seed_value: int = 42, depth: int = 1) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func _boss_hazards(main: Node2D) -> Array[Hazard]:
	return main.hazard_field.hazards.filter(func(h: Hazard) -> bool: return h is BossHazard)


func test_boss_lane_leaves_hazard_that_damages_knight_and_allies_but_spares_boss() -> void:
	var main := _scene(42, CombatConfig.BOSS_FLOOR)
	var boss: FinalBoss = null
	for enemy in main.enemies:
		if enemy is FinalBoss:
			boss = enemy
			break
	assert_not_null(boss)
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy != boss:
			enemy.take_damage(99)

	# Clear a clean line in the beacon room: boss at origin, ally at +1, knight at +3.
	var room := BossSpawner.beacon_room(main.floor_data)
	var origin := room.position
	for dx in range(0, 5):
		main.floor_data.grid.set_cell(origin + Vector2i(dx, 0), GridMapData.Cell.FLOOR)
	boss.cell = origin
	boss.facing = Facing.Dir.EAST
	boss.awake = true
	boss.offer_on_sight = false
	main.offer_resolved = true
	main.player.cell = origin + Vector2i(3, 0)

	var ally := BasicDemon.new(origin + Vector2i(1, 0), main.floor_data.grid, main.player)
	ally.awake = true
	ally.frozen_turns = 10
	main.register_enemy(ally, DemonView.new())
	var ally_hp := ally.hp
	var knight_hp: int = main.health.half_hearts
	var boss_hp := boss.hp

	# Turn 1: boss telegraphs its lane shot in red; no boss hazard exists yet.
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(boss.attack.is_active())
	assert_true(main.telegraph_board.active_cells().has(main.player.cell))
	assert_true(_boss_hazards(main).is_empty())

	# Turn 2: knight stays in the lane. Lane shot resolves (separate knight shot, no extra strip
	# tick on the spawn turn) and leaves a 2-turn burning strip on the floor.
	var knight_damage_per_turn: Array[int] = []
	var ally_damage_per_turn: Array[int] = []
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_false(boss.attack.is_active())
	knight_damage_per_turn.append(knight_hp - main.health.half_hearts)
	ally_damage_per_turn.append(ally_hp - ally.hp)
	assert_eq(boss.hp, boss_hp)
	var active := _boss_hazards(main)
	assert_eq(active.size(), 1)
	var strip: BossHazard = active[0] as BossHazard
	assert_eq(strip.kind, BossHazard.Kind.BOSS_LANE)
	assert_eq(strip.remaining, CombatConfig.BOSS_LANE_HAZARD_TURNS)
	assert_true(strip.affects_enemies)
	assert_true(strip.cells.has(origin + Vector2i(1, 0)))
	assert_true(strip.cells.has(origin + Vector2i(3, 0)))
	# Visual equivalent: HazardView renders sprites for the strip.
	assert_gt(main.get_node("World/HazardView").get_child_count(), 0)

	# Turn 3 (strip tick 1, remaining 2 -> 1): even if the boss stands on its own strip it stays
	# immune, while both stationary knight and surviving ally take strip tick 1.
	boss.cell = origin + Vector2i(2, 0)
	boss.frozen_turns = 1
	assert_true(strip.cells.has(boss.cell))
	var boss_hp_before := boss.hp
	var knight_hp_before: int = main.health.half_hearts
	var ally_hp_before := ally.hp
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_eq(boss.cell, origin + Vector2i(2, 0))
	assert_eq(boss.hp, boss_hp_before, "Final Boss is immune to its own lane strip")
	knight_damage_per_turn.append(knight_hp_before - main.health.half_hearts)
	ally_damage_per_turn.append(ally_hp_before - ally.hp)
	assert_eq(strip.remaining, 1)

	# Turn 4 (strip tick 2, remaining 1 -> 0, expires): keep knight and ally in place on the strip.
	main.health.heal(CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS)
	var knight_hp_turn4: int = main.health.half_hearts
	var ally_hp_turn4 := ally.hp
	boss.attack.cancel()
	# Move boss out of lane alignment so it doesn't fire a second lane on Turn 4-5.
	boss.cell = origin + Vector2i(0, 1)
	boss.frozen_turns = 2
	assert_true(main.turns.submit_action(TurnAction.wait()))
	knight_damage_per_turn.append(knight_hp_turn4 - main.health.half_hearts)
	ally_damage_per_turn.append(ally_hp_turn4 - ally.hp)
	assert_true(_boss_hazards(main).is_empty(), "boss lane strip expires after 2 turns")

	# Turn 5 (post-expiry): stationary knight and ally take no further strip damage.
	var knight_hp_turn5: int = main.health.half_hearts
	var ally_hp_turn5 := ally.hp
	assert_true(main.turns.submit_action(TurnAction.wait()))
	knight_damage_per_turn.append(knight_hp_turn5 - main.health.half_hearts)
	ally_damage_per_turn.append(ally_hp_turn5 - ally.hp)

	assert_true(ally.is_alive(), "surviving ally remains alive across both strip ticks")
	assert_eq(
		knight_damage_per_turn,
		[
			CombatConfig.BOSS_LANE_DAMAGE_HALF_HEARTS,
			CombatConfig.HAZARD_DAMAGE_HALF_HEARTS,
			CombatConfig.HAZARD_DAMAGE_HALF_HEARTS,
			0,
		],
		"knight takes separate lane shot on resolve plus exactly 2 strip ticks"
	)
	assert_eq(
		ally_damage_per_turn,
		[0, CombatConfig.HAZARD_ENEMY_DAMAGE, CombatConfig.HAZARD_ENEMY_DAMAGE, 0],
		"stationary ally takes exactly 2 strip ticks from spawn through expiry"
	)


func test_warden_vent_damages_knight_and_allies_and_currency_guard_never_vents() -> void:
	var main := _scene(42, 1)
	var w_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if w_enc != null and w_enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(w_enc, false)
	var warden: Miniboss = null
	for enemy in main.enemies:
		if enemy is Miniboss and not enemy.guards_currency:
			warden = enemy
			break
	assert_not_null(warden)
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy != warden:
			enemy.take_damage(99)

	var room: Rect2i = main.floor_data.upgrade_table_room
	var center := room.position + Vector2i(1, 1)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			main.floor_data.grid.set_cell(center + Vector2i(dx, dy), GridMapData.Cell.FLOOR)
	warden.cell = center
	warden.facing = Facing.Dir.SOUTH
	warden.awake = true
	# Park knight at a diagonal neighbor of the Warden (outside its 3-cell south slam arc,
	# inside its 8-cell vent ring).
	var knight_spot := center + Vector2i(-1, -1)
	var ally_spot := center + Vector2i(1, -1)
	main.player.cell = knight_spot
	var ally := BasicDemon.new(ally_spot, main.floor_data.grid, main.player)
	ally.awake = true
	ally.frozen_turns = 20
	main.register_enemy(ally, DemonView.new())

	# Advance turns until the Warden telegraphs its vent. Keep Warden anchored and knight out of
	# slam arc by waiting until the vent timer fires.
	var vented := false
	for _i in CombatConfig.MINIBOSS_VENT_EVERY_N_TURNS + 3:
		warden.cell = center
		warden.facing = Facing.Dir.SOUTH
		main.player.cell = knight_spot
		ally.cell = ally_spot
		assert_true(main.turns.submit_action(TurnAction.wait()))
		if warden.attack.is_active() and main.telegraph_board.active_cells().has(knight_spot):
			vented = true
			break
	assert_true(vented, "Warden must telegraph its surrounding vent every few turns")
	assert_true(main.telegraph_board.active_cells().has(ally_spot))

	var knight_hp: int = main.health.half_hearts
	var ally_hp := ally.hp
	var warden_hp := warden.hp
	var knight_damage_per_turn: Array[int] = []
	var ally_damage_per_turn: Array[int] = []

	# Spawn turn: vent resolves into a 1-turn BossHazard without dealing an extra spawn-turn tick.
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_false(warden.attack.is_active())
	knight_damage_per_turn.append(knight_hp - main.health.half_hearts)
	ally_damage_per_turn.append(ally_hp - ally.hp)
	assert_eq(warden.hp, warden_hp)
	var vents := _boss_hazards(main)
	assert_eq(vents.size(), 1)
	var vent: BossHazard = vents[0] as BossHazard
	assert_eq(vent.kind, BossHazard.Kind.WARDEN_VENT)
	assert_eq(vent.remaining, CombatConfig.WARDEN_VENT_HAZARD_TURNS)
	assert_gt(main.get_node("World/HazardView").get_child_count(), 0)

	# Active/expiry turn (remaining 1 -> 0): keep BOTH knight and surviving ally in place on the
	# vent while Warden stands on another vent tile to verify immunity.
	var warden_vent_tile := center + Vector2i(0, 1)
	assert_true(vent.cells.has(warden_vent_tile))
	warden.cell = warden_vent_tile
	warden.frozen_turns = 2
	var warden_hp_before := warden.hp
	var knight_hp_before: int = main.health.half_hearts
	var ally_hp_before := ally.hp
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_eq(warden.cell, warden_vent_tile)
	assert_eq(warden.hp, warden_hp_before, "Warden is immune to its own vent")
	knight_damage_per_turn.append(knight_hp_before - main.health.half_hearts)
	ally_damage_per_turn.append(ally_hp_before - ally.hp)
	assert_true(_boss_hazards(main).is_empty(), "Warden vent expires after 1 turn")

	# Post-expiry turn: stationary knight and ally take no further vent damage.
	var knight_hp_after: int = main.health.half_hearts
	var ally_hp_after := ally.hp
	assert_true(main.turns.submit_action(TurnAction.wait()))
	knight_damage_per_turn.append(knight_hp_after - main.health.half_hearts)
	ally_damage_per_turn.append(ally_hp_after - ally.hp)

	assert_true(ally.is_alive(), "surviving ally remains alive across the 1-turn vent")
	assert_eq(
		knight_damage_per_turn,
		[0, CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, 0],
		"stationary knight takes exactly 1 vent tick from spawn through expiry"
	)
	assert_eq(
		ally_damage_per_turn,
		[0, CombatConfig.HAZARD_ENEMY_DAMAGE, 0],
		"stationary ally takes exactly 1 vent tick from spawn through expiry"
	)

	# Currency-room guards never telegraph or trigger a vent.
	var guard_grid := _open_grid(Vector2i(7, 7))
	var guard_player := PlayerState.new(Vector2i(1, 1))
	var guard_board := TelegraphBoard.new()
	var guard := Miniboss.new(Vector2i(3, 3), guard_grid, guard_player, guard_board, Rect2i(1, 1, 5, 5))
	guard.guards_currency = true
	guard.awake = true
	var guard_vents := []
	guard.vent_triggered.connect(func(cells: Array[Vector2i]) -> void: guard_vents.append(cells))
	for turn in range(1, CombatConfig.MINIBOSS_VENT_EVERY_N_TURNS * 3 + 2):
		guard.cell = Vector2i(3, 3)
		guard.take_turn(turn)
		assert_false(guard.attack.is_active(), "currency guard must not telegraph a vent")
	assert_true(guard_vents.is_empty(), "currency guard must never trigger a vent")


func test_allied_enemy_detours_around_boss_hazard_when_safe_route_exists() -> void:
	var grid := _open_grid(Vector2i(7, 7))
	var field := HazardField.new()
	grid.hazard_blocks_enemy = field.blocks_enemy
	grid.hard_hazard_blocks_enemy = field.hard_blocks_enemy
	var player := PlayerState.new(Vector2i(1, 3))
	var hazard_cell := Vector2i(2, 3)
	field.add(BossHazard.new([hazard_cell], BossHazard.Kind.BOSS_LANE, 2))

	# BasicDemon detours around the boss lane strip when an open detour exists.
	var demon := BasicDemon.new(Vector2i(3, 3), grid, player)
	demon.awake = true
	demon.take_turn(1)
	assert_ne(demon.cell, hazard_cell)
	assert_eq(demon.cell, Vector2i(3, 2))

	# Elite also detours around the boss hazard when a safe route exists.
	var board := TelegraphBoard.new()
	var elite := Elite.new(Vector2i(3, 3), grid, player, board)
	elite.awake = true
	elite.take_turn(1)
	assert_ne(elite.cell, hazard_cell)
	assert_ne(elite.cell, Vector2i(3, 3))

	# SwarmUnit also detours around the boss hazard when a safe route exists.
	var swarm := SwarmUnit.new(Vector2i(3, 3), grid, player)
	swarm.awake = true
	swarm.take_turn(1)
	assert_ne(swarm.cell, hazard_cell)
	assert_ne(swarm.cell, Vector2i(3, 3))


func test_allied_enemy_crosses_boss_hazard_and_takes_damage_when_only_route() -> void:
	var grid := _corridor_grid(6)
	var field := HazardField.new()
	grid.hazard_blocks_enemy = field.blocks_enemy
	grid.hard_hazard_blocks_enemy = field.hard_blocks_enemy
	var player := PlayerState.new(Vector2i(0, 1))
	var hazard_cell := Vector2i(2, 1)

	# BasicDemon crosses a boss lane strip blocking the only corridor and takes damage.
	field.add(BossHazard.new([hazard_cell], BossHazard.Kind.BOSS_LANE, 2))
	var demon := BasicDemon.new(Vector2i(3, 1), grid, player)
	demon.awake = true
	var hp_before := demon.hp
	demon.take_turn(1)
	assert_eq(demon.cell, hazard_cell, "demon must step into boss hazard when it is the only route")
	field.advance(player, [demon], func(_d: int, _c: Vector2i) -> void: pass)
	assert_eq(demon.hp, hp_before - CombatConfig.HAZARD_ENEMY_DAMAGE)

	# Elite crosses a Warden vent blocking the only corridor and takes damage.
	field.clear()
	field.add(BossHazard.new([hazard_cell], BossHazard.Kind.WARDEN_VENT, 1))
	var board := TelegraphBoard.new()
	var elite := Elite.new(Vector2i(3, 1), grid, player, board)
	elite.awake = true
	var elite_hp := elite.hp
	elite.take_turn(1)
	assert_eq(elite.cell, hazard_cell, "elite must cross boss hazard when it is the only route")
	field.advance(player, [elite], func(_d: int, _c: Vector2i) -> void: pass)
	assert_eq(elite.hp, elite_hp - CombatConfig.HAZARD_ENEMY_DAMAGE)

	# SwarmUnit crosses a 2-tile boss hazard in a corridor and takes damage.
	field.clear()
	field.add(BossHazard.new([Vector2i(2, 1), Vector2i(3, 1)], BossHazard.Kind.BOSS_LANE, 2))
	var swarm := SwarmUnit.new(Vector2i(4, 1), grid, player)
	swarm.awake = true
	swarm.take_turn(1)
	assert_eq(swarm.cell, Vector2i(2, 1))
	field.advance(player, [swarm], func(_d: int, _c: Vector2i) -> void: pass)
	assert_false(swarm.is_alive(), "1-HP swarm unit dies to boss hazard damage")

	# RushCrawler walks onto boss hazard when it is the only path toward the knight.
	field.clear()
	field.add(BossHazard.new([Vector2i(3, 1)], BossHazard.Kind.BOSS_LANE, 2))
	var rush := RushCrawler.new(Vector2i(4, 1), grid, player, board)
	rush.awake = true
	rush.take_turn(1)
	assert_eq(rush.cell, Vector2i(3, 1))

	# RangedUnit walks onto boss hazard when closing distance through the only corridor.
	field.clear()
	var long_corridor := _corridor_grid(8)
	long_corridor.hazard_blocks_enemy = field.blocks_enemy
	long_corridor.hard_hazard_blocks_enemy = field.hard_blocks_enemy
	field.add(BossHazard.new([Vector2i(5, 1)], BossHazard.Kind.BOSS_LANE, 2))
	var ranged := RangedUnit.new(Vector2i(6, 1), long_corridor, player, board)
	ranged.awake = true
	ranged.take_turn(1)
	assert_eq(ranged.cell, Vector2i(5, 1))


func test_ordinary_floor_hazard_still_makes_enemies_wait_when_no_safe_path() -> void:
	var grid := _corridor_grid(6)
	var field := HazardField.new()
	grid.hazard_blocks_enemy = field.blocks_enemy
	grid.hard_hazard_blocks_enemy = field.hard_blocks_enemy
	var player := PlayerState.new(Vector2i(0, 1))
	var start := Vector2i(3, 1)
	var blocked_cell := Vector2i(2, 1)
	var demon := BasicDemon.new(start, grid, player)
	demon.awake = true

	# Live electric strip: waits.
	field.add(ElectricFloor.new([blocked_cell], 3))
	demon.take_turn(1)
	assert_eq(demon.cell, start)

	# Spikes: waits.
	field.clear()
	field.add(SpikeTrap.new(blocked_cell))
	demon.take_turn(2)
	assert_eq(demon.cell, start)

	# Both an ordinary floor hazard AND a boss hazard on the same tile: ordinary hazard still blocks.
	field.add(BossHazard.new([blocked_cell], BossHazard.Kind.BOSS_LANE, 2))
	demon.take_turn(3)
	assert_eq(demon.cell, start)
	assert_eq(demon.hp, CombatConfig.BASIC_DEMON_HP)

	# Acid pool still spares enemies and does not block them.
	field.clear()
	field.add(AcidPool.new(blocked_cell))
	demon.take_turn(4)
	assert_eq(demon.cell, blocked_cell)
	field.advance(player, [demon], func(_d: int, _c: Vector2i) -> void: pass)
	assert_eq(demon.hp, CombatConfig.BASIC_DEMON_HP)


func test_save_and_restore_preserves_boss_hazards_and_warden_vent_state() -> void:
	# 1. Final Boss lane strip round-trips cleanly on floor 10 (including mid-turn step_hit).
	var boss_main := _scene(42, CombatConfig.BOSS_FLOOR)
	var room := BossSpawner.beacon_room(boss_main.floor_data)
	var c1 := room.position
	var c2 := room.position + Vector2i.RIGHT
	boss_main.floor_data.grid.set_cell(c1, GridMapData.Cell.FLOOR)
	boss_main.floor_data.grid.set_cell(c2, GridMapData.Cell.FLOOR)
	var lane := BossHazard.new([c1, c2], BossHazard.Kind.BOSS_LANE, 2)
	boss_main.add_hazard(lane)
	boss_main.hazard_field.mark_step_hit(lane, c1)

	var boss_snap := RunSnapshot.capture(boss_main)
	assert_true(boss_snap.has("boss_hazards"))
	assert_eq(boss_snap.boss_hazards.size(), 1)
	assert_eq(boss_snap.boss_hazards[0].kind, "boss_lane")
	assert_eq(boss_snap.boss_hazards[0].remaining, 2)
	assert_eq(boss_snap.boss_hazards[0].step_hit, [c1.x, c1.y])

	var boss_restored := _scene(1, 1)
	assert_eq(boss_restored.resume_from(JSON.parse_string(JSON.stringify(boss_snap))), OK)
	assert_eq(RunSnapshot.capture(boss_restored), boss_snap)
	var restored_hazards := _boss_hazards(boss_restored)
	assert_eq(restored_hazards.size(), 1)
	assert_true(boss_restored.hazard_field.was_step_hit(restored_hazards[0], c1))

	# 2. Warden vent warning + active vent round-trip cleanly on floor 1.
	var warden_main := _scene(42, 1)
	var w_enc: MinibossEncounter = warden_main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if w_enc != null and w_enc.state == MinibossEncounter.State.PENDING:
		warden_main._begin_miniboss_encounter(w_enc, false)
	var warden: Miniboss = null
	for enemy in warden_main.enemies:
		if enemy is Miniboss and not enemy.guards_currency:
			warden = enemy
			break
	assert_not_null(warden)
	var w_room: Rect2i = warden_main.floor_data.upgrade_table_room
	var w_center := w_room.position + Vector2i(1, 1)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			warden_main.floor_data.grid.set_cell(w_center + Vector2i(dx, dy), GridMapData.Cell.FLOOR)
	warden.cell = w_center
	warden.awake = true
	var safe_tile := w_center + Vector2i(-1, -1)
	warden_main.player.cell = safe_tile
	for enemy: DamageableEntity in warden_main.enemies.duplicate():
		if enemy != warden:
			enemy.take_damage(99)

	for _i in CombatConfig.MINIBOSS_VENT_EVERY_N_TURNS + 3:
		warden.cell = w_center
		warden.facing = Facing.Dir.SOUTH
		warden_main.player.cell = safe_tile
		assert_true(warden_main.turns.submit_action(TurnAction.wait()))
		if warden.attack.is_active() and warden_main.telegraph_board.active_cells().has(safe_tile):
			break
	var warn_snap := RunSnapshot.capture(warden_main)
	var warn_restored := _scene(1, 1)
	assert_eq(warn_restored.resume_from(JSON.parse_string(JSON.stringify(warn_snap))), OK)
	assert_eq(RunSnapshot.capture(warn_restored), warn_snap)

	# Advancing both scenes resolves the vent identically and creates identical saved BossHazards.
	assert_true(warden_main.turns.submit_action(TurnAction.wait()))
	assert_true(warn_restored.turns.submit_action(TurnAction.wait()))
	var active_snap := RunSnapshot.capture(warden_main)
	assert_eq(RunSnapshot.capture(warn_restored), active_snap)
	assert_true(active_snap.has("boss_hazards"))
	assert_eq(active_snap.boss_hazards[0].kind, "warden_vent")
	assert_eq(active_snap.boss_hazards[0].remaining, 1)

	# Reloading with the active 1-turn vent and advancing one turn deals the 1 vent tick and expires.
	var active_restored := _scene(1, 1)
	assert_eq(active_restored.resume_from(JSON.parse_string(JSON.stringify(active_snap))), OK)
	var hp_before_tick: int = active_restored.health.half_hearts
	assert_true(warden_main.turns.submit_action(TurnAction.wait()))
	assert_true(active_restored.turns.submit_action(TurnAction.wait()))
	assert_eq(active_restored.health.half_hearts, hp_before_tick - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_true(_boss_hazards(active_restored).is_empty())
	assert_eq(RunSnapshot.capture(active_restored), RunSnapshot.capture(warden_main))

	# 3. Older snapshots without boss_hazards / next_vent_turn still load cleanly.
	var legacy := active_snap.duplicate(true)
	legacy.erase("boss_hazards")
	for row: Dictionary in legacy.enemies:
		row.erase("next_vent_turn")
		row.erase("vent_warning")
	var legacy_target := _scene(1, 1)
	assert_eq(legacy_target.resume_from(legacy), OK)
	assert_true(_boss_hazards(legacy_target).is_empty())

	# 4. Invalid boss_hazards payloads are rejected cleanly.
	var bad_floor := active_snap.duplicate(true)
	bad_floor.boss_hazards[0].kind = "boss_lane"
	assert_eq(RunSnapshot.validate(bad_floor), ERR_INVALID_DATA, "boss_lane invalid on floor 1")

	var bad_remaining := boss_snap.duplicate(true)
	bad_remaining.boss_hazards[0].remaining = CombatConfig.BOSS_LANE_HAZARD_TURNS + 1
	assert_eq(RunSnapshot.validate(bad_remaining), ERR_INVALID_DATA)

	var bad_kind := boss_snap.duplicate(true)
	bad_kind.boss_hazards[0].kind = "unknown"
	assert_eq(RunSnapshot.validate(bad_kind), ERR_INVALID_DATA)

	var bad_step_hit := boss_snap.duplicate(true)
	bad_step_hit.boss_hazards[0].step_hit = [0, 0]
	assert_eq(RunSnapshot.validate(bad_step_hit), ERR_INVALID_DATA)


func test_same_seed_gives_identical_boss_hazard_and_ally_routing() -> void:
	var run_once := func() -> Array:
		var main := _scene(42, CombatConfig.BOSS_FLOOR)
		var boss: FinalBoss = null
		for enemy in main.enemies:
			if enemy is FinalBoss:
				boss = enemy
				break
		for enemy: DamageableEntity in main.enemies.duplicate():
			if enemy != boss:
				enemy.take_damage(99)
		var room := BossSpawner.beacon_room(main.floor_data)
		var origin := room.position
		for dx in range(0, 5):
			main.floor_data.grid.set_cell(origin + Vector2i(dx, 0), GridMapData.Cell.FLOOR)
		boss.cell = origin
		boss.facing = Facing.Dir.EAST
		boss.awake = true
		boss.offer_on_sight = false
		main.offer_resolved = true
		main.player.cell = origin + Vector2i(3, 0)
		var ally := BasicDemon.new(origin + Vector2i(1, 0), main.floor_data.grid, main.player)
		ally.awake = true
		main.register_enemy(ally, DemonView.new())
		var trace := []
		for _i in 4:
			main.turns.submit_action(TurnAction.wait())
			var h_info := []
			for h: BossHazard in _boss_hazards(main):
				h_info.append([h.kind, h.cells.duplicate(), h.remaining])
			trace.append([boss.cell, ally.cell, ally.hp, main.health.half_hearts, h_info])
		return trace

	assert_eq(run_once.call(), run_once.call())


func test_fresh_boss_hazard_ticks_exact_duration_for_stationary_occupants() -> void:
	var grid := _open_grid(Vector2i(5, 5))
	var cell := Vector2i(2, 2)

	# Fresh 1-turn Warden vent: 0 on spawn pass, 1 on active/expiry pass, 0 after expiry.
	var vent_field := HazardField.new()
	var vent_player := PlayerState.new(cell)
	var vent_ally := BasicDemon.new(cell, grid, vent_player)
	vent_field.add(BossHazard.new([cell], BossHazard.Kind.WARDEN_VENT, -1, true))
	var vent_knight_hits: Array[int] = []
	var vent_ally_hits: Array[int] = []
	for _pass in 3:
		var k_dmg := [0]
		var ally_before := vent_ally.hp
		vent_field.advance(vent_player, [vent_ally], func(d: int, _c: Vector2i) -> void: k_dmg[0] += d)
		vent_knight_hits.append(k_dmg[0])
		vent_ally_hits.append(ally_before - vent_ally.hp)
	assert_true(vent_ally.is_alive())
	assert_eq(vent_knight_hits, [0, CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, 0])
	assert_eq(vent_ally_hits, [0, CombatConfig.HAZARD_ENEMY_DAMAGE, 0])

	# Fresh 2-turn boss lane strip: 0 on spawn pass, 2 ticks across active turns, 0 after expiry.
	var lane_field := HazardField.new()
	var lane_player := PlayerState.new(cell)
	var lane_ally := BasicDemon.new(cell, grid, lane_player)
	lane_field.add(BossHazard.new([cell], BossHazard.Kind.BOSS_LANE, -1, true))
	var lane_knight_hits: Array[int] = []
	var lane_ally_hits: Array[int] = []
	for _pass in 4:
		var k_dmg := [0]
		var ally_before := lane_ally.hp
		lane_field.advance(lane_player, [lane_ally], func(d: int, _c: Vector2i) -> void: k_dmg[0] += d)
		lane_knight_hits.append(k_dmg[0])
		lane_ally_hits.append(ally_before - lane_ally.hp)
	assert_true(lane_ally.is_alive())
	assert_eq(
		lane_knight_hits,
		[0, CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, 0]
	)
	assert_eq(
		lane_ally_hits,
		[0, CombatConfig.HAZARD_ENEMY_DAMAGE, CombatConfig.HAZARD_ENEMY_DAMAGE, 0]
	)


func test_allied_enemy_advances_through_corridor_with_boss_hazard_and_sawblade() -> void:
	var grid := _corridor_grid(6)
	var field := HazardField.new()
	grid.hazard_blocks_enemy = field.blocks_enemy
	grid.hard_hazard_blocks_enemy = field.hard_blocks_enemy
	var player := PlayerState.new(Vector2i(0, 1))
	var blade := MovingHazard.new([Vector2i(1, 1), Vector2i(2, 1)], 1, -1)
	var strip := BossHazard.new([Vector2i(3, 1)], BossHazard.Kind.BOSS_LANE, 2)
	field.add(blade)
	field.add(strip)

	assert_false(field.blocks_enemy(Vector2i(2, 1)), "moving sawblade never blocks enemies")
	assert_false(field.hard_blocks_enemy(Vector2i(2, 1)), "moving sawblade is not a hard block")
	assert_true(field.blocks_enemy(Vector2i(3, 1)))
	assert_false(field.hard_blocks_enemy(Vector2i(3, 1)))

	# Corridor has both a boss lane strip at (3, 1) and a live sawblade at (2, 1) on the only route.
	var demon := BasicDemon.new(Vector2i(4, 1), grid, player)
	demon.awake = true
	demon.take_turn(1)
	assert_eq(demon.cell, Vector2i(3, 1), "ally advances across boss strip when corridor also has sawblade")

	# On the next turn, with the sawblade still in front of a boss strip, the ally advances onto the blade cell.
	field.clear()
	field.add(BossHazard.new([Vector2i(1, 1)], BossHazard.Kind.BOSS_LANE, 2))
	field.add(MovingHazard.new([Vector2i(2, 1), Vector2i(3, 1)], 0, 1))
	var elite := Elite.new(Vector2i(3, 1), grid, player, TelegraphBoard.new())
	elite.awake = true
	elite.take_turn(2)
	assert_eq(elite.cell, Vector2i(2, 1), "ally steps onto sawblade cell when boss strip lies ahead")
