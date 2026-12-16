extends GutTest

const CELL := Vector2i(5, 5)


func _assert_cells(dir: Facing.Dir, expected: Dictionary) -> void:
	var label: String = Facing.Dir.find_key(dir)
	assert_eq(Facing.cell_front(CELL, dir), expected["front"], label + " front")
	assert_eq(Facing.cell_front_left(CELL, dir), expected["front_left"], label + " front-left")
	assert_eq(Facing.cell_front_right(CELL, dir), expected["front_right"], label + " front-right")
	assert_eq(Facing.cell_left(CELL, dir), expected["left"], label + " left")
	assert_eq(Facing.cell_right(CELL, dir), expected["right"], label + " right")
	assert_eq(Facing.cell_behind(CELL, dir), expected["behind"], label + " behind")


func test_cells_around_north() -> void:
	_assert_cells(Facing.Dir.NORTH, {
		"front": Vector2i(5, 4),
		"front_left": Vector2i(4, 4),
		"front_right": Vector2i(6, 4),
		"left": Vector2i(4, 5),
		"right": Vector2i(6, 5),
		"behind": Vector2i(5, 6),
	})


func test_cells_around_east() -> void:
	_assert_cells(Facing.Dir.EAST, {
		"front": Vector2i(6, 5),
		"front_left": Vector2i(6, 4),
		"front_right": Vector2i(6, 6),
		"left": Vector2i(5, 4),
		"right": Vector2i(5, 6),
		"behind": Vector2i(4, 5),
	})


func test_cells_around_south() -> void:
	_assert_cells(Facing.Dir.SOUTH, {
		"front": Vector2i(5, 6),
		"front_left": Vector2i(6, 6),
		"front_right": Vector2i(4, 6),
		"left": Vector2i(6, 5),
		"right": Vector2i(4, 5),
		"behind": Vector2i(5, 4),
	})


func test_cells_around_west() -> void:
	_assert_cells(Facing.Dir.WEST, {
		"front": Vector2i(4, 5),
		"front_left": Vector2i(4, 6),
		"front_right": Vector2i(4, 4),
		"left": Vector2i(5, 6),
		"right": Vector2i(5, 4),
		"behind": Vector2i(6, 5),
	})


func test_rotation_wraps_around() -> void:
	assert_eq(Facing.turned_right(Facing.Dir.NORTH), Facing.Dir.EAST)
	assert_eq(Facing.turned_right(Facing.Dir.WEST), Facing.Dir.NORTH)
	assert_eq(Facing.turned_left(Facing.Dir.NORTH), Facing.Dir.WEST)
	assert_eq(Facing.turned_left(Facing.Dir.EAST), Facing.Dir.NORTH)
	assert_eq(Facing.opposite(Facing.Dir.NORTH), Facing.Dir.SOUTH)
	assert_eq(Facing.opposite(Facing.Dir.WEST), Facing.Dir.EAST)


func test_toward_picks_the_longer_axis_and_prefers_vertical_on_ties() -> void:
	assert_eq(Facing.toward(Vector2i(3, -1), Facing.Dir.SOUTH), Facing.Dir.EAST)
	assert_eq(Facing.toward(Vector2i(-3, 2), Facing.Dir.SOUTH), Facing.Dir.WEST)
	assert_eq(Facing.toward(Vector2i(1, 4), Facing.Dir.NORTH), Facing.Dir.SOUTH)
	assert_eq(Facing.toward(Vector2i(-2, -2), Facing.Dir.EAST), Facing.Dir.NORTH)
	assert_eq(Facing.toward(Vector2i.ZERO, Facing.Dir.WEST), Facing.Dir.WEST)
