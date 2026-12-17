extends GutTest


func _open_grid(size: Vector2i = Vector2i(7, 7)) -> GridMapData:
	return GridMapData.new(size, GridMapData.Cell.FLOOR)


func _corridor_grid(length: int = 5) -> GridMapData:
	var grid := GridMapData.new(Vector2i(length, 3), GridMapData.Cell.WALL)
	for x in length:
		grid.set_cell(Vector2i(x, 1), GridMapData.Cell.FLOOR)
	return grid


func _scene(seed_value: int = 42, depth: int = 2) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func test_hazard_next_phase_and_blocks_enemy_rules() -> void:
	var tile := Vector2i(2, 2)
	var field := HazardField.new()

	var strip := ElectricFloor.new([tile], 0)
	field.add(strip)
	# tick 0: OFF -> OFF
	assert_eq(strip.phase(), Hazard.Phase.OFF)
	assert_eq(strip.next_phase(), Hazard.Phase.OFF)
	assert_false(field.blocks_enemy(tile))
	# tick 1: OFF -> WARN
	strip.advance()
	assert_eq(strip.phase(), Hazard.Phase.OFF)
	assert_eq(strip.next_phase(), Hazard.Phase.WARN)
	assert_false(field.blocks_enemy(tile))
	# tick 2: WARN -> ON (will be live next turn)
	strip.advance()
	assert_eq(strip.phase(), Hazard.Phase.WARN)
	assert_eq(strip.next_phase(), Hazard.Phase.ON)
	assert_true(field.blocks_enemy(tile))
	# tick 3: ON -> OFF (live now)
	strip.advance()
	assert_eq(strip.phase(), Hazard.Phase.ON)
	assert_eq(strip.next_phase(), Hazard.Phase.OFF)
	assert_true(field.blocks_enemy(tile))

	# Spikes are always ON, so they always block enemy steps.
	field.clear()
	field.add(SpikeTrap.new(tile))
	assert_true(field.blocks_enemy(tile))

	# Enemy-made acid does not hurt enemies and does not block them.
	field.clear()
	field.add(AcidPool.new(tile))
	assert_false(field.blocks_enemy(tile))


func test_awake_demon_walks_around_live_or_warning_electric_strip_and_crosses_when_off() -> void:
	var grid := _open_grid()
	var field := HazardField.new()
	grid.hazard_blocks_enemy = field.blocks_enemy
	var player := PlayerState.new(Vector2i(1, 3))
	var hazard_cell := Vector2i(2, 3)

	# Live electric strip (tick 3 = ON): demon steps around it.
	field.add(ElectricFloor.new([hazard_cell], 3))
	var demon := BasicDemon.new(Vector2i(3, 3), grid, player)
	demon.awake = true
	demon.take_turn(1)
	assert_ne(demon.cell, hazard_cell)
	assert_ne(demon.cell, Vector2i(3, 3))
	assert_eq(demon.cell, Vector2i(3, 2))

	# Warning electric strip (tick 2 = WARN, next = ON): demon also steps around it.
	field.clear()
	field.add(ElectricFloor.new([hazard_cell], 2))
	demon.cell = Vector2i(3, 3)
	demon.take_turn(2)
	assert_ne(demon.cell, hazard_cell)
	assert_eq(demon.cell, Vector2i(3, 2))

	# Spikes: demon steps around them.
	field.clear()
	field.add(SpikeTrap.new(hazard_cell))
	demon.cell = Vector2i(3, 3)
	demon.take_turn(3)
	assert_ne(demon.cell, hazard_cell)
	assert_eq(demon.cell, Vector2i(3, 2))

	# Safe OFF electric strip (tick 0 = OFF, next = OFF): demon walks onto it.
	field.clear()
	field.add(ElectricFloor.new([hazard_cell], 0))
	demon.cell = Vector2i(3, 3)
	demon.take_turn(4)
	assert_eq(demon.cell, hazard_cell)

	# AcidPool (affects_enemies = false): demon walks onto it.
	field.clear()
	field.add(AcidPool.new(hazard_cell))
	demon.cell = Vector2i(3, 3)
	demon.take_turn(5)
	assert_eq(demon.cell, hazard_cell)

	# Herding demon also avoids a live hazard on the preferred herding tile.
	var turns := TurnManager.new()
	var herd_demon := BasicDemon.new(Vector2i(3, 2), grid, player, turns)
	herd_demon.awake = true
	herd_demon.register_with(turns)
	var ranged := RangedUnit.new(Vector2i(1, 5), grid, player, TelegraphBoard.new())
	ranged.awake = true
	ranged.register_with(turns)
	# Away from ranged (1, 5) relative to player (1, 3) is (1, 2) [N]. Put spikes on (1, 2) and (2, 2).
	field.clear()
	field.add(SpikeTrap.new(Vector2i(1, 2)))
	field.add(SpikeTrap.new(Vector2i(2, 2)))
	herd_demon.take_turn(6)
	assert_ne(herd_demon.cell, Vector2i(2, 2))
	assert_ne(herd_demon.cell, Vector2i(1, 2))


func test_demon_waits_when_no_safe_path_exists() -> void:
	var grid := _corridor_grid(5)
	var field := HazardField.new()
	grid.hazard_blocks_enemy = field.blocks_enemy
	var player := PlayerState.new(Vector2i(0, 1))
	var start := Vector2i(3, 1)
	var demon := BasicDemon.new(start, grid, player)
	demon.awake = true

	# Live electric strip blocks the only corridor tile: demon waits.
	field.add(ElectricFloor.new([Vector2i(2, 1)], 3))
	demon.take_turn(1)
	assert_eq(demon.cell, start)

	# Warning electric strip blocks the only corridor tile: demon waits.
	field.clear()
	field.add(ElectricFloor.new([Vector2i(2, 1)], 2))
	demon.take_turn(2)
	assert_eq(demon.cell, start)

	# Spikes block the only corridor tile: demon waits.
	field.clear()
	field.add(SpikeTrap.new(Vector2i(2, 1)))
	demon.take_turn(3)
	assert_eq(demon.cell, start)

	# Once the strip is safely OFF, the demon advances into the corridor.
	field.clear()
	field.add(ElectricFloor.new([Vector2i(2, 1)], 0))
	demon.take_turn(4)
	assert_eq(demon.cell, Vector2i(2, 1))


func test_other_enemies_avoid_hazards_while_rush_jumps_and_warden_are_unchanged() -> void:
	# SwarmUnit detours around live hazard and waits in a blocked corridor.
	var grid := _open_grid()
	var field := HazardField.new()
	grid.hazard_blocks_enemy = field.blocks_enemy
	field.add(ElectricFloor.new([Vector2i(2, 3)], 3))
	var player := PlayerState.new(Vector2i(1, 3))
	var swarm := SwarmUnit.new(Vector2i(3, 3), grid, player)
	swarm.awake = true
	swarm.take_turn(1)
	assert_ne(swarm.cell, Vector2i(2, 3))
	assert_ne(swarm.cell, Vector2i(3, 3))

	var corridor := _corridor_grid(5)
	var corridor_field := HazardField.new()
	corridor.hazard_blocks_enemy = corridor_field.blocks_enemy
	corridor_field.add(FireVent.new(Vector2i(2, 1), 3))
	var corridor_player := PlayerState.new(Vector2i(0, 1))
	var blocked_swarm := SwarmUnit.new(Vector2i(3, 1), corridor, corridor_player)
	blocked_swarm.awake = true
	blocked_swarm.take_turn(1)
	assert_eq(blocked_swarm.cell, Vector2i(3, 1))

	# Elite detours around spikes while chasing and waits when blocked.
	var board := TelegraphBoard.new()
	var elite := Elite.new(Vector2i(3, 3), grid, player, board)
	elite.awake = true
	elite.take_turn(1)
	assert_ne(elite.cell, Vector2i(2, 3))
	assert_ne(elite.cell, Vector2i(3, 3))

	var blocked_elite := Elite.new(Vector2i(3, 1), corridor, corridor_player, board)
	blocked_elite.awake = true
	blocked_elite.take_turn(1)
	assert_eq(blocked_elite.cell, Vector2i(3, 1))

	# RangedUnit avoids retreating onto a live hazard.
	var retreat_grid := _corridor_grid(5)
	var retreat_field := HazardField.new()
	retreat_grid.hazard_blocks_enemy = retreat_field.blocks_enemy
	retreat_field.add(SpikeTrap.new(Vector2i(3, 1)))
	# Knight at (0, 1) with a closed door or off-axis? Place ranged at (2, 1) and knight at (1, 1)
	# with a wall/floor so it tries to step away to (3, 1) instead of firing.
	var open_retreat := _open_grid()
	open_retreat.hazard_blocks_enemy = retreat_field.blocks_enemy
	# Knight at (1, 2), ranged at (2, 1): diagonal distance 2 < MIN_DISTANCE (3), cannot fire.
	# Retreating neighbors increasing distance: (2, 0) [N] and (3, 1) [E]. Block (2, 0) with spikes.
	retreat_field.clear()
	retreat_field.add(SpikeTrap.new(Vector2i(2, 0)))
	var ranged := RangedUnit.new(Vector2i(2, 1), open_retreat, PlayerState.new(Vector2i(1, 2)), board)
	ranged.awake = true
	ranged.take_turn(1)
	assert_eq(ranged.cell, Vector2i(3, 1))

	# Grenadier survival step avoids a live hazard.
	var gren_grid := _corridor_grid(5)
	var gren_field := HazardField.new()
	gren_grid.hazard_blocks_enemy = gren_field.blocks_enemy
	gren_field.add(SpikeTrap.new(Vector2i(2, 1)))
	var grenadier := Grenadier.new(Vector2i(1, 1), gren_grid, PlayerState.new(Vector2i(0, 1)), board)
	grenadier.awake = true
	grenadier.take_turn(1)
	assert_eq(grenadier.cell, Vector2i(1, 1))

	# DiagonalShooter avoids stepping onto a live hazard along its route to a firing cell.
	var diag_grid := _open_grid()
	var diag_field := HazardField.new()
	diag_grid.hazard_blocks_enemy = diag_field.blocks_enemy
	# Knight at (1, 1), shooter at (3, 2). Nearest firing cell is (3, 3) (diagonal +2,+2).
	# Block (3, 3) with spikes -> shooter does not step onto (3, 3).
	diag_field.add(SpikeTrap.new(Vector2i(3, 3)))
	var diag := DiagonalShooter.new(Vector2i(3, 2), diag_grid, PlayerState.new(Vector2i(1, 1)), board)
	diag.awake = true
	diag.take_turn(1)
	assert_ne(diag.cell, Vector2i(3, 3))

	# RushCrawler: normal walking avoids hazards, but jump setup & execution are unchanged.
	var rush_walk := RushCrawler.new(Vector2i(4, 1), corridor, corridor_player, board)
	rush_walk.awake = true
	corridor_field.clear()
	corridor_field.add(SpikeTrap.new(Vector2i(3, 1)))
	rush_walk.take_turn(1)
	assert_eq(rush_walk.cell, Vector2i(4, 1))

	var jump_grid := _corridor_grid(5)
	var jump_field := HazardField.new()
	jump_grid.hazard_blocks_enemy = jump_field.blocks_enemy
	# Live hazards on both gap tiles (1, 1) and (2, 1): crawler at (3, 1) still pauses and jumps!
	jump_field.add(ElectricFloor.new([Vector2i(1, 1), Vector2i(2, 1)], 3))
	var jump_player := PlayerState.new(Vector2i(0, 1))
	var crawler := RushCrawler.new(Vector2i(3, 1), jump_grid, jump_player, board)
	crawler.awake = true
	crawler.take_turn(1)
	assert_true(crawler.paused)
	crawler.take_turn(2)
	assert_eq(crawler.cell, Vector2i(1, 1))

	# Warden (Miniboss) is unchanged: still steps onto a live hazard.
	# Use a 5x5 room (center at (2, 2)) so the upgrade table is not on (2, 1).
	var warden_grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.WALL)
	for x in 5:
		warden_grid.set_cell(Vector2i(x, 1), GridMapData.Cell.FLOOR)
	var warden_field := HazardField.new()
	warden_grid.hazard_blocks_enemy = warden_field.blocks_enemy
	warden_field.add(ElectricFloor.new([Vector2i(2, 1)], 3))
	var warden := Miniboss.new(
		Vector2i(3, 1), warden_grid, PlayerState.new(Vector2i(0, 1)), board, Rect2i(0, 0, 5, 5)
	)
	warden.awake = true
	warden.take_turn(1)
	assert_eq(warden.cell, Vector2i(2, 1))


func test_shove_and_vacuum_pull_onto_live_hazard_still_damage_enemy() -> void:
	# Shove onto a live SpikeTrap in the real Main scene still moves and damages the enemy.
	var main := _scene(42, 1)
	main._unregister_enemies()
	var origin: Vector2i = main.player.cell
	var front: Vector2i = origin + Vector2i.RIGHT
	var dest: Vector2i = origin + Vector2i.RIGHT * 2
	# Ensure all three cells are floor for a deterministic shove lane.
	main.floor_data.grid.set_cell(front, GridMapData.Cell.FLOOR)
	main.floor_data.grid.set_cell(dest, GridMapData.Cell.FLOOR)
	main.player.facing = Facing.Dir.EAST

	var demon := BasicDemon.new(front, main.floor_data.grid, main.player)
	main.register_enemy(demon, DemonView.new())
	var hp_before := demon.hp

	# SpikeTrap on destination: shove still lands demon there and damages it at turn end.
	main.add_hazard(SpikeTrap.new(dest))
	assert_true(main.floor_data.grid.is_hazard_blocked_for_enemy(dest))
	assert_true(main.utility.try_use())
	assert_eq(demon.cell, dest)
	main.turns.submit_action(TurnAction.wait())
	assert_eq(demon.hp, hp_before - CombatConfig.HAZARD_ENEMY_DAMAGE)

	# Cycling ElectricFloor (tick 2 = WARN -> goes ON at turn end) also hurts a shoved enemy.
	var main_strip := _scene(42, 1)
	main_strip._unregister_enemies()
	var strip_origin: Vector2i = main_strip.player.cell
	var strip_front: Vector2i = strip_origin + Vector2i.RIGHT
	var strip_dest: Vector2i = strip_origin + Vector2i.RIGHT * 2
	main_strip.floor_data.grid.set_cell(strip_front, GridMapData.Cell.FLOOR)
	main_strip.floor_data.grid.set_cell(strip_dest, GridMapData.Cell.FLOOR)
	main_strip.player.facing = Facing.Dir.EAST
	var strip_demon := BasicDemon.new(strip_front, main_strip.floor_data.grid, main_strip.player)
	main_strip.register_enemy(strip_demon, DemonView.new())
	var strip_hp := strip_demon.hp
	main_strip.add_hazard(ElectricFloor.new([strip_dest], 2))
	assert_true(main_strip.floor_data.grid.is_hazard_blocked_for_enemy(strip_dest))
	assert_true(main_strip.utility.try_use())
	assert_eq(strip_demon.cell, strip_dest)
	main_strip.turns.submit_action(TurnAction.wait())
	assert_eq(strip_demon.hp, strip_hp - CombatConfig.HAZARD_ENEMY_DAMAGE)

	# Vacuum breach still pulls an adjacent enemy onto the breach and damages it.
	var pull_field := HazardField.new()
	var pull_grid := _open_grid()
	pull_grid.hazard_blocks_enemy = pull_field.blocks_enemy
	var breach_cell := Vector2i(2, 2)
	pull_field.add(VacuumBreach.new(breach_cell, CombatConfig.HAZARD_OFF_TURNS))
	var victim := BasicDemon.new(Vector2i(3, 2), pull_grid, PlayerState.new(Vector2i(0, 0)))
	var victim_hp := victim.hp
	pull_field.advance(PlayerState.new(Vector2i(0, 0)), [victim], func(_a, _c): pass)
	assert_eq(victim.cell, breach_cell)
	assert_eq(victim.hp, victim_hp - CombatConfig.HAZARD_ENEMY_DAMAGE)


func test_main_scene_wires_hazard_avoidance_deterministically() -> void:
	var run_trace := func() -> Array:
		var main := _scene(42, 2)
		main._unregister_enemies()
		var base: Vector2i = main.player.cell
		# Carve a clean 4x3 space around the knight so the demon has a clear detour.
		for dx in range(0, 4):
			for dy in range(-1, 2):
				main.floor_data.grid.set_cell(base + Vector2i(dx, dy), GridMapData.Cell.FLOOR)
		var demon := BasicDemon.new(base + Vector2i(2, 0), main.floor_data.grid, main.player)
		demon.awake = true
		main.register_enemy(demon, DemonView.new())
		main.add_hazard(ElectricFloor.new([base + Vector2i(1, 0)], 3))
		var steps := []
		for _i in 3:
			main.turns.submit_action(TurnAction.wait())
			steps.append([demon.cell - base, demon.hp])
		return steps

	var first: Array = run_trace.call()
	var second: Array = run_trace.call()
	assert_eq(first, second)
	# First step detours around the live electric strip at base + (1, 0) without taking damage.
	assert_ne(first[0][0], Vector2i(1, 0))
	assert_eq(first[0][0], Vector2i(2, -1))
	assert_eq(first[0][1], CombatConfig.BASIC_DEMON_HP)
