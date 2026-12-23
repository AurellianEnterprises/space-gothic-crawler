extends GutTest
## Floor 10 boss room door sealing on offer rejection, unsealing on boss defeat,
## delayed inside-room offer trigger, and save/load compatibility (#278).

const MAIN_SCENE := "res://scenes/main.tscn"

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_floor_ten(seed_value: int = 42) -> Node2D:
	var instance: Node2D = load(MAIN_SCENE).instantiate()
	instance.run_seed = seed_value
	instance.floor_index = CombatConfig.BOSS_FLOOR
	viewport.add_child(instance)
	return instance


func _boss_of(main: Node2D) -> FinalBoss:
	for enemy in main.enemies:
		if enemy is FinalBoss:
			return enemy
	return null


func _clear_other_enemies(main: Node2D, boss: FinalBoss) -> void:
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy != boss:
			main.turns.unregister_actor(enemy)
			main.currency.unwatch(enemy)
			main._remove_enemy(enemy)


## Returns {door, inside, outside, dir_in, dir_out} for the first beacon room doorway.
func _door_geometry(main: Node2D) -> Dictionary:
	var room := BossSpawner.beacon_room(main.floor_data)
	var doors := BossSpawner.beacon_room_doors(main.floor_data)
	assert_gt(doors.size(), 0, "floor 10 beacon room has at least one doorway")
	var door := doors[0]
	for dir: Facing.Dir in Facing.Dir.values():
		var step := Facing.offset(dir)
		if room.has_point(door + step):
			return {
				"door": door,
				"inside": door + step,
				"outside": door - step,
				"dir_in": dir,
				"dir_out": Facing.opposite(dir),
			}
	return {}


func test_boss_seal_vibration() -> void:
	for enabled in [true, false]:
		var main := _spawn_floor_ten()
		main.haptics.enabled = enabled
		main._seal_boss_doors()
		assert_false(main.floor_data.grid.sealed_doors.is_empty())
		assert_eq(main.haptics.pulse_count, 1 if enabled else 0)
		assert_eq(main.haptics.last_pulse_ms, FeedbackConfig.BOSS_SEAL_PULSE_MS if enabled else 0)


func test_offer_waits_until_knight_steps_inside_beacon_room() -> void:
	var main := _spawn_floor_ten(42)
	var boss := _boss_of(main)
	assert_not_null(boss)
	_clear_other_enemies(main, boss)
	var geom := _door_geometry(main)
	var door: Vector2i = geom["door"]
	var inside: Vector2i = geom["inside"]
	var outside: Vector2i = geom["outside"]
	var step_in := Facing.offset(geom["dir_in"])
	var grid: GridMapData = main.floor_data.grid

	# Put the boss inside the beacon room straight along the doorway line of sight.
	var boss_cell := inside + step_in
	if not grid.is_walkable(boss_cell):
		boss_cell = inside
	boss.cell = boss_cell
	boss.facing = geom["dir_out"]
	assert_true(BasicDemon.has_line_of_sight(grid, boss.cell, outside))
	assert_true(BasicDemon.has_line_of_sight(grid, boss.cell, door))

	# Standing in the corridor in full sight must not trigger the offer or wake the boss.
	main.player.cell = outside
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_false(main._offer_popup.visible, "no offer from the corridor")
	assert_false(boss.awake)
	assert_false(grid.is_door_sealed(door))

	# Standing on the doorway threshold itself must not trigger the offer or seal the door.
	main.player.cell = door
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_false(main._offer_popup.visible, "no offer on the doorway cell")
	assert_false(boss.awake)
	assert_false(grid.is_door_sealed(door))

	# Stepping inside the beacon room triggers the offer.
	main.player.cell = inside
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(main._offer_popup.visible, "offer opens once knight is inside the beacon room")
	assert_true(main.turns.paused)


func test_rejecting_offer_seals_every_beacon_room_doorway_and_emits_signal() -> void:
	var main := _spawn_floor_ten(42)
	var boss := _boss_of(main)
	_clear_other_enemies(main, boss)
	var room := BossSpawner.beacon_room(main.floor_data)
	var grid: GridMapData = main.floor_data.grid
	var view: FloorView = main.get_node("World/FloorView")

	# Add a second open doorway on another edge of the beacon room to ensure ALL doorways seal.
	var extra_door := Vector2i(-1, -1)
	var existing := BossSpawner.beacon_room_doors(main.floor_data)
	for y in range(room.position.y - 1, room.end.y + 1):
		for x in range(room.position.x - 1, room.end.x + 1):
			var c := Vector2i(x, y)
			if room.has_point(c) or existing.has(c) or not grid.is_in_bounds(c):
				continue
			var touches := false
			for dir: Facing.Dir in Facing.Dir.values():
				if room.has_point(c + Facing.offset(dir)):
					touches = true
					break
			if touches and grid.get_cell(c) == GridMapData.Cell.WALL:
				grid.set_cell(c, GridMapData.Cell.DOOR_OPEN)
				extra_door = c
				break
		if extra_door != Vector2i(-1, -1):
			break
	assert_ne(extra_door, Vector2i(-1, -1))
	var all_doors := BossSpawner.beacon_room_doors(main.floor_data)
	assert_gte(all_doors.size(), 2)

	watch_signals(main)
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(main._offer_popup.visible)
	assert_signal_not_emitted(main, "boss_doors_sealed")

	main.sound.clear_history()
	main._offer_popup._cancel()
	assert_eq(main.sound.last_played.count(&"boss_door_seal"), 1)
	assert_eq(main.sound.last_played.count(&"door_close"), 0)
	assert_signal_emit_count(main, "boss_doors_sealed", 1)
	assert_true(boss.awake)
	for door in all_doors:
		assert_true(grid.is_door_sealed(door), "door %s is sealed" % door)
		assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
		assert_true(view.is_door_sealed(door), "view marks %s sealed" % door)
		assert_eq(view.get_cell_atlas_coords(door), Vector2i(GridMapData.Cell.DOOR_CLOSED, 0))


func test_sealed_doors_block_movement_sight_shots_and_cannot_be_opened_or_broken() -> void:
	var main := _spawn_floor_ten(42)
	var boss := _boss_of(main)
	_clear_other_enemies(main, boss)
	var geom := _door_geometry(main)
	var door: Vector2i = geom["door"]
	var inside: Vector2i = geom["inside"]
	var outside: Vector2i = geom["outside"]
	var dir_out: Facing.Dir = geom["dir_out"]
	var grid: GridMapData = main.floor_data.grid

	main.player.cell = main.floor_data.elevator_cell
	assert_true(main.turns.submit_action(TurnAction.wait()))
	main._offer_popup._cancel()
	assert_true(grid.is_door_sealed(door))

	# Knight cannot toggle/open, walk through, melee-break, or shoot through the sealed door.
	main.player.cell = inside
	main.player.facing = dir_out
	assert_false(main._can_toggle_door(), "knight cannot toggle a sealed door")
	assert_false(main._try_toggle_door())
	assert_false(grid.is_walkable(door))
	assert_false(main.movement.try_move(dir_out), "knight cannot step onto a sealed door")

	# Sight and grenade throws are blocked across the sealed door.
	assert_false(BasicDemon.has_line_of_sight(grid, inside, outside))
	assert_false(Grenadier.has_throw_sight(grid, inside, outside))

	# Player melee, ranged shot and charged shot never break or shoot past the sealed door.
	var target_outside := DamageableEntity.new(outside, 10)
	main.attacks.add_target(target_outside)
	assert_true(main.attacks.try_melee())
	assert_true(grid.is_door_sealed(door))
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(target_outside.hp, 10)
	main.turns.attacked_this_turn = false
	assert_true(main.attacks.try_ranged())
	assert_true(grid.is_door_sealed(door))
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(target_outside.hp, 10, "ranged shot blocked by sealed door")
	main.turns.attacked_this_turn = false
	assert_true(main.attacks.try_charged_shot())
	await wait_for_signal(main.turns.turn_ended, 1.0)
	assert_true(grid.is_door_sealed(door))
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(target_outside.hp, 10, "charged shot blocked by sealed door")

	# Enemies cannot enter, path through, shoot through, or break the sealed door.
	assert_false(DoorBreaking.can_enter(grid, door))
	assert_false(DoorBreaking.try_break(grid, door))
	assert_true(DoorBreaking.path(grid, outside, {inside: true}, func(_c: Vector2i) -> bool: return false).is_empty())
	var demon := BasicDemon.new(outside, grid, main.player, main.turns)
	demon.awake = true
	demon.take_turn(main.turns.get_turn() + 1)
	assert_true(grid.is_door_sealed(door))
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	assert_ne(demon.cell, door)

	var ranged := RangedUnit.new(outside, grid, main.player, main.telegraph_board)
	ranged.awake = true
	ranged.take_turn(main.turns.get_turn() + 2)
	assert_false(ranged.attack.is_active(), "ranged shot cannot pass sealed door")
	assert_true(grid.is_door_sealed(door))
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)


func test_defeating_final_boss_unseals_and_opens_doors() -> void:
	var main := _spawn_floor_ten(42)
	var boss := _boss_of(main)
	_clear_other_enemies(main, boss)
	var doors := BossSpawner.beacon_room_doors(main.floor_data)
	var grid: GridMapData = main.floor_data.grid
	var view: FloorView = main.get_node("World/FloorView")

	main.player.cell = main.floor_data.elevator_cell
	assert_true(main.turns.submit_action(TurnAction.wait()))
	main._offer_popup._cancel()
	for door in doors:
		assert_true(grid.is_door_sealed(door))

	boss.take_damage(boss.hp)
	assert_true(main.is_boss_defeated)
	assert_true(grid.sealed_doors.is_empty())
	for door in doors:
		assert_false(grid.is_door_sealed(door))
		assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
		assert_true(grid.is_walkable(door))
		assert_false(view.is_door_sealed(door))
		assert_eq(view.get_cell_atlas_coords(door), Vector2i(GridMapData.Cell.DOOR_OPEN, 0))


func test_accepting_offer_leaves_doors_unsealed_and_emits_no_seal_signal() -> void:
	var main := _spawn_floor_ten(42)
	var boss := _boss_of(main)
	_clear_other_enemies(main, boss)
	var doors := BossSpawner.beacon_room_doors(main.floor_data)
	var grid: GridMapData = main.floor_data.grid

	watch_signals(main)
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main.turns.submit_action(TurnAction.wait()))
	main._offer_popup._confirm()
	assert_true(main.offer_accepted)
	assert_signal_not_emitted(main, "boss_doors_sealed")
	assert_true(grid.sealed_doors.is_empty())
	for door in doors:
		assert_false(grid.is_door_sealed(door))
		assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)


func test_save_and_restore_keeps_sealed_doors_and_older_saves_load_unchanged() -> void:
	var main := _spawn_floor_ten(42)
	var doors := BossSpawner.beacon_room_doors(main.floor_data)

	main.player.cell = main.floor_data.elevator_cell
	assert_true(main.turns.submit_action(TurnAction.wait()))
	main._offer_popup._cancel()

	var sealed_snap: Dictionary = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	assert_true(sealed_snap.has("sealed_doors"))
	assert_eq(sealed_snap["sealed_doors"].size(), doors.size())
	main.free()

	# Restoring preserves sealed state, visual lock and unsealing upon boss defeat.
	var restored := _spawn_floor_ten(1)
	restored.sound.clear_history()
	assert_eq(RunSnapshot.restore(restored, sealed_snap), OK)
	assert_true(restored.sound.last_played.is_empty())
	var restored_view: FloorView = restored.get_node("World/FloorView")
	for door in doors:
		assert_true(restored.floor_data.grid.is_door_sealed(door))
		assert_eq(restored.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
		assert_true(restored_view.is_door_sealed(door))
	_boss_of(restored).take_damage(999)
	assert_true(restored.floor_data.grid.sealed_doors.is_empty())
	var after_kill := RunSnapshot.capture(restored)
	assert_false(after_kill.has("sealed_doors"), "omitted when no doors are sealed")
	restored.free()

	# Older save: boss already awake & fighting, no offer fields, no sealed_doors, doors open.
	var legacy: Dictionary = sealed_snap.duplicate(true)
	legacy.erase("sealed_doors")
	legacy.erase("offer_resolved")
	legacy.erase("offer_accepted")
	for entry: Dictionary in legacy["doors"]:
		var cell := Vector2i(int(entry["cell"][0]), int(entry["cell"][1]))
		if doors.has(cell):
			entry["open"] = true
	var older := _spawn_floor_ten(1)
	assert_eq(RunSnapshot.restore(older, legacy), OK)
	assert_true(older.floor_data.grid.sealed_doors.is_empty())
	for door in doors:
		assert_false(older.floor_data.grid.is_door_sealed(door))
		assert_eq(older.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	older.free()

	# Invalid sealed_doors payloads are rejected cleanly.
	var bad_type := sealed_snap.duplicate(true)
	bad_type["sealed_doors"] = "bad"
	assert_eq(RunSnapshot.validate(bad_type), ERR_INVALID_DATA)

	var bad_open := sealed_snap.duplicate(true)
	for entry: Dictionary in bad_open["doors"]:
		var cell := Vector2i(int(entry["cell"][0]), int(entry["cell"][1]))
		if doors.has(cell):
			entry["open"] = true
	assert_eq(RunSnapshot.validate(bad_open), ERR_INVALID_DATA)

	var bad_dup := sealed_snap.duplicate(true)
	bad_dup["sealed_doors"].append(bad_dup["sealed_doors"][0])
	assert_eq(RunSnapshot.validate(bad_dup), ERR_INVALID_DATA)

	var bad_cell := sealed_snap.duplicate(true)
	bad_cell["sealed_doors"] = [[0, 0]]
	assert_eq(RunSnapshot.validate(bad_cell), ERR_INVALID_DATA)

	var bad_accepted := sealed_snap.duplicate(true)
	bad_accepted["offer_accepted"] = true
	assert_eq(RunSnapshot.validate(bad_accepted), ERR_INVALID_DATA)

	var bad_no_resolved := sealed_snap.duplicate(true)
	bad_no_resolved.erase("offer_resolved")
	bad_no_resolved.erase("offer_accepted")
	assert_eq(RunSnapshot.validate(bad_no_resolved), ERR_INVALID_DATA)

	var bad_unresolved := sealed_snap.duplicate(true)
	bad_unresolved["offer_resolved"] = false
	bad_unresolved.erase("offer_accepted")
	assert_eq(RunSnapshot.validate(bad_unresolved), ERR_INVALID_DATA)

	var bad_pending := sealed_snap.duplicate(true)
	bad_pending.erase("offer_resolved")
	bad_pending.erase("offer_accepted")
	bad_pending["offer_pending"] = true
	assert_eq(RunSnapshot.validate(bad_pending), ERR_INVALID_DATA)


func test_rejecting_offer_evicts_pursuing_enemy_from_doorway_and_saves_cleanly() -> void:
	var main := _spawn_floor_ten(42)
	var boss := _boss_of(main)
	assert_not_null(boss)
	var geom := _door_geometry(main)
	var door: Vector2i = geom["door"]
	var inside: Vector2i = geom["inside"]
	var outside: Vector2i = geom["outside"]
	var room := BossSpawner.beacon_room(main.floor_data)
	var grid: GridMapData = main.floor_data.grid

	# Pick an existing ranged pursuer so we also verify position-bound telegraphs cancel cleanly.
	var pursuer: RangedUnit = null
	for enemy: DamageableEntity in main.enemies:
		if enemy is RangedUnit and enemy.is_alive():
			pursuer = enemy as RangedUnit
			break
	assert_not_null(pursuer)

	# Trigger the offer while the knight is inside the beacon room, then place the pursuer
	# directly on the doorway with an active warning aimed from the threshold.
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(main._offer_popup.visible)
	pursuer.awake = true
	pursuer.cell = door
	pursuer.attack.begin(door, [inside], CombatConfig.RANGED_UNIT_DAMAGE_HALF_HEARTS, main.turns.get_turn())
	assert_true(pursuer.attack.is_active())
	assert_eq(RunSnapshot.validate(RunSnapshot.capture(main)), OK)

	watch_signals(main)
	main._offer_popup._cancel()

	assert_signal_emit_count(main, "boss_doors_sealed", 1)
	assert_true(grid.is_door_sealed(door), "doorway still seals immediately")
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	assert_ne(pursuer.cell, door, "pursuer was pushed off the sealed doorway")
	assert_false(pursuer.attack.is_active(), "displaced pursuer warning is cancelled")
	assert_true(grid.is_walkable(pursuer.cell), "pursuer landed on a walkable cell")
	assert_false(room.has_point(pursuer.cell), "pursuer was pushed outside the beacon room")
	assert_eq(pursuer.cell, outside, "pursuer was pushed to the corridor tile outside the door")

	var snap: Dictionary = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	assert_eq(RunSnapshot.validate(snap), OK, "autosave after eviction is valid")
	var evicted_cell := pursuer.cell
	main.free()

	var restored := _spawn_floor_ten(1)
	assert_eq(RunSnapshot.restore(restored, snap), OK, "autosave restores cleanly")
	assert_true(restored.floor_data.grid.is_door_sealed(door))
	assert_eq(restored.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	var found_evicted := false
	for enemy: DamageableEntity in restored.enemies:
		assert_ne(enemy.cell, door)
		if enemy.cell == evicted_cell:
			found_evicted = true
	assert_true(found_evicted, "restored roster preserves the evicted pursuer")
	restored.free()


func test_rejecting_offer_skips_doorway_occupied_by_movement_blocker_and_saves_cleanly() -> void:
	var main := _spawn_floor_ten(42)
	var boss := _boss_of(main)
	assert_not_null(boss)
	var geom := _door_geometry(main)
	var door: Vector2i = geom["door"]
	var grid: GridMapData = main.floor_data.grid

	main.player.cell = main.floor_data.elevator_cell
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(main._offer_popup.visible)

	grid.movement_blocker = door
	main._offer_popup._cancel()

	assert_false(grid.is_door_sealed(door), "doorway with movement_blocker is not sealed")
	assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	assert_eq(RunSnapshot.validate(snap), OK)
	main.free()

	var restored := _spawn_floor_ten(1)
	assert_eq(RunSnapshot.restore(restored, snap), OK)
	assert_false(restored.floor_data.grid.is_door_sealed(door))
	restored.free()


func test_boss_door_sealing_is_deterministic_for_same_seed() -> void:
	var snaps := []
	for replay in 2:
		var main := _spawn_floor_ten(77)
		main.player.cell = main.floor_data.elevator_cell
		assert_true(main.turns.submit_action(TurnAction.wait()))
		main._offer_popup._cancel()
		snaps.append(RunSnapshot.capture(main))
		main.free()
	assert_eq(snaps[0], snaps[1])
	assert_true(snaps[0].has("sealed_doors"))
