extends GutTest

const CELL := Vector2i(5, 5)

var health: PlayerHealth
var player: PlayerState


func before_each() -> void:
	health = PlayerHealth.new()
	player = PlayerState.new(CELL)


func test_starts_full_with_directional_defense_off() -> void:
	assert_eq(health.half_hearts, 6)
	assert_eq(health.max_half_hearts, 6)
	assert_true(health.is_alive())
	assert_false(health.directional_defense)


func test_six_normal_hits_kill_and_died_is_emitted_once() -> void:
	watch_signals(health)
	for remaining: int in [5, 4, 3, 2, 1, 0]:
		assert_eq(health.take_hit(1, CELL + Vector2i.UP, player), 1)
		assert_eq(health.half_hearts, remaining)
		assert_signal_emitted_with_parameters(health, "health_changed", [remaining, 6])
		assert_eq(health.is_alive(), remaining > 0)
		assert_signal_emit_count(health, "died", 0 if remaining > 0 else 1)
	assert_eq(health.take_hit(1, CELL + Vector2i.UP, player), 0)
	assert_eq(health.half_hearts, 0)
	assert_signal_emit_count(health, "died", 1)
	assert_signal_emit_count(health, "health_changed", 6)


func test_overkill_stops_at_zero() -> void:
	assert_eq(health.take_hit(5, CELL + Vector2i.UP, player), 5)
	assert_eq(health.take_hit(2, CELL + Vector2i.UP, player), 1)
	assert_eq(health.half_hearts, 0)


func test_non_positive_amounts_do_nothing() -> void:
	watch_signals(health)
	for amount: int in [0, -3]:
		assert_eq(health.take_hit(amount, CELL + Vector2i.UP, player), 0)
	assert_eq(health.half_hearts, 6)
	assert_signal_not_emitted(health, "health_changed")


func test_heal_stops_at_max_and_reports_what_was_gained() -> void:
	health.take_hit(5, CELL + Vector2i.UP, player)
	watch_signals(health)
	assert_eq(health.heal(4), 4)
	assert_eq(health.half_hearts, 5)
	assert_signal_emitted_with_parameters(health, "health_changed", [5, 6])
	assert_eq(health.heal(4), 1)
	assert_eq(health.half_hearts, 6)
	assert_signal_emit_count(health, "health_changed", 2)


func test_heal_that_changes_nothing_is_silent() -> void:
	watch_signals(health)
	assert_eq(health.heal(4), 0, "already full")
	health.half_hearts = 3
	assert_eq(health.heal(0), 0)
	assert_eq(health.heal(-2), 0)
	assert_eq(health.half_hearts, 3)
	assert_signal_not_emitted(health, "health_changed")


func test_sanctify_heal_for_one_three_and_five_max_hearts() -> void:
	var expected := {2: 2, 6: 5, 10: 7}
	for max_half_hearts: int in expected:
		health = PlayerHealth.new()
		health.max_half_hearts = max_half_hearts
		health.half_hearts = 1
		health.heal(Sanctification.heal_amount_half_hearts(max_half_hearts))
		assert_eq(health.half_hearts, expected[max_half_hearts], "max %d" % max_half_hearts)


func test_heal_cannot_revive_the_dead() -> void:
	health.take_hit(6, CELL + Vector2i.UP, player)
	watch_signals(health)
	assert_eq(health.heal(4), 0)
	assert_false(health.is_alive())
	assert_signal_not_emitted(health, "health_changed")


func test_directional_defense_only_weakens_frontal_hits_for_every_facing() -> void:
	for facing: Facing.Dir in Facing.Dir.values():
		player.facing = facing
		var front := Facing.cell_front(CELL, facing)
		var behind := Facing.cell_behind(CELL, facing)
		var damage_when_on := {
			front: 1,
			Facing.cell_front_left(CELL, facing): 1,
			Facing.cell_front_right(CELL, facing): 1,
			Facing.cell_left(CELL, facing): 2,
			Facing.cell_right(CELL, facing): 2,
			behind: 2,
			Facing.cell_left(behind, facing): 2,
			Facing.cell_right(behind, facing): 2,
		}
		assert_eq(damage_when_on.size(), 8, "covers every surrounding cell")
		for from_cell: Vector2i in damage_when_on:
			var label := "facing %s, hit from %s" % [Facing.Dir.find_key(facing), from_cell - CELL]
			health = PlayerHealth.new()
			assert_eq(health.take_hit(2, from_cell, player), 2, label + ", defense off")
			health = PlayerHealth.new()
			health.directional_defense = true
			assert_eq(health.take_hit(2, from_cell, player), damage_when_on[from_cell], label)


func test_directional_defense_does_not_change_a_normal_hit() -> void:
	health.directional_defense = true
	assert_eq(health.take_hit(1, Facing.cell_front(CELL, player.facing), player), 1)
	assert_eq(health.take_hit(1, Facing.cell_behind(CELL, player.facing), player), 1)
