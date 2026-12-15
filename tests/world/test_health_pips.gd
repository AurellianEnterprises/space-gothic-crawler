extends GutTest
## Unit tests for HealthPips math, visibility rules, colors and orientation.


func test_pips_for_math_with_full_partial_and_edge_values() -> void:
	# Warden (12 HP) at base melee damage 4.
	assert_eq(HealthPips.pips_for(12, 4), 3)
	assert_eq(HealthPips.pips_for(11, 4), 3)
	assert_eq(HealthPips.pips_for(10, 4), 3)
	assert_eq(HealthPips.pips_for(9, 4), 3)
	assert_eq(HealthPips.pips_for(8, 4), 2)
	assert_eq(HealthPips.pips_for(5, 4), 2)
	assert_eq(HealthPips.pips_for(4, 4), 1)
	assert_eq(HealthPips.pips_for(1, 4), 1)
	assert_eq(HealthPips.pips_for(0, 4), 0)

	# Final boss (24 HP) at base melee 4 and upgraded melee 5 / 6.
	assert_eq(HealthPips.pips_for(24, 4), 6)
	assert_eq(HealthPips.pips_for(23, 4), 6)
	assert_eq(HealthPips.pips_for(20, 4), 5)
	assert_eq(HealthPips.pips_for(24, 5), 5)
	assert_eq(HealthPips.pips_for(20, 5), 4)
	assert_eq(HealthPips.pips_for(24, 6), 4)
	assert_eq(HealthPips.pips_for(12, 6), 2)

	# Edge cases: non-positive HP gives 0; non-positive melee damage clamps to 1.
	assert_eq(HealthPips.pips_for(-5, 4), 0)
	assert_eq(HealthPips.pips_for(3, 0), 3)
	assert_eq(HealthPips.pips_for(3, -2), 3)


func test_hidden_until_seen_or_damaged_and_hidden_on_death() -> void:
	var entity := DamageableEntity.new(Vector2i.ZERO, CombatConfig.MINIBOSS_HP)
	var pips := HealthPips.new()
	add_child_autofree(pips)
	pips.bind(entity, CombatConfig.MELEE_DAMAGE)

	assert_false(pips.visible, "hidden before seen or damaged")
	assert_eq(pips.total_pips, 3)
	assert_eq(pips.filled_pips, 3)

	pips.mark_seen()
	assert_true(pips.visible, "visible once seen")

	entity.take_damage(CombatConfig.MELEE_DAMAGE)
	assert_eq(pips.filled_pips, 2)
	assert_true(pips.visible)

	entity.take_damage(entity.hp)
	assert_eq(pips.filled_pips, 0)
	assert_false(pips.visible, "hidden on death")


func test_partial_damage_from_shots_reveals_and_drops_on_melee_boundaries() -> void:
	var entity := DamageableEntity.new(Vector2i.ZERO, CombatConfig.MINIBOSS_HP)
	var pips := HealthPips.new()
	add_child_autofree(pips)
	pips.bind(entity, CombatConfig.MELEE_DAMAGE)

	assert_false(pips.visible)
	# First ranged shot (1 damage -> 11 HP) reveals the bar while staying at 3 melee hits left.
	entity.take_damage(CombatConfig.RANGED_DAMAGE)
	assert_true(pips.visible)
	assert_eq(pips.total_pips, 3)
	assert_eq(pips.filled_pips, 3)

	# Shots 2 and 3 (10 HP, 9 HP) still require 3 melee hits.
	entity.take_damage(CombatConfig.RANGED_DAMAGE)
	assert_eq(pips.filled_pips, 3)
	entity.take_damage(CombatConfig.RANGED_DAMAGE)
	assert_eq(pips.filled_pips, 3)

	# Shot 4 (8 HP) crosses into 2 melee hits left.
	entity.take_damage(CombatConfig.RANGED_DAMAGE)
	assert_eq(pips.filled_pips, 2)

	# Four more shots (4 HP) -> 1 melee hit left; three more (1 HP) -> still 1.
	for _i in 4:
		entity.take_damage(CombatConfig.RANGED_DAMAGE)
	assert_eq(pips.filled_pips, 1)
	for _i in 3:
		entity.take_damage(CombatConfig.RANGED_DAMAGE)
	assert_eq(pips.filled_pips, 1)

	# Final shot kills it and hides the bar.
	entity.take_damage(CombatConfig.RANGED_DAMAGE)
	assert_eq(pips.filled_pips, 0)
	assert_false(pips.visible)


func test_melee_upgrade_recomputes_total_and_filled_pips() -> void:
	var entity := DamageableEntity.new(Vector2i.ZERO, CombatConfig.BOSS_HP)
	var pips := HealthPips.new()
	add_child_autofree(pips)
	pips.bind(entity, CombatConfig.MELEE_DAMAGE)
	entity.take_damage(6) # 18 HP left
	assert_eq(pips.total_pips, 6)
	assert_eq(pips.filled_pips, 5) # ceil(18 / 4) = 5

	pips.set_melee_damage(5)
	assert_eq(pips.total_pips, 5) # ceil(24 / 5) = 5
	assert_eq(pips.filled_pips, 4) # ceil(18 / 5) = 4

	pips.set_melee_damage(6)
	assert_eq(pips.total_pips, 4) # ceil(24 / 6) = 4
	assert_eq(pips.filled_pips, 3) # ceil(18 / 6) = 3


func test_neutral_colors_no_process_and_stays_upright_under_rotated_parent() -> void:
	var danger_red := Color("#ff3b4e")
	var player_blue := Color("#5aaeff")
	for color: Color in [HealthPips.FILLED_COLOR, HealthPips.EMPTY_COLOR, HealthPips.OUTLINE_COLOR]:
		assert_ne(color, danger_red)
		assert_ne(color, player_blue)

	var parent := Node2D.new()
	add_child_autofree(parent)
	var pips := HealthPips.new()
	parent.add_child(pips)
	assert_false(pips.is_processing(), "never updates in _process")
	assert_false(pips.is_physics_processing(), "never updates in _physics_process")

	for quarter in 4:
		parent.rotation_degrees = 90.0 * quarter
		pips.sync_orientation()
		assert_almost_eq(pips.global_rotation, 0.0, 0.001, "upright at %d deg" % (90 * quarter))
