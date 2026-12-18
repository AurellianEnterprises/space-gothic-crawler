extends GutTest
## Runs the real main scene in a portrait viewport and drives it with key events.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)
const MOVE_KEYS: Dictionary[Facing.Dir, Key] = {
	Facing.Dir.NORTH: KEY_UP,
	Facing.Dir.EAST: KEY_RIGHT,
	Facing.Dir.SOUTH: KEY_DOWN,
	Facing.Dir.WEST: KEY_LEFT,
}

var viewport: SubViewport
var main: Node2D
var knight: KnightView
var overlay: DebugOverlay


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	main = load(MAIN_SCENE).instantiate()
	viewport.add_child(main)
	knight = main.get_node("World/Knight")
	overlay = main.get_node("Hud/DebugOverlay")
	await wait_process_frames(2)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _assert_knight_matches_player() -> void:
	assert_eq(knight.position, WorldConfig.cell_center(main.player.cell))
	var points_to := Vector2.UP.rotated(knight.rotation)
	assert_almost_eq(points_to, Vector2(Facing.offset(main.player.facing)), Vector2.ONE * 0.001)


func _overlay_text() -> String:
	return (overlay.find_child("Label", true, false) as Label).text


func _check_equipment(view: KnightView, owned: Array[StringName]) -> void:
	for id in [&"keen_edge", &"wide_sweep", &"true_aim", &"piercing_shot"]:
		var mark: ColorRect = view.get_node(NodePath(id))
		assert_eq(mark.visible, id in owned, str(id))
		assert_eq(mark.color, Color("#b9a06a"))


func test_weapon_marks_follow_purchases_and_reload() -> void:
	var owned: Array[StringName] = []
	_check_equipment(knight, owned)
	for id in [&"keen_edge", &"keen_edge", &"true_aim", &"wide_sweep", &"piercing_shot"]:
		var basket: Array[StringName] = [id]
		main.upgrades.apply_purchase(basket)
		owned.append(id)
		_check_equipment(knight, owned)
		var restored: Node2D = load(MAIN_SCENE).instantiate()
		assert_eq(restored.resume_from(RunSnapshot.capture(main)), OK)
		viewport.add_child(restored)
		_check_equipment(restored.get_node("World/Knight"), owned)
		restored.free()


func test_dash_keeps_shove_icon_after_reload() -> void:
	var basket: Array[StringName] = [&"quick_shove", &"dash"]
	main.upgrades.apply_purchase(basket)
	var restored: Node2D = load(MAIN_SCENE).instantiate()
	assert_eq(restored.resume_from(RunSnapshot.capture(main)), OK)
	viewport.add_child(restored)
	assert_eq(restored.upgrades.level(&"dash"), 1)
	var button: TextureButton = restored.get_node("Hud/ActionButtons").find_child(
		GameActions.UTILITY, true, false
	)
	assert_eq(button.texture_normal.resource_path, "res://assets/placeholder/button_utility_shove_placeholder.svg")
	restored.free()


func test_is_the_main_scene() -> void:
	# The game opens on the slot screen (#66), which runs this scene for the chosen slot.
	# The editor may store the path as a uid:// reference.
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	assert_eq(ResourceUID.ensure_path(path), "res://scenes/start.tscn")
	assert_eq(SlotScreen.MAIN_SCENE, MAIN_SCENE)


func test_art_matches_the_configured_tile_size() -> void:
	var tile := Vector2.ONE * WorldConfig.TILE_SIZE
	assert_eq(knight.texture.get_size(), tile)
	var demon_tex: Texture2D = load(WorldConfig.BASIC_DEMON_TEXTURE)
	assert_eq(demon_tex.get_size(), tile)
	var tiles: Texture2D = load(WorldConfig.TILES_TEXTURE)
	assert_eq(tiles.get_size(), tile * Vector2(GridMapData.Cell.size(), 1))


func test_every_cell_is_drawn_with_the_tile_of_its_type() -> void:
	var view: FloorView = main.get_node("World/FloorView")
	var grid: GridMapData = main.floor_data.grid
	assert_eq(view.get_used_rect(), Rect2i(Vector2i.ZERO, grid.size))
	var wrong: Array[Vector2i] = []
	for cell: Vector2i in view.get_used_cells():
		if view.get_cell_atlas_coords(cell) != Vector2i(grid.get_cell(cell), 0):
			wrong.append(cell)
	assert_eq(wrong, [] as Array[Vector2i])


func test_showing_another_grid_replaces_the_old_one() -> void:
	var view: FloorView = main.get_node("World/FloorView")
	view.show_grid(GridMapData.new(Vector2i(2, 3), GridMapData.Cell.DOOR_CLOSED))
	assert_eq(view.get_used_cells().size(), 6)
	assert_eq(view.get_cell_atlas_coords(Vector2i(1, 2)), Vector2i(GridMapData.Cell.DOOR_CLOSED, 0))


func test_knight_starts_on_the_start_cell() -> void:
	assert_eq(main.player.cell, main.floor_data.start_cell)
	assert_eq(main.turns.get_turn(), 0)
	_assert_knight_matches_player()


func test_moving_in_every_direction_takes_one_point_and_moves_the_knight() -> void:
	# Rooms are at least 3x3, so the start cell always has room on every side.
	var turn := 0
	for dir: Facing.Dir in MOVE_KEYS:
		var before: Vector2i = main.player.cell
		_key(MOVE_KEYS[dir])
		assert_eq(main.turns.action_points, 1)
		assert_eq(main.player.cell, Facing.cell_front(before, dir))
		assert_eq(main.turns.get_turn(), turn)
		_assert_knight_matches_player()
		_key(MOVE_KEYS[Facing.opposite(dir)])
		turn += 1
		assert_eq(main.turns.action_points, 2)
		assert_eq(main.turns.get_turn(), turn)
		assert_eq(main.player.cell, before)


func test_turning_rotates_the_knight_in_place() -> void:
	for step in range(1, 5):
		_key(KEY_E)
		assert_eq(main.player.cell, main.floor_data.start_cell)
		assert_eq(main.turns.action_points, 2 - step % 2)
		assert_eq(main.turns.get_turn(), floori(step / 2.0))
		_assert_knight_matches_player()


func test_walls_stop_the_knight() -> void:
	# The start room is the top-left one, so north always ends at a wall.
	for step in main.floor_data.grid.size.y:
		_key(KEY_UP)
	var turn: int = main.turns.get_turn()
	assert_false(main.floor_data.grid.is_walkable(Facing.cell_front(main.player.cell, Facing.Dir.NORTH)))
	_key(KEY_UP)
	assert_eq(main.turns.get_turn(), turn)
	_assert_knight_matches_player()


func test_camera_keeps_the_knight_centered() -> void:
	for key: Key in [KEY_RIGHT, KEY_DOWN]:
		_key(key)
		await wait_process_frames(2)
		var on_screen := knight.get_global_transform_with_canvas().origin
		assert_almost_eq(on_screen, Vector2(SCREEN) / 2.0, Vector2.ONE * 0.01)


func test_nine_crisp_tiles_fit_across_the_screen() -> void:
	var view: FloorView = main.get_node("World/FloorView")
	var tile_on_screen := view.get_global_transform_with_canvas().get_scale() * WorldConfig.TILE_SIZE
	assert_almost_eq(tile_on_screen, Vector2(120, 120), Vector2.ONE * 0.001)
	assert_eq(floori(SCREEN.x / tile_on_screen.x), 9)
	assert_eq(main.get_node("World").texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)


func test_taps_are_measured_from_the_knight() -> void:
	assert_eq(main.get_node("TouchGestures").player_node, knight)


func test_overlay_shows_seed_turn_and_facing() -> void:
	assert_eq(_overlay_text(), "seed %d\nturn 0\nfacing NORTH\nhazards 0" % main.run_seed)
	_key(KEY_E)
	assert_eq(_overlay_text(), "seed %d\nturn 0\nfacing EAST\nhazards 0" % main.run_seed)


func test_toggling_the_overlay_is_not_a_turn() -> void:
	var was_visible := overlay.visible
	_key(KEY_F3)
	assert_eq(overlay.visible, not was_visible)
	_key(KEY_F3)
	assert_eq(overlay.visible, was_visible)
	assert_eq(main.turns.get_turn(), 0)


func test_floor_spawns_and_draws_basic_demons() -> void:
	var expected := 2 * CombatConfig.demon_pack_count_for_floor(main.floor_index)
	# The floor's Warden (and optional currency guard) come after the demons.
	var minibosses := 1 + int(main.floor_data.currency_room.has_area())
	assert_eq(main.enemies.size(), expected + minibosses)
	var enemies_node: Node2D = main.get_node("World/Enemies")
	assert_eq(enemies_node.get_child_count(), expected + minibosses)
	for i in expected:
		var demon: BasicDemon = main.enemies[i]
		var view: DemonView = enemies_node.get_child(i)
		assert_true(main.turns.get_actors().has(demon))
		assert_eq(view.position, WorldConfig.cell_center(demon.cell))
		assert_true(view.visible)


func test_live_demon_blocks_knight_and_dead_demon_disappears_and_unblocks() -> void:
	var demon: BasicDemon = main.enemies[0]
	var east_cell := Facing.cell_front(main.player.cell, Facing.Dir.EAST)
	demon.cell = east_cell
	var initial_count: int = main.enemies.size()
	var turn_before: int = main.turns.get_turn()

	_key(KEY_RIGHT)
	assert_eq(main.player.cell, main.floor_data.start_cell)
	assert_eq(main.turns.get_turn(), turn_before)

	demon.take_damage(CombatConfig.BASIC_DEMON_HP)
	assert_eq(main.enemies.size(), initial_count - 1)
	assert_eq(main.get_node("World/Enemies").get_child_count(), initial_count - 1)
	assert_false(main.turns.get_actors().has(demon))

	_key(KEY_RIGHT)
	assert_eq(main.player.cell, east_cell)
	assert_eq(main.turns.get_turn(), turn_before)
	assert_eq(main.turns.action_points, 1)


func test_same_seed_and_keys_give_the_same_result() -> void:
	var other: Node2D = load(MAIN_SCENE).instantiate()
	var first_map: String = main.floor_data.to_ascii()
	var keys: Array[Key] = [KEY_RIGHT, KEY_DOWN, KEY_E, KEY_LEFT, KEY_SPACE]
	for key: Key in keys:
		_key(key)
	var first_enemies: Array[Vector2i] = []
	for enemy: DamageableEntity in main.enemies:
		first_enemies.append(enemy.cell)
	var first := [main.player.cell, main.player.facing, main.turns.get_turn(), first_enemies]
	main.free()
	main = other
	viewport.add_child(main)
	for key: Key in keys:
		_key(key)
	var second_enemies: Array[Vector2i] = []
	for enemy: DamageableEntity in main.enemies:
		second_enemies.append(enemy.cell)
	assert_eq(main.floor_data.to_ascii(), first_map)
	assert_eq([main.player.cell, main.player.facing, main.turns.get_turn(), second_enemies], first)
