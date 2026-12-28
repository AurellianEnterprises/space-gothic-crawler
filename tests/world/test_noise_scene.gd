extends GutTest
## Scene tests for NoiseBus and NoiseBubble wired into Main.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport
var main: Node2D
var noise_effects: Node2D


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	main = _load_floor(1)


func _load_floor(floor_number: int, run_seed: int = 42) -> Node2D:
	if main != null:
		main.free()
	var scene: Node2D = load(MAIN_SCENE).instantiate()
	scene.run_seed = run_seed
	scene.floor_index = floor_number
	viewport.add_child(scene)
	noise_effects = scene.get_node("World/NoiseEffects")
	return scene


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		viewport.push_input(event)


func test_ranged_shot_spawns_one_neutral_bubble_and_fades_out() -> void:
	await wait_process_frames(2)
	assert_eq(noise_effects.get_child_count(), 0, "no bubble before any noise")

	assert_true(main.attacks.try_ranged())
	assert_eq(noise_effects.get_child_count(), 1)
	var bubble := noise_effects.get_child(0) as NoiseBubble
	assert_not_null(bubble)
	assert_eq(bubble.source_cell, main.player.cell)
	assert_eq(bubble.position, WorldConfig.cell_center(main.player.cell))
	assert_eq(bubble.loudness, CombatConfig.RANGED_NOISE_LOUDNESS)
	assert_eq(bubble.radius_px, float(CombatConfig.RANGED_NOISE_LOUDNESS) * WorldConfig.TILE_SIZE)
	# Neutral pale grey-white, translucent, not danger red or player blue.
	assert_lt(NoiseBubble.FILL_COLOR.a, 0.5)
	assert_gt(NoiseBubble.FILL_COLOR.a, 0.0)
	assert_almost_eq(NoiseBubble.FILL_COLOR.r, NoiseBubble.FILL_COLOR.g, 0.1)
	assert_almost_eq(NoiseBubble.FILL_COLOR.g, NoiseBubble.FILL_COLOR.b, 0.1)

	await wait_seconds(NoiseBubble.FADE_SECONDS + 0.15)
	assert_eq(noise_effects.get_child_count(), 0, "bubble frees itself after fading")


func test_melee_movement_turning_and_shove_spawn_no_bubble() -> void:
	await wait_process_frames(2)
	# Move, turn, wait, melee.
	_key(KEY_E)
	_key(KEY_Q)
	_key(KEY_RIGHT)
	_key(KEY_LEFT)
	_key(KEY_SPACE)
	_key(KEY_J)
	assert_eq(noise_effects.get_child_count(), 0)

	# Shove an adjacent demon into an open cell.
	var demon: BasicDemon = main.enemies[0]
	main.player.facing = Facing.Dir.NORTH
	demon.cell = main.player.cell + Vector2i.UP
	demon.awake = false
	main.floor_data.grid.set_cell(demon.cell + Vector2i.UP, GridMapData.Cell.FLOOR)
	_key(KEY_L)
	assert_eq(demon.cell, main.player.cell + Vector2i(0, -2), "shove executed")
	assert_eq(noise_effects.get_child_count(), 0, "shove is silent")


func test_scene_shot_wakes_in_range_swarm_group_only_and_ignores_other_types() -> void:
	main = _load_floor(3, 42)
	await wait_process_frames(2)

	var origin: Vector2i = main.player.cell
	# Box off the east side of the knight with walls so nothing has line of sight.
	var wall_x := origin.x + 2
	for y in range(1, main.floor_data.grid.size.y - 1):
		main.floor_data.grid.set_cell(Vector2i(wall_x, y), GridMapData.Cell.WALL)

	var demons: Array[BasicDemon] = []
	var swarms: Array[SwarmUnit] = []
	var ranged_units: Array[RangedUnit] = []
	var warden_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if warden_enc != null and warden_enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(warden_enc, false)
	var wardens: Array[Miniboss] = []
	for enemy in main.enemies:
		enemy.awake = false
		if enemy is BasicDemon:
			demons.append(enemy)
		elif enemy is SwarmUnit:
			swarms.append(enemy)
		elif enemy is RangedUnit:
			ranged_units.append(enemy)
		elif enemy is Miniboss and not enemy.guards_currency:
			wardens.append(enemy)

	assert_gt(demons.size(), 0)
	assert_eq(swarms.size(), CombatConfig.SWARM_GROUP_SIZE)
	assert_gt(ranged_units.size(), 0)
	assert_eq(wardens.size(), 1)

	# Place non-swarm enemies behind the wall well within noise range (Manhattan distance <= 5).
	demons[0].cell = Vector2i(wall_x + 2, origin.y)
	ranged_units[0].cell = Vector2i(wall_x + 2, origin.y + 1)
	var nearest := Vector2i(wall_x + 1, origin.y)
	main.floor_data.grid.set_cell(nearest, GridMapData.Cell.FLOOR)
	main.floor_data.grid.set_cell(nearest + Vector2i.DOWN, GridMapData.Cell.FLOOR)
	wardens[0].cell = Vector2i(wall_x + 2, origin.y - 1)
	# Place one member of the floor's swarm group within range (distance 5) and peers farther away.
	swarms[0].cell = Vector2i(wall_x + 3, origin.y)
	swarms[1].cell = Vector2i(wall_x + 10, origin.y)
	swarms[2].cell = Vector2i(wall_x + 11, origin.y)

	# Register a second sleeping swarm group strictly outside RANGED_NOISE_LOUDNESS.
	var far_a := SwarmUnit.new(
		origin + Vector2i(CombatConfig.RANGED_NOISE_LOUDNESS + 1, 0),
		main.floor_data.grid, main.player
	)
	var far_b := SwarmUnit.new(
		origin + Vector2i(CombatConfig.RANGED_NOISE_LOUDNESS + 2, 0),
		main.floor_data.grid, main.player
	)
	var far_group: Array[SwarmUnit] = [far_a, far_b]
	for u in far_group:
		u.awake = false # Exercise the noise hook independently of spawn.
		u.set_group(far_group)
		main.register_enemy(u, SwarmView.new())

	# Fire north (not toward any enemy) so only noise can reach them.
	main.player.facing = Facing.Dir.NORTH
	assert_true(main.attacks.try_ranged())

	assert_eq(noise_effects.get_child_count(), 1)
	for u in swarms:
		assert_true(u.awake, "in-range swarm group wakes on shot")
	for u in far_group:
		assert_false(u.awake, "out-of-range swarm group stays asleep")
	assert_false(demons[0].awake, "basic demon ignores noise")
	assert_true(ranged_units[0].awake, "ranged unit wakes on noise and stays awake to patrol")
	var shooter := ranged_units[0]
	assert_true(shooter.investigating)
	assert_eq(shooter.investigate_cell, nearest)
	assert_eq(shooter.cell, nearest + Vector2i.DOWN)
	shooter.take_turn(2)
	assert_eq(shooter.cell, nearest)
	assert_true(shooter.patrolling, "blocked ranged investigation enters patrol on arrival")
	assert_false(wardens[0].awake, "Warden only turns toward noise; it does not wake")

	# Final boss on floor 10 only turns toward noise; it does not wake.
	main = _load_floor(CombatConfig.BOSS_FLOOR, 42)
	await wait_process_frames(2)
	var boss: FinalBoss = null
	for enemy in main.enemies:
		if enemy is FinalBoss:
			boss = enemy
	assert_not_null(boss)
	var b_origin: Vector2i = main.player.cell
	main.floor_data.grid.set_cell(b_origin + Vector2i(1, 0), GridMapData.Cell.WALL)
	boss.cell = b_origin + Vector2i(2, 0)
	boss.awake = false
	main.player.facing = Facing.Dir.WEST
	assert_true(main.attacks.try_ranged())
	assert_false(boss.awake, "final boss does not wake on noise")
	assert_eq(boss.facing, Facing.Dir.WEST, "final boss turns toward the shot")


func test_descent_clears_noise_bubbles_and_old_listeners() -> void:
	main = _load_floor(2, 42)
	await wait_process_frames(2)
	var floor2_listeners: Array = main.enemies.filter(
		func(e: DamageableEntity) -> bool: return e is SwarmUnit or e is RangedUnit or e is Miniboss
	)
	assert_eq(main.noise_bus.get_listeners(), floor2_listeners)

	assert_true(main.attacks.try_ranged())
	assert_eq(noise_effects.get_child_count(), 1)

	main.player.cell = main.floor_data.elevator_cell + Vector2i.LEFT
	_key(KEY_RIGHT)
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(main.floor_index, 3)
	assert_eq(noise_effects.get_child_count(), 0, "floor transition clears active bubbles")
	for old_listener in floor2_listeners:
		assert_false(main.noise_bus.get_listeners().has(old_listener))


func test_same_seed_and_inputs_with_shots_give_identical_result() -> void:
	var keys: Array[Key] = [KEY_E, KEY_K, KEY_RIGHT, KEY_K, KEY_SPACE, KEY_J, KEY_K]
	var first := _run_sequence(42, 2, keys)
	var second := _run_sequence(42, 2, keys)
	assert_eq(second, first)


func _run_sequence(run_seed: int, floor_number: int, keys: Array[Key]) -> Array:
	var run_viewport := SubViewport.new()
	run_viewport.size = SCREEN
	add_child_autofree(run_viewport)
	var scene: Node2D = load(MAIN_SCENE).instantiate()
	scene.run_seed = run_seed
	scene.floor_index = floor_number
	run_viewport.add_child(scene)
	for code: Key in keys:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			event.pressed = pressed
			run_viewport.push_input(event)
	var enemies_state: Array = []
	for enemy: DamageableEntity in scene.enemies:
		enemies_state.append([enemy.cell, enemy.hp, enemy.awake])
	var result := [
		scene.turns.get_turn(),
		scene.player.cell,
		scene.player.facing,
		scene.health.half_hearts,
		enemies_state,
	]
	run_viewport.free()
	return result
