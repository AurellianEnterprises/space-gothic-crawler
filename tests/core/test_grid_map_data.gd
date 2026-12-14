extends GutTest


func test_new_grid_is_filled() -> void:
	var walls := GridMapData.new(Vector2i(3, 2))
	assert_eq(walls.size, Vector2i(3, 2))
	assert_eq(walls.get_cell(Vector2i(2, 1)), GridMapData.Cell.WALL)

	var floors := GridMapData.new(Vector2i(3, 2), GridMapData.Cell.FLOOR)
	assert_eq(floors.get_cell(Vector2i(0, 0)), GridMapData.Cell.FLOOR)
	assert_eq(floors.get_cell(Vector2i(2, 1)), GridMapData.Cell.FLOOR)


func test_set_cell_changes_only_that_cell() -> void:
	# Non-square, so mixing up x and y would show.
	var grid := GridMapData.new(Vector2i(4, 2))
	assert_true(grid.set_cell(Vector2i(3, 1), GridMapData.Cell.FLOOR))
	for y in 2:
		for x in 4:
			var cell := Vector2i(x, y)
			var expected := GridMapData.Cell.FLOOR if cell == Vector2i(3, 1) else GridMapData.Cell.WALL
			assert_eq(grid.get_cell(cell), expected, str(cell))


func test_walkable_per_cell_type() -> void:
	var grid := GridMapData.new(Vector2i(1, 1))
	var cell := Vector2i.ZERO
	assert_false(grid.is_walkable(cell), "wall")
	grid.set_cell(cell, GridMapData.Cell.FLOOR)
	assert_true(grid.is_walkable(cell), "floor")
	grid.set_cell(cell, GridMapData.Cell.DOOR_CLOSED)
	assert_false(grid.is_walkable(cell), "closed door")
	grid.set_cell(cell, GridMapData.Cell.DOOR_OPEN)
	assert_true(grid.is_walkable(cell), "open door")


func test_outside_the_grid_is_wall() -> void:
	var grid := GridMapData.new(Vector2i(2, 2), GridMapData.Cell.FLOOR)
	var outside: Array[Vector2i] = [
		Vector2i(-1, 0), Vector2i(0, -1), Vector2i(2, 0), Vector2i(0, 2),
	]
	for cell in outside:
		assert_false(grid.is_in_bounds(cell), str(cell))
		assert_eq(grid.get_cell(cell), GridMapData.Cell.WALL, str(cell))
		assert_false(grid.is_walkable(cell), str(cell))
		assert_false(grid.set_cell(cell, GridMapData.Cell.FLOOR), str(cell))


func test_empty_and_negative_sizes_are_safe() -> void:
	assert_false(GridMapData.new(Vector2i.ZERO).is_walkable(Vector2i.ZERO))
	assert_eq(GridMapData.new(Vector2i(-2, 3)).size, Vector2i(0, 3))


func test_neighbors_are_ordered_and_in_bounds() -> void:
	var grid := GridMapData.new(Vector2i(3, 3), GridMapData.Cell.FLOOR)
	assert_eq(grid.get_neighbors(Vector2i(1, 1)), [
		Vector2i(1, 0), Vector2i(2, 1), Vector2i(1, 2), Vector2i(0, 1),
	] as Array[Vector2i])
	assert_eq(grid.get_neighbors(Vector2i(0, 0)), [
		Vector2i(1, 0), Vector2i(0, 1),
	] as Array[Vector2i])


func test_walkable_neighbors_skip_walls_and_closed_doors() -> void:
	var grid := GridMapData.new(Vector2i(3, 3), GridMapData.Cell.FLOOR)
	grid.set_cell(Vector2i(1, 0), GridMapData.Cell.WALL)
	grid.set_cell(Vector2i(2, 1), GridMapData.Cell.DOOR_CLOSED)
	grid.set_cell(Vector2i(1, 2), GridMapData.Cell.DOOR_OPEN)
	assert_eq(grid.get_walkable_neighbors(Vector2i(1, 1)), [
		Vector2i(1, 2), Vector2i(0, 1),
	] as Array[Vector2i])
