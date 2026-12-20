extends GutTest
## Melee and ranged combat wired into the real main scene, driven via keys and buttons.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport
var main: Node2D
var effects: AttackEffects


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	main = load(MAIN_SCENE).instantiate()
	viewport.add_child(main)
	effects = main.get_node("World/AttackEffects")
	await wait_process_frames(2)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _click_cell(scene: Node2D, target_viewport: Viewport, cell: Vector2i, use_parse: bool = false) -> void:
	var world: Node2D = scene.get_node("World")
	var point: Vector2 = world.get_global_transform_with_canvas() * WorldConfig.cell_center(cell)
	if use_parse:
		point = target_viewport.get_final_transform() * point
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		if use_parse:
			Input.parse_input_event(event)
		else:
			target_viewport.push_input(event, true)
	Input.flush_buffered_events()


func _shoot(cell: Vector2i) -> void:
	_key(KEY_K)
	_click_cell(main, viewport, cell)


func _click_root_button(scene: Node2D, action: StringName) -> void:
	var button: TextureButton = scene.get_node("Hud/ActionButtons").find_child(action, true, false)
	var point := get_tree().root.get_final_transform() * button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_ranged_enemy_warns_hits_and_dies_through_keys() -> void:
	main.free()
	main = load(MAIN_SCENE).instantiate()
	main.floor_index = 3
	viewport.add_child(main)
	await wait_process_frames(2)
	var ranged_idx: int = main.enemies.find_custom(func(e: Object) -> bool: return e is RangedUnit)
	assert_ne(ranged_idx, -1)
	var unit: RangedUnit = main.enemies[ranged_idx]
	var view: RangedView = main.get_node("World/Enemies").get_child(ranged_idx)
	assert_eq(view.texture.get_size(), Vector2(24, 24))
	assert_true(main.turns.get_actors().has(unit))
	assert_true(main.attacks.get_targets().has(unit))
	var origin: Vector2i = main.player.cell
	unit.cell = origin + Vector2i.UP
	var hp: int = main.health.half_hearts
	_key(KEY_SPACE)
	assert_true(main.telegraph_board.active_cells().has(origin))
	assert_eq(view.rotation_degrees, 180.0)
	assert_eq(main.health.half_hearts, hp)
	_key(KEY_DOWN)
	assert_eq(main.health.half_hearts, hp)
	assert_true(unit.attack.is_active())
	main.turns.submit_action(TurnAction.wait())
	assert_eq(main.player.cell, origin + Vector2i.DOWN)
	assert_eq(main.health.half_hearts, hp - 1)
	assert_true(main.telegraph_board.active_cells().is_empty())
	_key(KEY_UP) # Face north again.
	main.turns.submit_action(TurnAction.wait())
	assert_true(unit.attack.is_active())
	_key(KEY_RIGHT)
	main.turns.submit_action(TurnAction.wait())
	assert_true(main.telegraph_board.active_cells().is_empty())
	assert_eq(main.health.half_hearts, hp - 1)
	_key(KEY_LEFT)
	main.turns.submit_action(TurnAction.wait())
	assert_true(unit.attack.is_active())
	_key(KEY_E) # Turn from west to north before the next warning resolves.
	assert_true(unit.attack.is_active())
	main.turns.submit_action(TurnAction.wait())
	assert_eq(main.player.facing, Facing.Dir.NORTH)
	assert_eq(main.health.half_hearts, hp - 2)
	_shoot(unit.cell)
	assert_eq(unit.hp, 1)
	assert_true(unit.attack.is_active())
	_shoot(unit.cell)
	assert_false(unit.is_alive())
	assert_true(main.telegraph_board.active_cells().is_empty())
	assert_eq(main.health.half_hearts, hp - 2)
	assert_false(main.enemies.has(unit))
	assert_false(main.attacks.get_targets().has(unit))
	assert_false(is_instance_valid(view))


func test_melee_key_kills_front_arc_demons_without_letting_them_act() -> void:
	# Floor 2 spawns four basic demons so we can test front-left, front and a non-arc flank together.
	main.free()
	main = load(MAIN_SCENE).instantiate()
	main.floor_index = 2
	viewport.add_child(main)
	effects = main.get_node("World/AttackEffects")
	await wait_process_frames(2)

	var origin: Vector2i = main.player.cell
	var front_left := Facing.cell_front_left(origin, Facing.Dir.NORTH)
	var front := Facing.cell_front(origin, Facing.Dir.NORTH)
	var flank_west := Facing.cell_left(origin, Facing.Dir.NORTH)

	var demon_fl: BasicDemon = main.enemies[0]
	var demon_f: BasicDemon = main.enemies[1]
	var demon_w: BasicDemon = main.enemies[2]
	var other_enemies: Array[DamageableEntity] = main.enemies.slice(3)
	var minibosses := 1 + int(main.floor_data.currency_room.has_area())
	assert_eq(other_enemies.size(), CombatConfig.SWARM_GROUP_SIZE + 2 + minibosses)
	assert_true(other_enemies.any(func(e: Object) -> bool: return e is RangedUnit))
	assert_true(other_enemies.back() is Miniboss)
	demon_fl.cell = front_left
	demon_f.cell = front
	demon_w.cell = flank_west
	for demon: BasicDemon in [demon_fl, demon_f, demon_w]:
		demon.awake = true

	var health_before: int = main.health.half_hearts
	_key(KEY_J)

	var expected_remaining: Array[DamageableEntity] = [demon_w]
	expected_remaining.append_array(other_enemies)
	assert_eq(main.turns.get_turn(), 1)
	assert_false(demon_fl.is_alive())
	assert_false(demon_f.is_alive())
	assert_true(demon_w.is_alive(), "flank demon must not be hit by melee")
	assert_eq(demon_w.hp, CombatConfig.BASIC_DEMON_HP)
	assert_eq(main.enemies, expected_remaining)
	assert_eq(main.get_node("World/Enemies").get_child_count(), expected_remaining.size())
	assert_eq(main.turns.get_actors(), expected_remaining)
	assert_eq(main.attacks.get_targets(), expected_remaining)
	# Only the surviving flank demon attacked; the two killed demons did not act.
	assert_eq(main.health.half_hearts, health_before - CombatConfig.NORMAL_DEMON_DAMAGE_HALF_HEARTS)

	# Melee flash drew all three arc tiles.
	assert_eq(effects.get_child_count(), 1)
	var flash: Node2D = effects.get_child(0)
	assert_eq(flash.get_child_count(), 3)
	var expected_centers := [
		WorldConfig.cell_center(front_left),
		WorldConfig.cell_center(front),
		WorldConfig.cell_center(Facing.cell_front_right(origin, Facing.Dir.NORTH)),
	]
	for i in 3:
		assert_eq((flash.get_child(i) as Node2D).position, expected_centers[i])

	# Dead demon's cell is immediately walkable.
	_key(KEY_UP)
	assert_eq(main.player.cell, front)

	# Front-right is also struck by melee.
	demon_w.cell = Facing.cell_front_right(main.player.cell, main.player.facing)
	_key(KEY_J)
	assert_false(demon_w.is_alive())
	assert_eq(main.enemies, other_enemies)
	assert_eq(main.attacks.get_targets(), other_enemies)


func test_ranged_key_hits_first_demon_flashes_and_kills_in_four_shots() -> void:
	# Start room connects directly east to room 1 along start_cell.y, so east is always open.
	_key(KEY_E) # Face east for one point.
	assert_eq(main.turns.action_points, 1)
	assert_eq(main.player.facing, Facing.Dir.EAST)

	var front_demon: BasicDemon = main.enemies[0]
	var back_demon: BasicDemon = main.enemies[1]
	var expected_remaining: Array[DamageableEntity] = main.enemies.slice(1)
	# Keep both demons inside the 5-tile cone and spaced along the same line.
	front_demon.cell = main.player.cell + Vector2i(4, 0)
	back_demon.cell = main.player.cell + Vector2i(5, 0)
	front_demon.awake = false
	back_demon.awake = false
	var front_view: DemonView = main.get_node("World/Enemies").get_child(0)
	assert_eq(front_view.modulate, Color.WHITE)

	# Shot 1 via K + click: hits front demon for 1, back demon untouched, front demon flashes.
	_shoot(front_demon.cell)
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(front_demon.hp, CombatConfig.BASIC_DEMON_HP - 1)
	assert_eq(back_demon.hp, CombatConfig.BASIC_DEMON_HP)
	assert_ne(front_view.modulate, Color.WHITE, "surviving hit demon should flash")
	assert_eq(effects.get_child_count(), 1)
	var shot: PlasmaShot = effects.get_child(0) as PlasmaShot
	assert_not_null(shot)
	assert_eq(shot.position, WorldConfig.cell_center(main.player.cell))
	assert_eq(shot.destination, WorldConfig.cell_center(main.player.cell + Vector2i(4, 0)))

	assert_eq(shot.impacts, [shot.destination] as Array[Vector2])
	assert_gt(PlasmaShot.BLUE.b, PlasmaShot.BLUE.r)
	await wait_seconds(0.35)
	assert_eq(front_view.modulate, Color.WHITE, "hit flash fades back")
	assert_eq(effects.get_child_count(), 0, "plasma ball frees itself after impact")

	# Shots 2, 3 and 4 via K + click: 4 shots total kill basic demon.
	_shoot(front_demon.cell)
	_shoot(front_demon.cell)
	assert_true(front_demon.is_alive())
	assert_eq(front_demon.hp, 1)

	# Put the 1-HP demon adjacent so we verify killing it prevents it from attacking this turn.
	front_demon.cell = main.player.cell + Vector2i.RIGHT
	front_demon.awake = true
	var health_before: int = main.health.half_hearts
	_shoot(front_demon.cell)

	assert_eq(main.turns.get_turn(), 4)
	assert_false(front_demon.is_alive())
	assert_eq(main.health.half_hearts, health_before, "killed demon does not attack")
	assert_eq(main.enemies, expected_remaining)
	assert_eq(main.attacks.get_targets(), expected_remaining)
	assert_eq(main.get_node("World/Enemies").get_child_count(), expected_remaining.size())


func test_on_screen_melee_and_ranged_buttons_damage_and_kill_demons() -> void:
	# Mount directly in the root viewport so GameActions.fire() routes into Main/PlayerInput.
	var root_main: Node2D = load(MAIN_SCENE).instantiate()
	var hud: CanvasLayer = root_main.get_node("Hud")
	hud.layer = 1000
	add_child_autofree(root_main)
	await wait_process_frames(2)

	var survivors: Array = root_main.enemies.slice(2)
	var melee_target: BasicDemon = root_main.enemies[0]
	var ranged_target: BasicDemon = root_main.enemies[1]
	melee_target.cell = Facing.cell_front_right(root_main.player.cell, Facing.Dir.NORTH)
	ranged_target.cell = root_main.player.cell + Vector2i(5, 0)
	ranged_target.awake = false

	_click_root_button(root_main, GameActions.MELEE)
	assert_false(melee_target.is_alive(), "melee button kills basic demon in one hit")
	assert_eq(root_main.turns.get_turn(), 1)

	root_main.player.facing = Facing.Dir.EAST
	for shot in range(1, CombatConfig.BASIC_DEMON_HP + 1):
		_click_root_button(root_main, GameActions.RANGED)
		assert_true(root_main.get_node("PlayerInput").try_tap_cell(ranged_target.cell))
		assert_eq(root_main.turns.get_turn(), 1 + shot)
		assert_eq(ranged_target.hp, CombatConfig.BASIC_DEMON_HP - shot)
	assert_false(ranged_target.is_alive(), "ranged button kills basic demon in four shots")
	assert_eq(root_main.enemies, survivors)


func test_ranged_stops_at_wall_and_closed_door() -> void:
	_key(KEY_E) # Face east for one point.
	assert_eq(main.turns.action_points, 1)
	var target: BasicDemon = main.enemies[0]
	var blocker_cell: Vector2i = main.player.cell + Vector2i(2, 0)
	target.cell = main.player.cell + Vector2i(4, 0)
	target.awake = false
	main.enemies[1].awake = false

	# Closed door blocks the shot and stops the ball at the door edge.
	main.floor_data.grid.set_cell(blocker_cell, GridMapData.Cell.DOOR_CLOSED)
	_shoot(main.player.cell + Vector2i(1, 0))
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(target.hp, CombatConfig.BASIC_DEMON_HP)
	assert_eq(effects.get_child_count(), 1)
	var door_shot: PlasmaShot = effects.get_child(0) as PlasmaShot
	assert_eq(
		door_shot.destination,
		WorldConfig.cell_center(blocker_cell) - Vector2(WorldConfig.TILE_SIZE * 0.5, 0.0)
	)

	# Wall blocks the shot too.
	effects.clear()
	main.floor_data.grid.set_cell(blocker_cell, GridMapData.Cell.WALL)
	_shoot(main.player.cell + Vector2i(1, 0))
	assert_eq(main.turns.get_turn(), 2)
	assert_eq(target.hp, CombatConfig.BASIC_DEMON_HP)
	assert_eq(effects.get_child_count(), 1)
	var wall_shot: PlasmaShot = effects.get_child(0) as PlasmaShot
	assert_eq(
		wall_shot.destination,
		WorldConfig.cell_center(blocker_cell) - Vector2(WorldConfig.TILE_SIZE * 0.5, 0.0)
	)


func test_misses_cost_a_turn_show_feedback_and_let_enemies_act() -> void:
	# Walk north until the wall is directly in front of the knight.
	for _i in main.floor_data.grid.size.y:
		_key(KEY_UP)
	assert_eq(
		main.floor_data.grid.get_cell(Facing.cell_front(main.player.cell, Facing.Dir.NORTH)),
		GridMapData.Cell.WALL
	)
	var demon: BasicDemon = main.enemies[0]
	demon.cell = main.player.cell + Vector2i.DOWN
	demon.awake = true
	var turn: int = main.turns.get_turn()
	var hp: int = main.health.half_hearts

	# Melee miss still costs 1 turn, shows 3-tile flash, and lets the awake demon hit.
	_key(KEY_J)
	assert_eq(main.turns.get_turn(), turn + 1)
	assert_eq(main.health.half_hearts, hp - 1)
	assert_eq(effects.get_child_count(), 1)
	assert_eq(effects.get_child(0).get_child_count(), 3)

	# Ranged miss directly into an adjacent wall (empty path) still draws a visible plasma ball.
	effects.clear()
	assert_true(main.attacks.try_ranged())
	assert_eq(main.turns.get_turn(), turn + 2)
	assert_eq(main.health.half_hearts, hp - 2)
	assert_eq(effects.get_child_count(), 1)
	var shot: PlasmaShot = effects.get_child(0) as PlasmaShot
	assert_not_null(shot)
	assert_gt(shot.position.distance_to(shot.destination), 0.0)
	assert_true(shot.impacts.is_empty())
	shot.flight.custom_step(0.2)
	assert_eq(shot.position, shot.destination)
	assert_eq(effects.get_child_count(), 1, "miss produces no burst")

	# A shove into empty space is free and produces no effects.
	effects.clear()
	_key(KEY_L)
	assert_eq(main.turns.get_turn(), turn + 2)
	assert_eq(main.health.half_hearts, hp - 2)
	assert_eq(effects.get_child_count(), 0)


func test_descent_rebuilds_attacks_and_clears_effects() -> void:
	_shoot(main.attacks.get_ranged_cone_cells()[0])
	assert_eq(effects.get_child_count(), 1)

	main.player.cell = main.floor_data.elevator_cell + Vector2i.LEFT
	_key(KEY_RIGHT)
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(main.floor_index, 2)
	assert_eq(main.turns.action_points, 1)
	assert_eq(effects.get_child_count(), 0, "floor transition clears previous attack flashes")
	assert_eq(main.attacks.get_targets(), main.enemies)

	var floor_two_demon: BasicDemon = main.enemies[0]
	floor_two_demon.cell = Facing.cell_front(main.player.cell, main.player.facing)
	_key(KEY_J)
	assert_false(floor_two_demon.is_alive())


func test_same_seed_and_combat_keys_give_the_same_result() -> void:
	var keys: Array[Key] = [KEY_E, KEY_K, KEY_RIGHT, KEY_J, KEY_K, KEY_DOWN, KEY_J, KEY_SPACE]
	var first := _run_sequence(keys)
	var second := _run_sequence(keys)
	assert_eq(second, first)


func _run_sequence(keys: Array[Key]) -> Array:
	var run_viewport := SubViewport.new()
	run_viewport.size = SCREEN
	add_child_autofree(run_viewport)
	var scene: Node2D = load(MAIN_SCENE).instantiate()
	scene.run_seed = 42
	run_viewport.add_child(scene)
	for key: Key in keys:
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			event.pressed = pressed
			run_viewport.push_input(event)
	var enemy_snapshot: Array = []
	for enemy: DamageableEntity in scene.enemies:
		enemy_snapshot.append([enemy.cell, enemy.hp, enemy.awake])
	var result := [
		scene.floor_data.to_ascii(),
		scene.player.cell,
		scene.player.facing,
		scene.turns.get_turn(),
		scene.health.half_hearts,
		enemy_snapshot,
	]
	run_viewport.free()
	return result


func _prepare_shove(scene: Node2D) -> BasicDemon:
	var demon: BasicDemon = scene.enemies[0]
	scene.player.facing = Facing.Dir.NORTH
	demon.cell = scene.player.cell + Vector2i.UP
	demon.awake = false
	scene.floor_data.grid.set_cell(demon.cell + Vector2i.UP, GridMapData.Cell.FLOOR)
	return demon


func test_shove_key_replays_with_same_seed() -> void:
	var results := []
	for run in 2:
		if run == 1:
			main.free()
			main = load(MAIN_SCENE).instantiate()
			viewport.add_child(main)
			await wait_process_frames(2)
		var demon := _prepare_shove(main)
		var origin := demon.cell
		_key(KEY_L)
		assert_false(demon.awake)
		assert_eq(demon.cell, origin + Vector2i.UP)
		var flash := main.get_node("World/AttackEffects").get_child(0)
		assert_eq(flash.get_child_count(), 2)
		assert_eq(flash.get_child(0).position, WorldConfig.cell_center(origin))
		assert_eq(flash.get_child(1).position, WorldConfig.cell_center(demon.cell))
		results.append([main.run_seed, main.turns.get_turn(), demon.cell, main.utility.cooldown_remaining])
	assert_eq(results[0], results[1])


func test_shove_button_dims_until_ready() -> void:
	var scene: Node2D = load(MAIN_SCENE).instantiate()
	scene.get_node("Hud").layer = 1000
	add_child_autofree(scene)
	await wait_process_frames(2)
	var demon := _prepare_shove(scene)
	var origin := demon.cell
	var button: TextureButton = scene.get_node("Hud/ActionButtons").find_child(GameActions.UTILITY, true, false)
	assert_eq(button.texture_normal.resource_path, scene.utility.ability.icon_path)
	_click_root_button(scene, GameActions.UTILITY)
	assert_eq(demon.cell, origin + Vector2i.UP)
	assert_lt(button.self_modulate.a, 1.0)
	_click_root_button(scene, GameActions.UTILITY)
	assert_eq(scene.turns.get_turn(), 0)
	assert_eq(scene.turns.action_points, 1)
	scene.turns.submit_action(TurnAction.wait())
	assert_eq(scene.turns.get_turn(), 1)
	for i in CombatConfig.SHOVE_COOLDOWN_TURNS:
		scene.turns.submit_action(TurnAction.wait())
	assert_eq(button.self_modulate.a, 1.0)
