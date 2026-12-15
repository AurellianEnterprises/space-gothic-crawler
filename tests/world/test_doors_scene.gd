extends GutTest
## Scene-level tests for Doors v1 (#92): free toggling via wait/interact, occupancy blocking,
## movement/sight/shot blocking, generator determinism, and RunSnapshot round-trip.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)


func _spawn_main(seed_value: int = 42, depth: int = 1) -> Node2D:
	var main: Node2D = load(MAIN_SCENE).instantiate()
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


func _interact_button(main: Node2D) -> TextureButton:
	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	return buttons.find_child(String(GameActions.WAIT_INTERACT), true, false) as TextureButton


func _move_key_for(dir: Facing.Dir) -> Key:
	match dir:
		Facing.Dir.NORTH:
			return KEY_W
		Facing.Dir.EAST:
			return KEY_D
		Facing.Dir.SOUTH:
			return KEY_S
		Facing.Dir.WEST:
			return KEY_A
	return KEY_W


func _find_door_with_sides(main: Node2D, desired_type: GridMapData.Cell) -> Dictionary:
	var grid: GridMapData = main.floor_data.grid
	for y in grid.size.y:
		for x in grid.size.x:
			var door := Vector2i(x, y)
			if grid.get_cell(door) != desired_type:
				continue
			for dir: Facing.Dir in Facing.Dir.values():
				var step := Facing.offset(dir)
				var behind := door - step
				var beyond := door + step
				if grid.get_cell(behind) == GridMapData.Cell.FLOOR and grid.get_cell(beyond) != GridMapData.Cell.WALL:
					return {"door": door, "behind": behind, "beyond": beyond, "facing": dir}
	return {}


func _find_any_door_of_type(grid: GridMapData, desired_type: GridMapData.Cell) -> Vector2i:
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			if grid.get_cell(cell) == desired_type:
				return cell
	return Vector2i(-1, -1)


func _seeded_break(seed_value: int) -> Dictionary:
	var main := _spawn_main(seed_value)
	var spot := _find_door_with_sides(main, GridMapData.Cell.DOOR_CLOSED)
	main.player.cell = spot.behind
	var demon := BasicDemon.new(spot.beyond, main.floor_data.grid, main.player)
	demon.awake = true
	demon.take_turn(1)
	demon.take_turn(2)
	return {"doors": RunSnapshot.capture(main).doors, "actor": demon.to_dict()}


func test_same_seed_and_inputs_reproduce_break_and_step() -> void:
	assert_eq(_seeded_break(42), _seeded_break(42))


func test_toggle_and_break_noise_and_broken_save() -> void:
	var main := _spawn_main(42)
	var spot := _find_door_with_sides(main, GridMapData.Cell.DOOR_CLOSED)
	var door: Vector2i = spot.door
	var grid: GridMapData = main.floor_data.grid
	main.player.cell = spot.behind
	main.player.facing = spot.facing
	var listener := SwarmUnit.new(spot.beyond, grid, main.player)
	main.noise_bus.register_listener(listener)
	for i in 2:
		listener.awake = false
		assert_true(main._try_toggle_door())
		assert_true(listener.awake)
		var bubble: NoiseBubble = main._noise_effects.get_child(-1)
		assert_eq(bubble.source_cell, door)
		assert_eq(bubble.loudness, ceili(CombatConfig.DOOR_BREAK_NOISE * 0.25))
	listener.awake = false
	var demon := BasicDemon.new(spot.beyond, grid, main.player)
	demon.awake = true
	demon.take_turn(1)
	assert_true(listener.awake)
	var loud: NoiseBubble = main._noise_effects.get_child(-1)
	assert_eq(loud.source_cell, door)
	assert_eq(loud.loudness, CombatConfig.DOOR_BREAK_NOISE)
	assert_false(main._try_toggle_door())
	assert_eq(main._floor_view.get_cell_atlas_coords(door), Vector2i(GridMapData.Cell.DOOR_BROKEN, 0))
	var snap := RunSnapshot.capture(main)
	var restored := _spawn_main(7)
	assert_eq(restored.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	assert_eq(restored.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_BROKEN)
	assert_eq(RunSnapshot.capture(restored), snap)
	assert_false(restored._try_toggle_door())
	for row in snap.doors:
		if row.has("broken"):
			row.open = false
			assert_eq(RunSnapshot.validate(snap), ERR_INVALID_DATA)


func test_facing_door_lights_button_and_toggles_without_spending_turn() -> void:
	var main := _spawn_main(42, 1)
	var spot := _find_door_with_sides(main, GridMapData.Cell.DOOR_OPEN)
	assert_false(spot.is_empty())
	var door: Vector2i = spot["door"]
	var floor_view: FloorView = main.get_node("World/FloorView")
	var button := _interact_button(main)

	# Keep enemies out of the doorway and track an awake demon to confirm no enemy turn runs.
	var watcher: BasicDemon
	for enemy in main.enemies:
		if enemy is BasicDemon:
			watcher = enemy
			watcher.awake = true
			break
	assert_not_null(watcher)
	var watcher_start := watcher.cell

	main.player.cell = spot["behind"]
	main.player.facing = spot["facing"]
	main._refresh()
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)
	assert_eq(floor_view.get_cell_atlas_coords(door), Vector2i(GridMapData.Cell.DOOR_OPEN, 0))

	var turn_before: int = main.turns.get_turn()
	_key(KEY_SPACE)
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(floor_view.get_cell_atlas_coords(door), Vector2i(GridMapData.Cell.DOOR_CLOSED, 0))
	assert_eq(main.turns.get_turn(), turn_before, "closing a door is a free action")
	assert_eq(watcher.cell, watcher_start, "enemies do not act on a free door close")
	assert_true(main.can_interact(), "button stays lit while still facing the closed door")
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	_key(KEY_SPACE)
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	assert_eq(floor_view.get_cell_atlas_coords(door), Vector2i(GridMapData.Cell.DOOR_OPEN, 0))
	assert_eq(main.turns.get_turn(), turn_before, "opening a door is a free action")
	assert_eq(watcher.cell, watcher_start, "enemies do not act on a free door open")

	# Turning to a non-interactable direction dims the button and makes SPACE wait (spending a turn).
	var turned_away := false
	for dir: Facing.Dir in Facing.Dir.values():
		if dir == spot["facing"]:
			continue
		main.player.facing = dir
		main._refresh()
		if not main.can_interact():
			turned_away = true
			break
	assert_true(turned_away, "should find a non-interactable facing from behind the doorway")
	assert_eq(button.self_modulate, Color.WHITE)
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), turn_before + 1)


func test_occupied_door_cannot_be_closed_and_dims_button() -> void:
	var main := _spawn_main(42, 1)
	var spot := _find_door_with_sides(main, GridMapData.Cell.DOOR_OPEN)
	assert_false(spot.is_empty())
	var door: Vector2i = spot["door"]
	var button := _interact_button(main)

	var blocker: BasicDemon
	for enemy in main.enemies:
		if enemy is BasicDemon:
			blocker = enemy
			break
	assert_not_null(blocker)
	blocker.cell = door
	blocker.awake = false
	main.player.cell = spot["behind"]
	main.player.facing = spot["facing"]
	main._refresh()

	assert_false(main.can_interact(), "occupied door must not light the interact button")
	assert_eq(button.self_modulate, Color.WHITE)
	var turn_before: int = main.turns.get_turn()
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), turn_before + 1, "SPACE falls through to wait when doorway is occupied")
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_OPEN, "door stays open")

	# Once the enemy dies, the doorway can be closed again for free.
	blocker.take_damage(blocker.hp)
	main._refresh()
	assert_true(main.can_interact())
	var turn_after_kill: int = main.turns.get_turn()
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), turn_after_kill)
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)


func test_special_interactions_keep_priority_over_doors() -> void:
	var main := _spawn_main(42, 1)
	var altar: Vector2i = main.floor_data.altar_room.get_center()
	var front := Facing.cell_front(altar, Facing.Dir.NORTH)
	main.floor_data.grid.set_cell(front, GridMapData.Cell.DOOR_CLOSED)
	main.player.cell = altar
	main.player.facing = Facing.Dir.NORTH
	main._refresh()

	assert_true(main.can_interact())
	_key(KEY_SPACE)
	assert_true(main.sanctification.is_sanctified(1), "altar interaction ran first")
	assert_eq(main.floor_data.grid.get_cell(front), GridMapData.Cell.DOOR_CLOSED, "door stayed untouched")


func test_closed_door_blocks_movement_sight_and_shots_until_opened() -> void:
	var main := _spawn_main(42, 1)
	var spot := _find_door_with_sides(main, GridMapData.Cell.DOOR_OPEN)
	assert_false(spot.is_empty())
	var door: Vector2i = spot["door"]
	var behind: Vector2i = spot["behind"]
	var beyond: Vector2i = spot["beyond"]
	var facing: Facing.Dir = spot["facing"]

	# Isolate one sleeping demon directly on the other side of the closed door.
	var demon: BasicDemon
	for enemy in main.enemies.duplicate():
		if enemy is BasicDemon and demon == null:
			demon = enemy
		else:
			main.turns.unregister_actor(enemy)
			main._remove_enemy(enemy)
	assert_not_null(demon)
	main.floor_data.grid.set_cell(beyond, GridMapData.Cell.FLOOR)
	demon.cell = beyond
	demon.awake = false
	main.floor_data.grid.set_cell(door, GridMapData.Cell.DOOR_CLOSED)
	main.player.cell = behind
	main.player.facing = facing
	main._refresh()

	# 1. Movement into the closed door is blocked and free.
	var turn_start: int = main.turns.get_turn()
	_key(_move_key_for(facing))
	assert_eq(main.player.cell, behind, "closed door blocks knight movement")
	assert_eq(main.turns.get_turn(), turn_start)

	# 2. Sight is blocked: waiting does not wake the demon through the closed door.
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_false(demon.awake, "sleeping demon stays asleep behind closed door")

	# 3. Shots are blocked: ranged shot stops at the closed door without hurting the demon.
	var hp_before := demon.hp
	assert_true(main.attacks.try_ranged())
	assert_eq(demon.hp, hp_before, "closed door stops ranged shot")
	assert_false(demon.awake)

	# 4. Opening the door for free lets the next shot hit and wakes the demon on its turn.
	var turn_before_open: int = main.turns.get_turn()
	_key(KEY_SPACE)
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	assert_eq(main.turns.get_turn(), turn_before_open)
	assert_true(main.attacks.try_ranged())
	assert_eq(demon.hp, hp_before - CombatConfig.RANGED_DAMAGE, "shot passes through open door")
	assert_true(demon.awake, "demon sees knight once door is open")

	# 5. The awake demon breaks the door without entering it.
	demon.cell = beyond
	main.floor_data.grid.set_cell(door, GridMapData.Cell.DOOR_CLOSED)
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_BROKEN)
	assert_eq(demon.cell, beyond)
	assert_false(main._try_toggle_door())
	_key(_move_key_for(facing))
	assert_eq(main.player.cell, door, "knight walks through a broken frame")


func test_knight_walks_into_open_doorway() -> void:
	var main := _spawn_main(42)
	var spot := _find_door_with_sides(main, GridMapData.Cell.DOOR_CLOSED)
	var door: Vector2i = spot.door
	var facing: Facing.Dir = spot.facing
	main.player.cell = spot.behind
	main.player.facing = facing
	main._refresh()
	_key(KEY_SPACE)
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	_key(_move_key_for(facing))
	assert_eq(main.player.cell, door, "knight walks into open doorway")


func test_run_snapshot_round_trips_door_states_and_rejects_bad_door_data() -> void:
	# Floor 4 has non-special rooms so generated floors have both open and closed doors.
	var chosen_seed := -1
	var closed_door := Vector2i(-1, -1)
	var open_door := Vector2i(-1, -1)
	for s in range(1, 50):
		var floor_data := FloorGenerator.generate(s, 4)
		closed_door = _find_any_door_of_type(floor_data.grid, GridMapData.Cell.DOOR_CLOSED)
		open_door = _find_any_door_of_type(floor_data.grid, GridMapData.Cell.DOOR_OPEN)
		if closed_door != Vector2i(-1, -1) and open_door != Vector2i(-1, -1):
			chosen_seed = s
			break
	assert_ne(chosen_seed, -1, "should find a floor with both open and closed generated doors")

	var source := _spawn_main(chosen_seed, 4)
	# Flip both doors: open the generated-closed door and stand in it; close the generated-open door.
	source.floor_data.grid.set_cell(closed_door, GridMapData.Cell.DOOR_OPEN)
	source.floor_data.grid.set_cell(open_door, GridMapData.Cell.DOOR_CLOSED)
	source.player.cell = closed_door

	var snap := RunSnapshot.capture(source)
	var decoded: Variant = JSON.parse_string(JSON.stringify(snap))
	var target := _spawn_main(999, 1)
	assert_eq(target.resume_from(decoded), OK, "knight standing in opened doorway restores cleanly")
	assert_eq(target.floor_data.grid.get_cell(closed_door), GridMapData.Cell.DOOR_OPEN)
	assert_eq(target.floor_data.grid.get_cell(open_door), GridMapData.Cell.DOOR_CLOSED)
	var target_view: FloorView = target.get_node("World/FloorView")
	assert_eq(target_view.get_cell_atlas_coords(closed_door), Vector2i(GridMapData.Cell.DOOR_OPEN, 0))
	assert_eq(target_view.get_cell_atlas_coords(open_door), Vector2i(GridMapData.Cell.DOOR_CLOSED, 0))
	assert_eq(RunSnapshot.capture(target), snap)

	# Invalid door payloads are rejected without mutating target.
	var bad_null := snap.duplicate(true)
	bad_null["doors"] = null
	assert_eq(RunSnapshot.validate(bad_null), ERR_INVALID_DATA)

	var bad_not_array := snap.duplicate(true)
	bad_not_array["doors"] = "bad"
	assert_eq(RunSnapshot.validate(bad_not_array), ERR_INVALID_DATA)

	var bad_missing_door := snap.duplicate(true)
	bad_missing_door["doors"].pop_back()
	assert_eq(RunSnapshot.validate(bad_missing_door), ERR_INVALID_DATA)

	var bad_duplicate := snap.duplicate(true)
	bad_duplicate["doors"][0] = bad_duplicate["doors"][1].duplicate(true)
	assert_eq(RunSnapshot.validate(bad_duplicate), ERR_INVALID_DATA)

	var bad_non_door := snap.duplicate(true)
	bad_non_door["doors"][0]["cell"] = [source.floor_data.start_cell.x, source.floor_data.start_cell.y]
	assert_eq(RunSnapshot.validate(bad_non_door), ERR_INVALID_DATA)

	var bad_open_type := snap.duplicate(true)
	bad_open_type["doors"][0]["open"] = 1
	assert_eq(RunSnapshot.validate(bad_open_type), ERR_INVALID_DATA)

	# Version 1 saves stay floor-start only and reject a doors field.
	var bad_v1_doors := snap.duplicate(true)
	bad_v1_doors["format_version"] = 1
	for field in ["cell", "facing", "table_state", "miniboss_defeated", "enemies"]:
		bad_v1_doors.erase(field)
	assert_eq(RunSnapshot.validate(bad_v1_doors), ERR_INVALID_DATA)

	# Standing inside a door marked closed in the snapshot is rejected.
	var bad_standing_in_closed := snap.duplicate(true)
	for entry: Dictionary in bad_standing_in_closed["doors"]:
		if entry["cell"] == [closed_door.x, closed_door.y]:
			entry["open"] = false
	assert_eq(RunSnapshot.validate(bad_standing_in_closed), ERR_INVALID_DATA)
	assert_eq(target.resume_from(bad_standing_in_closed), ERR_INVALID_DATA)
	assert_eq(RunSnapshot.capture(target), snap, "rejected snapshot does not mutate live scene")


func test_legacy_v2_snapshot_without_doors_restores_all_doors_open() -> void:
	var chosen_seed := -1
	var closed_doors: Array[Vector2i] = []
	for s in range(1, 100):
		var floor_data := FloorGenerator.generate(s, 4)
		closed_doors.clear()
		for y in floor_data.grid.size.y:
			for x in floor_data.grid.size.x:
				var cell := Vector2i(x, y)
				if floor_data.grid.get_cell(cell) == GridMapData.Cell.DOOR_CLOSED:
					closed_doors.append(cell)
		if closed_doors.size() >= 2:
			chosen_seed = s
			break
	assert_ne(chosen_seed, -1, "should find a floor with at least two generated-closed doors")

	var source := _spawn_main(chosen_seed, 4)
	var knight_door := closed_doors[0]
	var enemy_door := closed_doors[1]
	# Simulate pre-door gameplay where both doorways were open and occupied by actors.
	source.floor_data.grid.set_cell(knight_door, GridMapData.Cell.DOOR_OPEN)
	source.floor_data.grid.set_cell(enemy_door, GridMapData.Cell.DOOR_OPEN)
	source.player.cell = knight_door
	var occupant: DamageableEntity = source.enemies[0]
	occupant.cell = enemy_door

	var legacy_v2 := RunSnapshot.capture(source)
	legacy_v2.erase("doors")
	var decoded: Variant = JSON.parse_string(JSON.stringify(legacy_v2))

	var target := _spawn_main(999, 1)
	assert_eq(RunSnapshot.validate(decoded), OK)
	assert_eq(target.resume_from(decoded), OK, "legacy v2 save without doors restores with actors in doorways")
	assert_eq(target.player.cell, knight_door)
	assert_eq(target.enemies[0].cell, enemy_door)
	var target_view: FloorView = target.get_node("World/FloorView")
	for y in target.floor_data.grid.size.y:
		for x in target.floor_data.grid.size.x:
			var cell := Vector2i(x, y)
			assert_ne(
				target.floor_data.grid.get_cell(cell),
				GridMapData.Cell.DOOR_CLOSED,
				"every door in a legacy v2 save restores open"
			)
	assert_eq(target_view.get_cell_atlas_coords(knight_door), Vector2i(GridMapData.Cell.DOOR_OPEN, 0))
	assert_eq(target_view.get_cell_atlas_coords(enemy_door), Vector2i(GridMapData.Cell.DOOR_OPEN, 0))
	var recaptured := RunSnapshot.capture(target)
	assert_true(recaptured.has("doors"))
	for entry: Dictionary in recaptured["doors"]:
		assert_true(entry["open"])


func test_same_seed_and_door_actions_are_deterministic() -> void:
	var a := _spawn_main(77, 4)
	var b := _spawn_main(77, 4)
	assert_eq(a.floor_data.to_ascii(), b.floor_data.to_ascii())
	var spot := _find_door_with_sides(a, GridMapData.Cell.DOOR_OPEN)
	assert_false(spot.is_empty())
	for scene in [a, b]:
		scene.player.cell = spot["behind"]
		scene.player.facing = spot["facing"]
		scene._refresh()
		assert_true(scene._try_interact())
		assert_true(scene.turns.submit_action(TurnAction.wait()))
		assert_true(scene._try_interact())
	assert_eq(RunSnapshot.capture(a), RunSnapshot.capture(b))


func test_free_door_toggle_autosaves_active_slot() -> void:
	var temp_dir := "user://".path_join("test_doors_save_%d_%d" % [Time.get_ticks_usec(), get_instance_id()])
	DirAccess.make_dir_recursive_absolute(temp_dir)
	var slots := SaveSlots.new(temp_dir)
	var main: Node2D = load(MAIN_SCENE).instantiate()
	main.run_seed = 42
	main.floor_index = 1
	main.active_slot = 1
	main.save_slots = slots
	viewport.add_child(main)

	var spot := _find_door_with_sides(main, GridMapData.Cell.DOOR_OPEN)
	assert_false(spot.is_empty())
	main.player.cell = spot["behind"]
	main.player.facing = spot["facing"]
	main._refresh()
	var before: Dictionary = slots.read(1)["snapshot"]
	assert_true(main._try_interact())
	var after: Dictionary = slots.read(1)["snapshot"]
	assert_ne(after, before, "toggling a door rewrites the active slot without waiting for a turn")
	assert_eq(after, RunSnapshot.capture(main))

	main.free()
	var dir := DirAccess.open(temp_dir)
	if dir != null:
		for file: String in dir.get_files():
			DirAccess.remove_absolute(temp_dir.path_join(file))
	DirAccess.remove_absolute(temp_dir)
