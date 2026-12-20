extends GutTest
## Each floor of the real main scene takes its sector's tile tints and HUD icon,
## while danger, player and effect visuals keep their own colors.

var viewport: SubViewport
var main: Node2D
var view: FloorView
var icon: TextureRect


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	main = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(main)
	view = main.get_node("World/FloorView")
	icon = main.get_node("Hud/FloorCounter/Number/SectorIcon")


func _step_onto_elevator() -> void:
	main.player.cell = main.floor_data.elevator_cell + Vector2i.LEFT
	for enemy in main.enemies:
		enemy.awake = false
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_RIGHT
		event.pressed = pressed
		viewport.push_input(event)
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()


func _assert_shows_sector(floor_number: int) -> void:
	var sector := SectorConfig.for_floor(floor_number)
	assert_eq(main.floor_index, floor_number)
	assert_eq(view.tile_tint(GridMapData.Cell.FLOOR), sector["floor_tint"])
	assert_eq(view.tile_tint(GridMapData.Cell.WALL), sector["wall_tint"])
	assert_eq(icon.texture.resource_path, sector["icon"])


func _assert_other_colors_untouched() -> void:
	var sector := SectorConfig.for_floor(main.floor_index)
	var tints: Array[Color] = [sector["floor_tint"], sector["wall_tint"]]
	assert_eq(view.tile_tint(GridMapData.Cell.DOOR_CLOSED), Color.WHITE)
	assert_eq(view.tile_tint(GridMapData.Cell.DOOR_OPEN), Color.WHITE)
	assert_eq(view.modulate, Color.WHITE)
	assert_eq(view.self_modulate, Color.WHITE)
	var world: Node2D = main.get_node("World")
	assert_eq(world.modulate, Color.WHITE)
	assert_eq(world.self_modulate, Color.WHITE)
	# The tint lives in the tile data only, never on a node, so telegraphs, hazards,
	# the knight, enemies and hit or noise effects are never tinted by a sector.
	# (Some nodes, like the elevator, set their own colors; none may take a sector tint.)
	for node: CanvasItem in world.get_children():
		assert_false(node.modulate in tints, node.name)
		assert_false(node.self_modulate in tints, node.name)
	for enemy: CanvasItem in main.get_node("World/Enemies").get_children():
		assert_false(enemy.modulate in tints, enemy.name)
		assert_false(enemy.self_modulate in tints, enemy.name)


func test_each_floor_shows_its_sector_through_floor_ten() -> void:
	for floor_number in range(1, 11):
		_assert_shows_sector(floor_number)
		_assert_other_colors_untouched()
		if floor_number < 10:
			_step_onto_elevator()


func test_the_same_floor_always_looks_the_same() -> void:
	_step_onto_elevator()
	_assert_shows_sector(2)
	main.restart()
	_assert_shows_sector(1)
	_step_onto_elevator()
	_assert_shows_sector(2)


func test_the_icon_sits_left_of_the_floor_number_inside_the_screen() -> void:
	await wait_process_frames(2)
	var number: Label = main.get_node("Hud/FloorCounter/Number")
	var icon_rect := icon.get_global_rect()
	assert_true(Rect2(Vector2.ZERO, viewport.size).encloses(icon_rect))
	assert_lte(icon_rect.end.x, number.get_global_rect().position.x)
	assert_gt(icon_rect.size.x, 0.0)
	for heart: TextureRect in main.get_node("Hud/Hearts/Row").get_children():
		assert_false(icon_rect.intersects(heart.get_global_rect()))
