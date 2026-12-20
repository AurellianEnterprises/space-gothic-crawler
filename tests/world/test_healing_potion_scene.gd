extends GutTest

const MAIN_SCENE := preload("res://scenes/main.tscn")
const SCREEN := Vector2i(1080, 1920)

var _active_main: Node2D


func after_each() -> void:
	if _active_main != null and is_instance_valid(_active_main):
		_active_main.free()
	_active_main = null


func _spawn_main(seed_value: int, depth: int, freeze_enemies: bool = false) -> Node2D:
	if _active_main != null and is_instance_valid(_active_main):
		_active_main.free()
	var scene := MAIN_SCENE.instantiate()
	scene.run_seed = seed_value
	scene.floor_index = depth
	add_child(scene)
	if freeze_enemies:
		scene._unregister_enemies()
	_active_main = scene
	return scene


func _key(physical_keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = physical_keycode
	event.pressed = true
	_active_main._player_input._unhandled_input(event)


func _dir_key(dir: Facing.Dir) -> Key:
	match dir:
		Facing.Dir.NORTH:
			return KEY_W
		Facing.Dir.SOUTH:
			return KEY_S
		Facing.Dir.WEST:
			return KEY_A
		Facing.Dir.EAST:
			return KEY_D
	return KEY_W


func _adjacent_open_cell_and_dir(main: Node2D, target: Vector2i) -> Dictionary:
	for dir: Facing.Dir in Facing.Dir.values():
		var candidate := target - Facing.offset(dir)
		if main.floor_data.grid.get_cell(candidate) == GridMapData.Cell.FLOOR \
				and main.floor_data.grid.is_walkable(candidate):
			var blocked := false
			for enemy: DamageableEntity in main.enemies:
				if enemy.is_alive() and enemy.cell == candidate:
					blocked = true
					break
			if not blocked:
				return {"cell": candidate, "dir": dir}
	return {}


func _find_floor_with_potion(seed_value: int, freeze_enemies: bool = false) -> Dictionary:
	for depth in range(1, 11):
		var main := _spawn_main(seed_value, depth, freeze_enemies)
		if not main.potions.is_empty():
			return {"main": main, "depth": depth}
	return {}


func _find_door_cell(grid: GridMapData) -> Vector2i:
	for y in grid.size.y:
		for x in grid.size.x:
			var cell := Vector2i(x, y)
			var kind := grid.get_cell(cell)
			if kind == GridMapData.Cell.DOOR_OPEN or kind == GridMapData.Cell.DOOR_CLOSED:
				return cell
	return Vector2i(-1, -1)


func test_some_floors_place_a_potion_on_valid_floor_and_same_seed_repeats_it() -> void:
	var potion_tex: Texture2D = load(WorldConfig.POTION_TEXTURE)
	var button_tex: Texture2D = load(WorldConfig.BUTTON_POTION_TEXTURE)
	assert_not_null(potion_tex)
	assert_not_null(button_tex)
	assert_eq(potion_tex.get_size(), Vector2.ONE * WorldConfig.TILE_SIZE)

	var floors_with_potion: Array[int] = []
	var floors_without_potion: Array[int] = []
	var first_cells: Dictionary[int, Vector2i] = {}

	for depth in range(1, 11):
		var main := _spawn_main(42, depth)
		var data: FloorData = main.floor_data
		var view: PotionView = main.get_node("World/Potions")
		assert_eq(view.get_child_count(), main.potions.size())
		assert_false(main.has_potion)
		assert_false(main.get_node("Hud/PotionButton").get_button().visible)
		if main.potions.is_empty():
			floors_without_potion.append(depth)
			continue

		floors_with_potion.append(depth)
		var potion: HealingPotion = main.potions[0]
		first_cells[depth] = potion.cell
		assert_eq(data.grid.get_cell(potion.cell), GridMapData.Cell.FLOOR)
		assert_true(data.grid.is_walkable(potion.cell))
		assert_ne(potion.cell, data.start_cell)
		assert_ne(potion.cell, data.elevator_cell)
		assert_ne(potion.cell, data.altar_room.get_center())
		assert_ne(potion.cell, data.upgrade_table_room.get_center())
		if main.demonstration != null:
			assert_ne(potion.cell, main.demonstration.cell)
		for enemy: DamageableEntity in main.enemies:
			assert_ne(potion.cell, enemy.cell)
		for hazard: Hazard in main.hazard_field.hazards:
			assert_false(hazard.cells.has(potion.cell))
		for chest: TreasureChest in main.chests:
			assert_ne(potion.cell, chest.cell)
		var sprite := view.get_child(0) as Sprite2D
		assert_eq(sprite.texture.resource_path, WorldConfig.POTION_TEXTURE)
		assert_eq(sprite.position, WorldConfig.cell_center(potion.cell))

	assert_false(floors_with_potion.is_empty(), "some generated floors must place a potion")
	assert_false(floors_without_potion.is_empty(), "not every floor should place a potion")

	for depth: int in floors_with_potion:
		var replay := _spawn_main(42, depth)
		assert_eq(replay.potions.size(), 1)
		assert_eq(replay.potions[0].cell, first_cells[depth])
	for depth: int in floors_without_potion:
		var replay := _spawn_main(42, depth)
		assert_true(replay.potions.is_empty())


func test_stepping_onto_potion_picks_it_up_without_healing_and_shows_drink_button() -> void:
	var found := _find_floor_with_potion(42, true)
	assert_false(found.is_empty())
	var main: Node2D = found["main"]
	var potion_cell: Vector2i = main.potions[0].cell
	var view: PotionView = main.get_node("World/Potions")
	var drink_button: TextureButton = main.get_node("Hud/PotionButton").get_button()
	var adj := _adjacent_open_cell_and_dir(main, potion_cell)
	assert_false(adj.is_empty())

	main.health.take_hit(3, main.player.cell + Vector2i.UP, main.player)
	assert_eq(main.health.half_hearts, 3)
	main.player.cell = adj["cell"]
	main._refresh()
	assert_false(main.has_potion)
	assert_false(drink_button.visible)

	_key(_dir_key(adj["dir"]))

	assert_eq(main.player.cell, potion_cell)
	assert_true(main.has_potion)
	assert_true(main.potions.is_empty())
	assert_eq(view.get_child_count(), 0)
	assert_eq(main.health.half_hearts, 3, "picking up a potion must not heal automatically")
	assert_true(drink_button.visible)


func test_drinking_held_potion_heals_one_whole_heart_clamped_to_max_and_consumes_it() -> void:
	var found := _find_floor_with_potion(42, true)
	assert_false(found.is_empty())
	var main: Node2D = found["main"]
	var drink_button: TextureButton = main.get_node("Hud/PotionButton").get_button()

	# Pressing drink without a potion does nothing.
	main.health.take_hit(3, main.player.cell + Vector2i.UP, main.player)
	var turn_before: int = main.turns.get_turn()
	_key(KEY_H)
	assert_eq(main.health.half_hearts, 3)
	assert_eq(main.turns.get_turn(), turn_before)

	# Pick up the floor potion, then click the drink button to restore 2 half-hearts (3 -> 5).
	var adj := _adjacent_open_cell_and_dir(main, main.potions[0].cell)
	assert_false(adj.is_empty())
	main.player.cell = adj["cell"]
	main._refresh()
	_key(_dir_key(adj["dir"]))
	assert_true(main.has_potion)
	assert_true(drink_button.visible)

	turn_before = main.turns.get_turn()
	drink_button.pressed.emit()
	Input.flush_buffered_events()
	assert_false(main.has_potion)
	assert_false(drink_button.visible)
	assert_eq(main.health.half_hearts, 5)
	assert_eq(main.turns.get_turn(), turn_before, "drinking a potion is a free action")

	# Missing only 1 half-heart (5/6) clamps at max (6/6) and still consumes the potion.
	main.has_potion = true
	main._refresh()
	assert_true(drink_button.visible)
	drink_button.pressed.emit()
	Input.flush_buffered_events()
	assert_false(main.has_potion)
	assert_false(drink_button.visible)
	assert_eq(main.health.half_hearts, main.health.max_half_hearts)

	# At full health (6/6), drinking does not exceed max and consumes the potion.
	main.has_potion = true
	main._refresh()
	_key(KEY_H)
	assert_false(main.has_potion)
	assert_false(drink_button.visible)
	assert_eq(main.health.half_hearts, main.health.max_half_hearts)


func test_holding_potion_leaves_second_potion_on_floor_and_persists_across_floors() -> void:
	var found := _find_floor_with_potion(42, true)
	assert_false(found.is_empty())
	var main: Node2D = found["main"]
	var potion_cell: Vector2i = main.potions[0].cell
	var view: PotionView = main.get_node("World/Potions")
	var drink_button: TextureButton = main.get_node("Hud/PotionButton").get_button()
	var adj := _adjacent_open_cell_and_dir(main, potion_cell)
	assert_false(adj.is_empty())

	# Already holding a potion -> stepping onto another potion leaves it on the floor.
	main.has_potion = true
	main.player.cell = adj["cell"]
	main._refresh()
	_key(_dir_key(adj["dir"]))

	assert_eq(main.player.cell, potion_cell)
	assert_true(main.has_potion)
	assert_eq(main.potions.size(), 1)
	assert_eq(main.potions[0].cell, potion_cell)
	assert_eq(view.get_child_count(), 1)

	# Step off, drink the held potion, then step back on to pick up the second one.
	_key(_dir_key(Facing.opposite(adj["dir"])))
	assert_eq(main.player.cell, adj["cell"])
	_key(KEY_H)
	assert_false(main.has_potion)
	assert_eq(main.potions.size(), 1)

	_key(_dir_key(adj["dir"]))
	assert_true(main.has_potion)
	assert_true(main.potions.is_empty())
	assert_eq(view.get_child_count(), 0)

	# Held potion survives descending to the next floor, and clears on restart.
	var elev_adj := _adjacent_open_cell_and_dir(main, main.floor_data.elevator_cell)
	if not elev_adj.is_empty() and main.floor_index < main.LAST_FLOOR:
		var next_floor: int = main.floor_index + 1
		main.player.cell = elev_adj["cell"]
		main._refresh()
		_key(_dir_key(elev_adj["dir"]))
		main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()
		assert_eq(main.floor_index, next_floor)
		assert_true(main.has_potion)
		assert_true(drink_button.visible)

	main.restart()
	assert_false(main.has_potion)
	assert_false(drink_button.visible)


func test_drink_button_fits_portrait_hud_without_overlap() -> void:
	var viewport := SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	var main: Node2D = MAIN_SCENE.instantiate()
	main.run_seed = 42
	viewport.add_child(main)
	main.has_potion = true
	main._refresh()
	await wait_process_frames(2)

	var button: TextureButton = main.get_node("Hud/PotionButton").get_button()
	var rect := button.get_global_rect()
	assert_true(button.visible)
	assert_eq(rect.size, Vector2.ONE * InputConfig.POTION_BUTTON_SIZE)
	assert_lt(rect.size.x, float(InputConfig.BUTTON_SIZE), "drink button is smaller than main buttons")
	assert_true(Rect2(Vector2.ZERO, SCREEN).encloses(rect), "drink button fits on screen")
	var action_row: Control = main.get_node("Hud/ActionButtons").get_child(0)
	assert_false(rect.intersects(action_row.get_global_rect()), "clear of action buttons")
	var currency_row: Control = main.get_node("Hud/CurrencyCounter/Row")
	assert_false(rect.intersects(currency_row.get_global_rect()), "clear of currency counter")


func test_midfloor_saves_restore_potions_and_held_state_and_reject_invalid_data() -> void:
	var found := _find_floor_with_potion(42, true)
	assert_false(found.is_empty())
	var main: Node2D = found["main"]
	var potion_cell: Vector2i = main.potions[0].cell

	# Round-trip floor potion while not holding one.
	var floor_snap := RunSnapshot.capture(main)
	var restored_floor := _spawn_main(42, 1, true)
	assert_eq(
		RunSnapshot.restore(restored_floor, JSON.parse_string(JSON.stringify(floor_snap))), OK
	)
	assert_eq(restored_floor.potions.size(), 1)
	assert_eq(restored_floor.potions[0].cell, potion_cell)
	assert_false(restored_floor.has_potion)
	assert_eq(restored_floor.get_node("World/Potions").get_child_count(), 1)
	assert_false(restored_floor.get_node("Hud/PotionButton").get_button().visible)

	# Standing on a floor potion while already holding one round-trips cleanly.
	restored_floor.has_potion = true
	restored_floor.player.cell = potion_cell
	restored_floor._refresh()
	var both_snap := RunSnapshot.capture(restored_floor)
	var restored_both := _spawn_main(42, 1, true)
	assert_eq(
		RunSnapshot.restore(restored_both, JSON.parse_string(JSON.stringify(both_snap))), OK
	)
	assert_true(restored_both.has_potion)
	assert_eq(restored_both.potions.size(), 1)
	assert_eq(restored_both.potions[0].cell, potion_cell)
	assert_true(restored_both.get_node("Hud/PotionButton").get_button().visible)

	# Pick up potion and round-trip held state with empty floor.
	var fresh := _spawn_main(42, found["depth"], true)
	var adj := _adjacent_open_cell_and_dir(fresh, potion_cell)
	assert_false(adj.is_empty())
	fresh.player.cell = adj["cell"]
	fresh._refresh()
	_key(_dir_key(adj["dir"]))
	assert_true(fresh.has_potion)
	assert_true(fresh.potions.is_empty())

	var held_snap := RunSnapshot.capture(fresh)
	var restored_held := _spawn_main(42, 1, true)
	assert_eq(
		RunSnapshot.restore(restored_held, JSON.parse_string(JSON.stringify(held_snap))), OK
	)
	assert_true(restored_held.has_potion)
	assert_true(restored_held.potions.is_empty())
	assert_eq(restored_held.get_node("World/Potions").get_child_count(), 0)
	assert_true(restored_held.get_node("Hud/PotionButton").get_button().visible)

	# Invalid potion data is rejected without mutating the live scene.
	var bad_start := floor_snap.duplicate(true)
	bad_start.potions = [[restored_held.floor_data.start_cell.x, restored_held.floor_data.start_cell.y]]
	assert_eq(RunSnapshot.restore(restored_held, bad_start), ERR_INVALID_DATA)
	assert_true(restored_held.has_potion)

	var bad_elevator := floor_snap.duplicate(true)
	bad_elevator.potions = [[restored_held.floor_data.elevator_cell.x, restored_held.floor_data.elevator_cell.y]]
	assert_eq(RunSnapshot.restore(restored_held, bad_elevator), ERR_INVALID_DATA)

	var door_cell := _find_door_cell(restored_held.floor_data.grid)
	assert_ne(door_cell, Vector2i(-1, -1))
	var bad_door := floor_snap.duplicate(true)
	bad_door.potions = [[door_cell.x, door_cell.y]]
	assert_eq(RunSnapshot.restore(restored_held, bad_door), ERR_INVALID_DATA)

	var bad_dup := floor_snap.duplicate(true)
	bad_dup.potions = [[potion_cell.x, potion_cell.y], [potion_cell.x, potion_cell.y]]
	assert_eq(RunSnapshot.restore(restored_held, bad_dup), ERR_INVALID_DATA)

	var bad_held := floor_snap.duplicate(true)
	bad_held.has_potion = "yes"
	assert_eq(RunSnapshot.restore(restored_held, bad_held), ERR_INVALID_DATA)

	# Reject potion on a hazard tile.
	var hazard_floor := _spawn_main(42, 4, true)
	assert_false(hazard_floor.hazard_field.hazards.is_empty())
	var hazard_cell: Vector2i = hazard_floor.hazard_field.hazards[0].cells[0]
	var bad_hazard := RunSnapshot.capture(hazard_floor)
	bad_hazard.potions = [[hazard_cell.x, hazard_cell.y]]
	assert_eq(RunSnapshot.restore(hazard_floor, bad_hazard), ERR_INVALID_DATA)

	# Reject potion on a chest tile.
	for depth in range(1, 11):
		var chest_floor := _spawn_main(42, depth, true)
		if not chest_floor.chests.is_empty():
			var chest_cell: Vector2i = chest_floor.chests[0].cell
			var bad_chest := RunSnapshot.capture(chest_floor)
			bad_chest.potions = [[chest_cell.x, chest_cell.y]]
			assert_eq(RunSnapshot.restore(chest_floor, bad_chest), ERR_INVALID_DATA)
			break

	# Older v2 saves without "potions" or "has_potion" restore cleanly.
	var legacy := floor_snap.duplicate(true)
	legacy.erase("potions")
	legacy.erase("has_potion")
	var restored_legacy := _spawn_main(42, 1, true)
	assert_eq(RunSnapshot.restore(restored_legacy, legacy), OK)
	assert_true(restored_legacy.potions.is_empty())
	assert_false(restored_legacy.has_potion)
	assert_eq(restored_legacy.get_node("World/Potions").get_child_count(), 0)
	assert_false(restored_legacy.get_node("Hud/PotionButton").get_button().visible)
