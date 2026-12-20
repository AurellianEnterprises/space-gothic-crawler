extends GutTest
## Scene-level tests for #185: tile movement, free dash, grid highlights,
## step-through hazards, knight-tile tap turning, and deterministic replay.

const SCREEN := Vector2i(1080, 1920)


class ObservingActor:
	extends RefCounted

	var range_view: MovementRangeView
	var short_counts: Array[int] = []
	var dash_counts: Array[int] = []

	func take_turn(_turn: int) -> void:
		short_counts.append(range_view.short_move_cells.size())
		dash_counts.append(range_view.dash_cells.size())


func _scene(seed_value: int = 42, depth: int = 1, freeze_enemies: bool = true) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	if freeze_enemies:
		main._unregister_enemies()
	return {"viewport": viewport, "main": main}


func _touch(target_viewport: Viewport, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = position
	event.pressed = pressed
	target_viewport.push_input(event, true)
	Input.flush_buffered_events()


func _tap(target_viewport: Viewport, position: Vector2) -> void:
	_touch(target_viewport, position, true)
	_touch(target_viewport, position, false)


func _swipe(target_viewport: Viewport, from: Vector2, travel: Vector2) -> void:
	_touch(target_viewport, from, true)
	var drag := InputEventScreenDrag.new()
	drag.position = from + travel
	drag.relative = travel
	target_viewport.push_input(drag, true)
	_touch(target_viewport, from + travel, false)


func _cell_screen_center(main: Node2D, cell: Vector2i) -> Vector2:
	var world: Node2D = main.get_node("World")
	return world.get_global_transform_with_canvas() * WorldConfig.cell_center(cell)


func _clear_corridor(main: Node2D, origin: Vector2i, cells: Array[Vector2i]) -> void:
	main.player.cell = origin
	main.player.facing = Facing.Dir.NORTH
	for enemy: DamageableEntity in main.enemies:
		enemy.cell = Vector2i(0, 0)
	for cell in cells:
		main.floor_data.grid.set_cell(cell, GridMapData.Cell.FLOOR)
		main.floor_data.grid.cover.erase(cell)
	main._refresh()


func test_range_highlights_use_two_distinct_non_red_non_blue_colors_and_track_ap() -> void:
	var short_col := MovementRangeView.SHORT_MOVE_FILL
	var dash_col := MovementRangeView.DASH_FILL
	assert_ne(short_col, dash_col)
	# Short move is green (not red, not blue); dash is amber/gold (not red, not blue).
	assert_gt(short_col.g, short_col.r)
	assert_gt(short_col.g, short_col.b)
	assert_gt(dash_col.g, dash_col.b * 2.0)
	assert_gt(dash_col.r, dash_col.b * 2.0)

	var ctx := _scene()
	var main: Node2D = ctx["main"]
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	var start: Vector2i = main.player.cell
	var corridor: Array[Vector2i] = []
	for step in range(1, CombatConfig.PLAYER_DASH_RANGE + 2):
		corridor.append(start + Vector2i(step, 0))
	_clear_corridor(main, start, corridor)

	assert_true(view.short_move_cells.has(start + Vector2i(1, 0)))
	assert_true(view.short_move_cells.has(start + Vector2i(2, 0)))
	for dash_step in [3, 4, 5]:
		var cell := start + Vector2i(dash_step, 0)
		assert_true(view.dash_cells.has(cell), "step %d is highlighted as dash" % dash_step)
		assert_false(view.short_move_cells.has(cell), "step %d is not a short move" % dash_step)
	var beyond := start + Vector2i(6, 0)
	assert_false(view.dash_cells.has(beyond), "step 6 is beyond dash highlight")
	assert_false(view.short_move_cells.has(beyond))

	# Closing a door removes tiles behind it; opening restores them.
	var door_cell := start + Vector2i(1, 0)
	main.floor_data.grid.set_cell(door_cell, GridMapData.Cell.DOOR_CLOSED)
	main.turns.submit_action(TurnAction.interact({"door": door_cell, "open": false}))
	assert_false(view.short_move_cells.has(door_cell))
	main.floor_data.grid.set_cell(door_cell, GridMapData.Cell.DOOR_OPEN)
	main.turns.submit_action(TurnAction.interact({"door": door_cell, "open": true}))
	assert_true(view.short_move_cells.has(door_cell))

	# Spending 1 AP hides dash highlights while keeping short-move highlights.
	assert_true(main.movement.try_turn(Facing.Dir.EAST))
	assert_eq(main.turns.action_points, 1)
	assert_false(view.short_move_cells.is_empty())
	assert_true(view.dash_cells.is_empty())

	# Highlights hide while enemies are acting, then return with 2 AP after turn_ended.
	var observer := ObservingActor.new()
	observer.range_view = view
	main.turns.register_actor(observer)
	main.turns.submit_action(TurnAction.wait())
	assert_eq(observer.short_counts, [0] as Array[int])
	assert_eq(observer.dash_counts, [0] as Array[int])
	assert_false(view.dash_cells.is_empty())

	# Highlights clear when the knight dies.
	main.apply_hit_to_player(main.health.half_hearts, start)
	assert_true(view.short_move_cells.is_empty())
	assert_true(view.dash_cells.is_empty())


func test_tap_highlighted_tile_moves_or_dashes_swipe_turns_and_knight_tap_turns() -> void:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = 42
	main.floor_index = 1
	add_child_autofree(main)
	main._unregister_enemies()
	var viewport: Viewport = get_viewport()
	var origin: Vector2i = main.player.cell
	var lane: Array[Vector2i] = []
	for dx in range(-2, 6):
		lane.append(origin + Vector2i(dx, 0))
	for dy in range(-6, 0):
		lane.append(origin + Vector2i(-1, dy))
	_clear_corridor(main, origin, lane)
	await wait_process_frames(2)

	# Tap a highlighted 2-step short-move tile -> costs 1 AP, turn stays 0.
	var short_target := origin + Vector2i(2, 0)
	_tap(viewport, _cell_screen_center(main, short_target))
	assert_eq(main.player.cell, short_target)
	assert_eq(main.player.facing, Facing.Dir.EAST)
	assert_eq(main.turns.action_points, 1)
	assert_eq(main.turns.get_turn(), 0)
	await wait_process_frames(2)

	# Swiping east again, toward the current facing, changes nothing and costs nothing.
	var knight_pos: Vector2 = main.get_node("World/Knight").get_global_transform_with_canvas().origin
	_swipe(viewport, knight_pos, Vector2(InputConfig.SWIPE_MIN_DISTANCE + 40.0, 0))
	assert_eq(main.player.cell, short_target)
	assert_eq(main.player.facing, Facing.Dir.EAST)
	assert_eq(main.turns.action_points, 1)
	assert_eq(main.turns.get_turn(), 0)

	# Swipe south turns in place for 1 AP without moving, completing turn 1.
	_swipe(viewport, knight_pos, Vector2(0, InputConfig.SWIPE_MIN_DISTANCE + 40.0))
	assert_eq(main.player.cell, short_target)
	assert_eq(main.player.facing, Facing.Dir.SOUTH)
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(main.turns.action_points, 2)
	await wait_process_frames(2)

	# Tap a highlighted 3-step dash tile -> costs 2 AP and ends turn 2.
	var dash_target := origin + Vector2i(-1, 0)
	_tap(viewport, _cell_screen_center(main, dash_target))
	assert_eq(main.player.cell, dash_target)
	assert_eq(main.player.facing, Facing.Dir.WEST)
	assert_eq(main.turns.get_turn(), 2)
	assert_eq(main.turns.action_points, 2)
	await wait_process_frames(2)

	# Tap an unreachable tile 6 steps north at 2 AP -> rejected, spends 0 AP.
	_tap(viewport, _cell_screen_center(main, dash_target + Vector2i(0, -6)))
	assert_eq(main.player.cell, dash_target)
	assert_eq(main.turns.action_points, 2)
	assert_eq(main.turns.get_turn(), 2)

	# Tap a highlighted 5-step dash tile north -> costs 2 AP and ends turn 3.
	var far_dash_target := dash_target + Vector2i(0, -5)
	_tap(viewport, _cell_screen_center(main, far_dash_target))
	assert_eq(main.player.cell, far_dash_target)
	assert_eq(main.player.facing, Facing.Dir.NORTH)
	assert_eq(main.turns.get_turn(), 3)
	assert_eq(main.turns.action_points, 2)
	await wait_process_frames(2)

	# Tap the south side of the knight's own tile -> turns south for 1 AP without moving.
	knight_pos = main.get_node("World/Knight").get_global_transform_with_canvas().origin
	_tap(viewport, knight_pos + Vector2(0, 35))
	assert_eq(main.player.cell, far_dash_target)
	assert_eq(main.player.facing, Facing.Dir.SOUTH)
	assert_eq(main.turns.action_points, 1)
	assert_eq(main.turns.get_turn(), 3)

	# At 1 AP, a 3-step tile is unreachable -> rejected, spends 0 AP.
	_tap(viewport, _cell_screen_center(main, far_dash_target + Vector2i(0, 3)))
	assert_eq(main.player.cell, far_dash_target)
	assert_eq(main.turns.action_points, 1)


func test_step_through_hazards_damage_each_crossed_tile_without_advancing_timers() -> void:
	var ctx := _scene()
	var main: Node2D = ctx["main"]
	var start: Vector2i = main.player.cell
	var c1 := start + Vector2i(1, 0)
	var c2 := start + Vector2i(2, 0)
	var c3 := start + Vector2i(3, 0)
	var c4 := start + Vector2i(4, 0)
	var c5 := start + Vector2i(5, 0)
	_clear_corridor(main, start, [c1, c2, c3, c4, c5])

	# Active FireVent on c1 (offset 3 = Phase.ON).
	var on_offset := CombatConfig.HAZARD_OFF_TURNS + CombatConfig.HAZARD_WARN_TURNS
	var vent := FireVent.new(c1, on_offset)
	main.add_hazard(vent)
	var hp: int = main.health.half_hearts

	# Short move from start -> c2 crosses active vent on c1: immediate damage, timer stays on tick.
	assert_true(main.movement.try_move_to(c2))
	assert_eq(main.player.cell, c2)
	assert_eq(main.health.half_hearts, hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_eq(vent.tick(), on_offset, "1-AP short move must not advance hazard timer")
	assert_eq(main.turns.get_turn(), 0)

	# End turn -> vent advances once.
	main.turns.submit_action(TurnAction.wait())
	assert_eq(vent.tick(), 0)
	assert_eq(main.turns.get_turn(), 1)

	# Dash from c2 -> c5 crossing SpikeTrap (c3) and AcidPool (c4), stopping on safe c5.
	var spike := SpikeTrap.new(c3)
	var acid := AcidPool.new(c4, 3)
	main.add_hazard(spike)
	main.add_hazard(acid)
	hp = main.health.half_hearts
	assert_true(main.movement.try_move_to(c5))
	assert_eq(main.player.cell, c5)
	assert_eq(main.health.half_hearts, hp - 2 * CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_eq(acid.remaining, 2, "acid timer ticks once on full turn end")
	assert_eq(main.turns.get_turn(), 2)

	# Stepping onto and stopping on AcidPool (c4) on a 2-AP turn deals damage once, not twice.
	main.health.heal(CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS)
	hp = main.health.half_hearts
	assert_true(main.movement.try_turn(Facing.Dir.WEST))
	assert_true(main.movement.try_move_to(c4))
	assert_eq(main.player.cell, c4)
	assert_eq(main.health.half_hearts, hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_eq(acid.remaining, 1)


func test_lethal_intermediate_hazard_stops_movement_and_hides_highlights() -> void:
	var ctx := _scene()
	var main: Node2D = ctx["main"]
	var view: MovementRangeView = main.get_node("World/MovementRangeView")
	var start: Vector2i = main.player.cell
	var spike_cell := start + Vector2i(1, 0)
	var beyond := start + Vector2i(2, 0)
	_clear_corridor(main, start, [spike_cell, beyond])
	main.add_hazard(SpikeTrap.new(spike_cell))
	main.apply_hit_to_player(main.health.half_hearts - 1, start)
	assert_eq(main.health.half_hearts, 1)

	assert_true(main.movement.try_move_to(beyond))
	assert_false(main.health.is_alive())
	assert_eq(main.player.cell, spike_cell, "movement stops on the lethal intermediate tile")
	assert_true(view.short_move_cells.is_empty())
	assert_true(view.dash_cells.is_empty())


func test_active_vacuum_breach_pulls_knight_and_stops_movement_early() -> void:
	var ctx := _scene()
	var main: Node2D = ctx["main"]
	var start: Vector2i = main.player.cell
	var c1 := start + Vector2i(1, 0)
	var c2 := start + Vector2i(2, 0)
	var c3 := start + Vector2i(3, 0)
	var breach_cell := c1 + Vector2i(0, 1)
	_clear_corridor(main, start, [c1, c2, c3, breach_cell])
	var on_offset := CombatConfig.HAZARD_OFF_TURNS + CombatConfig.HAZARD_WARN_TURNS
	main.add_hazard(VacuumBreach.new(breach_cell, on_offset))
	var hp: int = main.health.half_hearts

	assert_true(main.movement.try_move_to(c3))
	assert_eq(main.player.cell, breach_cell, "active breach pulls knight mid-dash and stops move")
	assert_eq(main.health.half_hearts, hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)


func test_intermediate_potion_pickup_and_elevator_descent_along_path() -> void:
	var ctx := _scene()
	var main: Node2D = ctx["main"]
	var start: Vector2i = main.player.cell
	var c1 := start + Vector2i(1, 0)
	var c2 := start + Vector2i(2, 0)
	_clear_corridor(main, start, [c1, c2])
	main.potions.assign([HealingPotion.new(c1)])
	main.has_potion = false

	assert_true(main.movement.try_move_to(c2))
	assert_eq(main.player.cell, c2)
	assert_true(main.has_potion, "potion on crossed intermediate tile is picked up")
	assert_true(main.potions.is_empty())

	# Stepping through the elevator stops on it and descends immediately on 1 AP.
	var elev: Vector2i = main.floor_data.elevator_cell
	var before_elev := elev + Vector2i(-1, 0)
	var past_elev := elev + Vector2i(1, 0)
	_clear_corridor(main, before_elev, [before_elev, elev, past_elev])
	main.turns.set_turn(main.turns.get_turn(), CombatConfig.PLAYER_ACTION_POINTS)
	assert_true(main.movement.try_move_to(past_elev))
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(main.floor_index, 2)
	assert_eq(main.turns.action_points, 1)


func _replay_tile_moves() -> Array:
	var ctx := _scene(777, 1, false)
	var main: Node2D = ctx["main"]
	var start: Vector2i = main.player.cell
	var trace := []
	var steps := [
		["move_to", start + Vector2i(1, 0)],
		["turn", Facing.Dir.SOUTH],
		["move_to", start + Vector2i(1, 1)],
		["move", Facing.Dir.WEST],
	]
	for step in steps:
		match step[0]:
			"move_to":
				main.movement.try_move_to(step[1])
			"move":
				main.movement.try_move(step[1])
			"turn":
				main.movement.try_turn(step[1])
		trace.append([
			main.player.cell,
			main.player.facing,
			main.turns.get_turn(),
			main.turns.action_points,
			main.health.half_hearts,
		])
	return trace


func test_shove_onto_spikes_then_step_elsewhere_and_knight_reentry() -> void:
	var ctx := _scene()
	var main: Node2D = ctx["main"]
	var start: Vector2i = main.player.cell
	var front := start + Vector2i(1, 0)
	var spike_cell := start + Vector2i(2, 0)
	var step_cell := start + Vector2i(0, 1)
	_clear_corridor(main, start, [front, spike_cell, step_cell])
	main.add_hazard(SpikeTrap.new(spike_cell))

	var enemy := DamageableEntity.new(front, 10)
	main.enemies.append(enemy)
	main.attacks.add_target(enemy)
	main.player.facing = Facing.Dir.EAST
	assert_true(main.utility.ability is ShoveAbility)

	# AP 1: shove enemy onto the spike trap; AP 2: walk elsewhere.
	assert_true(main.utility.try_use())
	assert_eq(enemy.cell, spike_cell)
	assert_eq(main.turns.action_points, 1)
	assert_true(main.movement.try_move_to(step_cell))
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(
		enemy.hp,
		10 - CombatConfig.HAZARD_ENEMY_DAMAGE,
		"shoved enemy takes spike damage at turn end even after knight steps elsewhere"
	)

	# Clear the enemy and verify knight stepping onto, off, and back onto spikes hurts each entry.
	main.enemies.erase(enemy)
	main.attacks.remove_target(enemy)
	main.player.cell = front
	main.turns.set_turn(main.turns.get_turn(), CombatConfig.PLAYER_ACTION_POINTS)
	var hp: int = main.health.half_hearts
	# Turn 1: step onto spike (AP 1 -> immediate hit), turn in place (AP 2 -> no double hit).
	assert_true(main.movement.try_move_to(spike_cell))
	assert_eq(main.health.half_hearts, hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_true(main.movement.try_turn(Facing.Dir.NORTH))
	assert_eq(main.health.half_hearts, hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	# Turn 2: start on spike, step off (AP 1 -> re-arms), step back on same turn (AP 2 -> immediate hit, no double hit at turn end).
	assert_true(main.movement.try_move_to(front))
	assert_eq(main.health.half_hearts, hp - CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)
	assert_true(main.movement.try_move_to(spike_cell))
	assert_eq(main.health.half_hearts, hp - 2 * CombatConfig.HAZARD_DAMAGE_HALF_HEARTS)


func test_same_seed_and_tile_moves_replay_identically() -> void:
	assert_eq(_replay_tile_moves(), _replay_tile_moves())
