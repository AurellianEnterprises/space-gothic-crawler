extends GutTest

const MAIN_SCENE := preload("res://scenes/main.tscn")

var _active_main: Node2D


func after_each() -> void:
	if _active_main != null and is_instance_valid(_active_main):
		_active_main.free()
	_active_main = null


func _spawn_main(seed_value: int, depth: int) -> Node2D:
	if _active_main != null and is_instance_valid(_active_main):
		_active_main.free()
	var scene := MAIN_SCENE.instantiate()
	scene.run_seed = seed_value
	scene.floor_index = depth
	add_child(scene)
	_active_main = scene
	return scene


func _key(physical_keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = physical_keycode
	event.pressed = true
	_active_main._player_input._unhandled_input(event)


func _adjacent_open_cell_and_facing(main: Node2D, target: Vector2i) -> Dictionary:
	for dir: Facing.Dir in Facing.Dir.values():
		var candidate := target - Facing.offset(dir)
		if main.floor_data.grid.get_cell(candidate) == GridMapData.Cell.FLOOR:
			return {"cell": candidate, "facing": dir}
	return {}


func _find_floor_with_chest(seed_value: int) -> Dictionary:
	for depth in range(1, 11):
		var main := _spawn_main(seed_value, depth)
		if not main.chests.is_empty():
			return {"main": main, "depth": depth}
	return {}


func test_some_floors_place_a_chest_on_valid_floor_and_same_seed_repeats_it() -> void:
	var closed_tex: Texture2D = load(WorldConfig.CHEST_CLOSED_TEXTURE)
	var open_tex: Texture2D = load(WorldConfig.CHEST_OPEN_TEXTURE)
	assert_not_null(closed_tex)
	assert_not_null(open_tex)
	assert_ne(WorldConfig.CHEST_CLOSED_TEXTURE, WorldConfig.CHEST_OPEN_TEXTURE)
	assert_eq(closed_tex.get_size(), Vector2.ONE * WorldConfig.TILE_SIZE)
	assert_eq(open_tex.get_size(), Vector2.ONE * WorldConfig.TILE_SIZE)

	var floors_with_chest: Array[int] = []
	var floors_without_chest: Array[int] = []
	var first_cells: Dictionary[int, Vector2i] = {}

	for depth in range(1, 11):
		var main := _spawn_main(42, depth)
		var data: FloorData = main.floor_data
		var view: ChestView = main.get_node("World/Chests")
		assert_eq(view.get_child_count(), main.chests.size())
		if main.chests.is_empty():
			floors_without_chest.append(depth)
			continue

		floors_with_chest.append(depth)
		var chest: TreasureChest = main.chests[0]
		first_cells[depth] = chest.cell
		assert_false(chest.opened)
		assert_eq(data.grid.get_cell(chest.cell), GridMapData.Cell.FLOOR)
		assert_ne(chest.cell, data.start_cell)
		assert_ne(chest.cell, data.elevator_cell)
		assert_ne(chest.cell, data.altar_room.get_center())
		assert_ne(chest.cell, data.upgrade_table_room.get_center())
		for enemy: DamageableEntity in main.enemies:
			assert_ne(chest.cell, enemy.cell)
		for hazard: Hazard in main.hazard_field.hazards:
			assert_false(hazard.cells.has(chest.cell))
		var sprite := view.get_child(0) as Sprite2D
		assert_eq(sprite.texture.resource_path, WorldConfig.CHEST_CLOSED_TEXTURE)
		assert_eq(sprite.position, WorldConfig.cell_center(chest.cell))

	assert_false(floors_with_chest.is_empty(), "some generated floors must place a chest")
	assert_false(floors_without_chest.is_empty(), "not every floor should place a chest")

	# Replaying the same seed repeats the exact same chest placement.
	for depth: int in floors_with_chest:
		var replay := _spawn_main(42, depth)
		assert_eq(replay.chests.size(), 1)
		assert_eq(replay.chests[0].cell, first_cells[depth])
	for depth: int in floors_without_chest:
		var replay := _spawn_main(42, depth)
		assert_true(replay.chests.is_empty())


func test_interacting_with_closed_chest_adds_two_currency_and_open_chest_adds_nothing() -> void:
	var found := _find_floor_with_chest(42)
	assert_false(found.is_empty())
	var main: Node2D = found["main"]
	var chest: TreasureChest = main.chests[0]
	var view: ChestView = main.get_node("World/Chests")
	var button := main.get_node("Hud/ActionButtons").find_child(
		String(GameActions.WAIT_INTERACT), true, false
	) as TextureButton
	var adj := _adjacent_open_cell_and_facing(main, chest.cell)
	assert_false(adj.is_empty())

	# Adjacent facing away -> cannot open chest.
	main.player.cell = adj["cell"]
	main.player.facing = Facing.opposite(adj["facing"])
	main._refresh()
	assert_false(main._can_open_chest())

	# Adjacent facing the closed chest -> interact lights up and opens it for +2 currency.
	main.player.facing = adj["facing"]
	main._refresh()
	assert_true(main._can_open_chest())
	assert_true(main.can_interact())
	assert_eq(button.self_modulate, InputConfig.INTERACT_ACTIVE_TINT)

	var turn_before: int = main.turns.get_turn()
	var start_currency: int = main.currency.total
	_key(KEY_SPACE)

	assert_true(chest.opened)
	assert_eq(main.currency.total, start_currency + 2)
	assert_eq(main.turns.get_turn(), turn_before, "opening a chest is a free interact action")
	var sprite := view.get_child(0) as Sprite2D
	assert_eq(sprite.texture.resource_path, WorldConfig.CHEST_OPEN_TEXTURE)
	assert_false(main._can_open_chest())
	assert_false(main.can_interact())
	assert_eq(button.self_modulate, Color.WHITE)

	# Interacting again while facing or standing on the open chest adds nothing.
	_key(KEY_SPACE)
	assert_eq(main.currency.total, start_currency + 2)
	assert_eq(main.turns.get_turn(), turn_before + 1, "open chest falls through to normal wait")

	main.player.cell = chest.cell
	main._refresh()
	assert_false(main._can_open_chest())
	_key(KEY_SPACE)
	assert_eq(main.currency.total, start_currency + 2)

	# Standing directly on a closed chest also opens it.
	var second := _spawn_main(42, found["depth"])
	var second_chest: TreasureChest = second.chests[0]
	second.player.cell = second_chest.cell
	second._refresh()
	assert_true(second._can_open_chest())
	_key(KEY_SPACE)
	assert_true(second_chest.opened)
	assert_eq(second.currency.total, 2)


func test_midfloor_saves_restore_closed_and_open_chests_and_reject_invalid_data() -> void:
	var found := _find_floor_with_chest(42)
	assert_false(found.is_empty())
	var main: Node2D = found["main"]
	var depth: int = found["depth"]
	var chest_cell: Vector2i = main.chests[0].cell

	# Round-trip a closed chest.
	var closed_snap := RunSnapshot.capture(main)
	var restored_closed := _spawn_main(42, 1)
	assert_eq(
		RunSnapshot.restore(restored_closed, JSON.parse_string(JSON.stringify(closed_snap))), OK
	)
	assert_eq(restored_closed.chests.size(), 1)
	assert_eq(restored_closed.chests[0].cell, chest_cell)
	assert_false(restored_closed.chests[0].opened)
	var closed_sprite := restored_closed.get_node("World/Chests").get_child(0) as Sprite2D
	assert_eq(closed_sprite.texture.resource_path, WorldConfig.CHEST_CLOSED_TEXTURE)

	# Open the restored chest, then round-trip the open state.
	restored_closed.player.cell = chest_cell
	restored_closed._refresh()
	_key(KEY_SPACE)
	assert_true(restored_closed.chests[0].opened)
	assert_eq(restored_closed.currency.total, 2)

	var open_snap := RunSnapshot.capture(restored_closed)
	var restored_open := _spawn_main(42, 1)
	assert_eq(
		RunSnapshot.restore(restored_open, JSON.parse_string(JSON.stringify(open_snap))), OK
	)
	assert_eq(restored_open.chests.size(), 1)
	assert_eq(restored_open.chests[0].cell, chest_cell)
	assert_true(restored_open.chests[0].opened)
	assert_eq(restored_open.currency.total, 2)
	var open_sprite := restored_open.get_node("World/Chests").get_child(0) as Sprite2D
	assert_eq(open_sprite.texture.resource_path, WorldConfig.CHEST_OPEN_TEXTURE)
	restored_open.player.cell = chest_cell
	restored_open._refresh()
	assert_false(restored_open._can_open_chest())
	_key(KEY_SPACE)
	assert_eq(restored_open.currency.total, 2)

	# Invalid chest placements are rejected without mutating the live scene.
	var bad_start := closed_snap.duplicate(true)
	bad_start.chests = [{"cell": [restored_open.floor_data.start_cell.x, restored_open.floor_data.start_cell.y], "opened": false}]
	assert_eq(RunSnapshot.restore(restored_open, bad_start), ERR_INVALID_DATA)
	assert_true(restored_open.chests[0].opened)

	var bad_elevator := closed_snap.duplicate(true)
	bad_elevator.chests = [{"cell": [restored_open.floor_data.elevator_cell.x, restored_open.floor_data.elevator_cell.y], "opened": false}]
	assert_eq(RunSnapshot.restore(restored_open, bad_elevator), ERR_INVALID_DATA)

	var bad_dup := closed_snap.duplicate(true)
	bad_dup.chests = [
		{"cell": [chest_cell.x, chest_cell.y], "opened": false},
		{"cell": [chest_cell.x, chest_cell.y], "opened": true},
	]
	assert_eq(RunSnapshot.restore(restored_open, bad_dup), ERR_INVALID_DATA)

	# Older v2 saves without "chests" restore cleanly with no chests.
	var legacy := closed_snap.duplicate(true)
	legacy.erase("chests")
	var restored_legacy := _spawn_main(42, 1)
	assert_eq(RunSnapshot.restore(restored_legacy, legacy), OK)
	assert_true(restored_legacy.chests.is_empty())
	assert_eq(restored_legacy.get_node("World/Chests").get_child_count(), 0)

	# A floor with a cycling hazard must reject a chest placed on that hazard tile.
	var hazard_floor := _spawn_main(42, 4)
	assert_false(hazard_floor.hazard_field.hazards.is_empty())
	var hazard_cell: Vector2i = hazard_floor.hazard_field.hazards[0].cells[0]
	var bad_hazard := RunSnapshot.capture(hazard_floor)
	bad_hazard.chests = [{"cell": [hazard_cell.x, hazard_cell.y], "opened": false}]
	assert_eq(RunSnapshot.restore(hazard_floor, bad_hazard), ERR_INVALID_DATA)
	assert_eq(depth, found["depth"])
