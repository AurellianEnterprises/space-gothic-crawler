extends GutTest

const ALTAR := Vector2i(5, 5)

var sanctification: Sanctification


func before_each() -> void:
	sanctification = Sanctification.new()


func test_can_plant_on_the_altar_whatever_the_facing() -> void:
	for facing: Facing.Dir in Facing.Dir.values():
		assert_true(sanctification.can_plant(ALTAR, facing, ALTAR, 1))


func test_can_plant_next_to_the_altar_only_when_facing_it() -> void:
	for side: Facing.Dir in Facing.Dir.values():
		var cell := ALTAR + Facing.offset(side)
		for facing: Facing.Dir in Facing.Dir.values():
			assert_eq(
				sanctification.can_plant(cell, facing, ALTAR, 1),
				facing == Facing.opposite(side),
				"standing %s, facing %s" % [Facing.Dir.find_key(side), Facing.Dir.find_key(facing)]
			)


func test_cannot_plant_from_a_diagonal_or_from_far_away() -> void:
	for offset: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 2), Vector2i(0, 9)]:
		for facing: Facing.Dir in Facing.Dir.values():
			assert_false(sanctification.can_plant(ALTAR + offset, facing, ALTAR, 1))


func test_planting_marks_only_that_floor_and_only_once() -> void:
	assert_eq(sanctification.sanctified_count(), 0)
	assert_true(sanctification.plant(2))
	assert_false(sanctification.plant(2))
	assert_true(sanctification.is_sanctified(2))
	assert_false(sanctification.is_sanctified(1))
	assert_eq(sanctification.sanctified_count(), 1)
	assert_false(sanctification.can_plant(ALTAR, Facing.Dir.NORTH, ALTAR, 2))
	assert_true(sanctification.can_plant(ALTAR, Facing.Dir.NORTH, ALTAR, 3))
	assert_true(sanctification.plant(3))
	assert_eq(sanctification.sanctified_count(), 2)


func test_heal_is_half_of_max_rounded_up_to_a_whole_heart() -> void:
	var expected_hearts := {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3}
	for max_hearts: int in expected_hearts:
		assert_eq(
			Sanctification.heal_amount_half_hearts(max_hearts * 2),
			expected_hearts[max_hearts] * 2,
			"%d max hearts" % max_hearts
		)
