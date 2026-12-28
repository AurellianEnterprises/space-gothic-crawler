extends GutTest
## Tests for #307: Boss / miniboss room lock-in for Warden, currency and secret-room minibosses.

const MAIN_SCENE := "res://scenes/main.tscn"

var viewport: SubViewport


class _StepOntoActor extends BasicDemon:
	var target_cell: Vector2i
	var tracked_door: Vector2i
	var effects_node: Node
	var saw_door_sealed := false
	var saw_fire_before_turn := false

	func _init(
		start_cell: Vector2i,
		dest: Vector2i,
		door: Vector2i,
		effects: Node,
		grid: GridMapData,
		p: PlayerState,
		t: TurnManager
	) -> void:
		super(start_cell, grid, p, t)
		target_cell = dest
		tracked_door = door
		effects_node = effects

	func take_turn(_turn: int) -> void:
		saw_door_sealed = _grid.is_miniboss_door_sealed(tracked_door)
		for child in effects_node.get_children():
			if child is MinibossFireEffect:
				saw_fire_before_turn = true
		cell = target_cell


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_main(seed_value: int = 42, depth: int = 1) -> Node2D:
	var instance: Node2D = load(MAIN_SCENE).instantiate()
	instance.run_seed = seed_value
	instance.floor_index = depth
	viewport.add_child(instance)
	return instance


func _spawn_with_secret_room(depth: int = 7) -> Node2D:
	var main := _spawn_main(42, 1)
	main.health.half_hearts = 1
	main.floor_index = depth
	for s in range(1, 100):
		if FloorGenerator.generate(s, depth, true, 1.0, true, 1.0).secret_room.has_area():
			main.run_seed = s
			break
	main._enter_floor()
	return main


func _clear_live_enemies(main: Node2D, keep: DamageableEntity = null) -> void:
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy != keep:
			main.turns.unregister_actor(enemy)
			main.currency.unwatch(enemy)
			main._remove_enemy(enemy)


## Returns {door, inside, outside, dir_in, dir_out} for the first doorway of `room`.
func _door_geometry(main: Node2D, room: Rect2i) -> Dictionary:
	var doors := MinibossEncounter.room_doors(main.floor_data.grid, room)
	assert_gt(doors.size(), 0, "room has at least one doorway")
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


func _add_extra_door(grid: GridMapData, room: Rect2i, existing: Array[Vector2i], type: GridMapData.Cell) -> Vector2i:
	for y in range(room.position.y - 1, room.end.y + 1):
		for x in range(room.position.x - 1, room.end.x + 1):
			var c := Vector2i(x, y)
			if room.has_point(c) or existing.has(c) or not grid.is_in_bounds(c):
				continue
			for dir: Facing.Dir in Facing.Dir.values():
				var step := Facing.offset(dir)
				var outside := c - step
				if (
					room.has_point(c + step)
					and grid.is_in_bounds(outside)
					and not room.has_point(outside)
					and grid.get_cell(c) == GridMapData.Cell.WALL
				):
					grid.set_cell(c, type)
					return c
	return Vector2i(-1, -1)


func test_fresh_floor_keeps_all_three_minibosses_pending_at_their_planned_cells() -> void:
	# Floor 10 seed 42 has both a Warden and a currency room.
	var main := _spawn_main(42, 10)
	for enemy: DamageableEntity in main.enemies:
		assert_false(enemy is Miniboss, "no miniboss is live at floor start")
	for target: DamageableEntity in main.attacks.get_targets():
		assert_false(target is Miniboss, "no miniboss is targetable before entering its room")
	assert_false(main.is_miniboss_defeated, "pending Warden keeps upgrade table locked")
	assert_eq(main.upgrade_table.state, UpgradeTable.State.LOCKED)
	assert_true(main.get_node("World/FloorView/CurrencyDoor").visible, "currency marker visible while pending")
	var warden_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	var currency_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.CURRENCY)
	assert_not_null(warden_enc)
	assert_not_null(currency_enc)
	assert_eq(warden_enc.state, MinibossEncounter.State.PENDING)
	assert_eq(currency_enc.state, MinibossEncounter.State.PENDING)
	assert_true(main.floor_data.upgrade_table_room.has_point(warden_enc.planned_cell))
	assert_ne(warden_enc.planned_cell, main.floor_data.upgrade_table_room.get_center())
	assert_true(main.floor_data.currency_room.has_point(currency_enc.planned_cell))
	assert_ne(currency_enc.planned_cell, main.floor_data.currency_room.get_center())
	main.free()

	# Secret room on floor 7 stays pending with marker visible and planned cell on secret_chest.
	var secret_main := _spawn_with_secret_room(7)
	for enemy: DamageableEntity in secret_main.enemies:
		assert_false(enemy is Miniboss, "secret guard is not live at floor start")
	assert_true(secret_main.get_node("World/FloorView/SecretDoor").visible, "secret marker visible while pending")
	var secret_enc: MinibossEncounter = secret_main.get_miniboss_encounter(MinibossEncounter.Kind.SECRET)
	assert_not_null(secret_enc)
	assert_eq(secret_enc.state, MinibossEncounter.State.PENDING)
	assert_eq(secret_enc.planned_cell, secret_main.floor_data.secret_chest)
	secret_main.free()


func test_doorway_does_not_trigger_but_step_dash_and_lunge_inside_do() -> void:
	# 1. Standing on doorway does nothing; walking one step inside triggers.
	var main := _spawn_main(42, 1)
	_clear_live_enemies(main)
	var room: Rect2i = main.floor_data.upgrade_table_room
	var geom := _door_geometry(main, room)
	var door: Vector2i = geom["door"]
	var inside: Vector2i = geom["inside"]
	var outside: Vector2i = geom["outside"]
	var dir_in: Facing.Dir = geom["dir_in"]
	main.floor_data.grid.set_cell(door, GridMapData.Cell.DOOR_OPEN)

	main.player.cell = outside
	main.player.facing = dir_in
	assert_true(main.movement.try_move(dir_in))
	assert_eq(main.player.cell, door)
	assert_eq(main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN).state, MinibossEncounter.State.PENDING)
	assert_false(main.floor_data.grid.is_door_sealed(door), "doorway threshold does not trigger lock-in")
	assert_true(main.enemies.is_empty())

	assert_true(main.movement.try_move(dir_in))
	assert_eq(main.player.cell, inside)
	assert_eq(main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN).state, MinibossEncounter.State.LOCKED)
	assert_true(main.floor_data.grid.is_miniboss_door_sealed(door))
	assert_eq(main.enemies.size(), 1)
	assert_true(main.enemies[0] is Miniboss)
	main.free()

	# 2. Dashing past the first inside tile still triggers the encounter.
	var dash_main := _spawn_main(42, 1)
	_clear_live_enemies(dash_main)
	var d_room: Rect2i = dash_main.floor_data.upgrade_table_room
	var d_geom := _door_geometry(dash_main, d_room)
	var d_door: Vector2i = d_geom["door"]
	var d_inside: Vector2i = d_geom["inside"]
	var d_step := Facing.offset(d_geom["dir_in"])
	var d_deeper: Vector2i = d_inside + d_step
	dash_main.floor_data.grid.set_cell(d_door, GridMapData.Cell.DOOR_OPEN)
	dash_main.floor_data.grid.cover.erase(d_inside)
	dash_main.floor_data.grid.set_cell(d_inside, GridMapData.Cell.FLOOR)
	dash_main.floor_data.grid.cover.erase(d_deeper)
	dash_main.floor_data.grid.set_cell(d_deeper, GridMapData.Cell.FLOOR)
	dash_main.player.cell = d_door
	dash_main.player.facing = d_geom["dir_in"]
	assert_true(dash_main.movement.try_move_to(d_deeper), "dash lands deeper inside room")
	assert_eq(dash_main.player.cell, d_deeper)
	assert_eq(dash_main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN).state, MinibossEncounter.State.LOCKED)
	assert_true(dash_main.floor_data.grid.is_miniboss_door_sealed(d_door))
	assert_eq(dash_main.enemies.size(), 1)
	dash_main.free()

	# 3. Lunging across the doorway deeper inside still triggers the encounter.
	var lunge_main := _spawn_main(42, 1)
	_clear_live_enemies(lunge_main)
	var basket: Array[StringName] = [&"keen_edge", &"wide_sweep", &"lunge"]
	lunge_main.upgrades.apply_purchase(basket)
	assert_true(lunge_main.utility.ability is LungeAbility)
	var l_room: Rect2i = lunge_main.floor_data.upgrade_table_room
	var l_geom := _door_geometry(lunge_main, l_room)
	var l_door: Vector2i = l_geom["door"]
	var l_inside: Vector2i = l_geom["inside"]
	var l_deeper: Vector2i = l_inside + Facing.offset(l_geom["dir_in"])
	lunge_main.floor_data.grid.set_cell(l_door, GridMapData.Cell.DOOR_OPEN)
	lunge_main.floor_data.grid.cover.erase(l_inside)
	lunge_main.floor_data.grid.set_cell(l_inside, GridMapData.Cell.FLOOR)
	lunge_main.floor_data.grid.cover.erase(l_deeper)
	lunge_main.floor_data.grid.set_cell(l_deeper, GridMapData.Cell.FLOOR)
	lunge_main.player.cell = l_door
	lunge_main.player.facing = l_geom["dir_in"]
	assert_true(lunge_main.utility.try_use(), "lunge crosses doorway into deeper room tile")
	assert_eq(lunge_main.player.cell, l_deeper)
	assert_eq(lunge_main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN).state, MinibossEncounter.State.LOCKED)
	assert_true(lunge_main.floor_data.grid.is_miniboss_door_sealed(l_door))
	assert_eq(lunge_main.enemies.size(), 1)
	lunge_main.free()


func test_multi_entrance_broken_door_eviction_caution_tape_and_skulls() -> void:
	var main := _spawn_main(42, 1)
	_clear_live_enemies(main)
	var room: Rect2i = main.floor_data.upgrade_table_room
	var grid: GridMapData = main.floor_data.grid
	var view: FloorView = main.get_node("World/FloorView")
	var initial_doors := MinibossEncounter.room_doors(grid, room)
	# Break the first doorway and add a second doorway so both multi-entrance and broken doors are tested.
	grid.set_cell(initial_doors[0], GridMapData.Cell.DOOR_BROKEN)
	var extra_door := _add_extra_door(grid, room, initial_doors, GridMapData.Cell.DOOR_OPEN)
	assert_ne(extra_door, Vector2i(-1, -1))
	var all_doors := MinibossEncounter.room_doors(grid, room)
	assert_gte(all_doors.size(), 2)

	# Put a living enemy on the extra doorway to verify #278 eviction before sealing.
	var bystander := BasicDemon.new(extra_door, grid, main.player, main.turns)
	main._register_floor_enemy(bystander, RewardConfig.Tier.NORMAL)

	var geom := _door_geometry(main, room)
	watch_signals(main)
	main.player.cell = geom["door"]
	main.player.facing = geom["dir_in"]
	assert_true(main.movement.try_move(geom["dir_in"]))

	# Miniboss sealing must not emit boss_doors_sealed (floor 10 final-boss haptics signal).
	assert_signal_not_emitted(main, "boss_doors_sealed")
	assert_ne(bystander.cell, extra_door, "enemy on entrance was pushed off before sealing")
	for door: Vector2i in all_doors:
		assert_true(grid.is_miniboss_door_sealed(door), "door %s sealed as miniboss lock" % door)
		assert_false(grid.is_boss_door_sealed(door))
		assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
		assert_true(view.is_miniboss_door_sealed(door), "caution-tape overlay drawn on %s" % door)
		assert_eq(view.get_cell_atlas_coords(door), Vector2i(GridMapData.Cell.DOOR_CLOSED, 0))
		var hallway := MinibossEncounter.hallway_tile_for_door(grid, room, door)
		assert_ne(hallway, Vector2i(-1, -1))
		assert_true(view.has_lock_skull(hallway), "skull icon drawn on hallway tile %s" % hallway)


func test_fire_telegraph_burning_cue_input_lock_and_occupied_fallback() -> void:
	var main := _spawn_main(42, 1)
	_clear_live_enemies(main)
	main.instant_miniboss_telegraph = false
	var enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	var planned: Vector2i = enc.planned_cell
	var room: Rect2i = main.floor_data.upgrade_table_room
	var grid: GridMapData = main.floor_data.grid
	var effects: AttackEffects = main.get_node("World/AttackEffects")

	# Land the knight directly onto the planned spawn cell so fallback selection is exercised.
	var step_from := planned + Vector2i.LEFT
	if not grid.is_walkable(step_from):
		step_from = planned + Vector2i.RIGHT
	main.player.cell = step_from
	main.player.facing = Facing.toward(planned - step_from, Facing.Dir.EAST)
	main.sound.clear_history()
	# Move onto the planned cell inside the room.
	main.player.cell = planned
	assert_true(main.turns.submit_action(TurnAction.wait()))

	# During telegraph: doors are sealed, fire effect is visible, burning cue not yet played,
	# miniboss not yet registered, and player input is locked.
	assert_true(main.is_miniboss_telegraph_active())
	assert_eq(enc.state, MinibossEncounter.State.TELEGRAPHING)
	assert_true(main.turns.paused, "input is paused during telegraph")
	assert_false(main.turns.submit_action(TurnAction.wait()), "knight cannot act during telegraph")
	assert_true(main.enemies.is_empty(), "miniboss waits for telegraph to finish")
	assert_eq(main.sound.last_played.count(&"miniboss_spawn"), 0)
	var has_fire := false
	var fire_cell := Vector2i(-1, -1)
	for child in effects.get_children():
		if child is MinibossFireEffect:
			has_fire = true
			fire_cell = (child as MinibossFireEffect).cell
	assert_true(has_fire, "fire telegraph effect spawned")
	assert_ne(fire_cell, planned, "occupied planned cell falls back to a free room tile")
	assert_true(room.has_point(fire_cell))
	assert_ne(fire_cell, room.get_center(), "Warden fallback still avoids the table center")

	# Completing the telegraph plays the burning cue, registers the miniboss at the fallback tile,
	# and unlocks input.
	assert_true(main.finish_miniboss_telegraph())
	assert_false(main.is_miniboss_telegraph_active())
	assert_eq(main.sound.last_played.count(&"miniboss_spawn"), 1)
	assert_eq(enc.state, MinibossEncounter.State.LOCKED)
	assert_eq(main.enemies.size(), 1)
	assert_eq(main.enemies[0].cell, fire_cell)
	assert_false((main.enemies[0] as Miniboss).awake, "newly spawned miniboss starts asleep")
	assert_false(main.turns.paused, "input unlocks after telegraph")


func test_locked_doors_block_movement_sight_shots_and_breaking() -> void:
	var main := _spawn_main(42, 1)
	_clear_live_enemies(main)
	var room: Rect2i = main.floor_data.upgrade_table_room
	var grid: GridMapData = main.floor_data.grid
	var geom := _door_geometry(main, room)
	var door: Vector2i = geom["door"]
	var inside: Vector2i = geom["inside"]
	var outside: Vector2i = geom["outside"]
	var dir_out: Facing.Dir = geom["dir_out"]
	grid.set_cell(door, GridMapData.Cell.DOOR_OPEN)

	main.player.cell = door
	main.player.facing = geom["dir_in"]
	assert_true(main.movement.try_move(geom["dir_in"]))
	assert_true(grid.is_miniboss_door_sealed(door))

	# Knight cannot toggle, walk through, melee-break or shoot through the locked door.
	main.player.cell = inside
	main.player.facing = dir_out
	assert_false(main._can_toggle_door())
	assert_false(main._try_toggle_door())
	assert_false(main.movement.try_move(dir_out))
	assert_false(BasicDemon.has_line_of_sight(grid, inside, outside))
	assert_false(Grenadier.has_throw_sight(grid, inside, outside))

	var outside_target := DamageableEntity.new(outside, 10)
	main.attacks.add_target(outside_target)
	assert_true(main.attacks.try_melee())
	assert_true(grid.is_miniboss_door_sealed(door))
	assert_eq(outside_target.hp, 10)
	main.turns.attacked_this_turn = false
	assert_true(main.attacks.try_ranged())
	assert_eq(outside_target.hp, 10, "ranged shot blocked by locked door")
	assert_false(DoorBreaking.can_enter(grid, door))
	assert_false(DoorBreaking.try_break(grid, door))


func test_death_unseals_only_that_room_removes_skulls_and_keeps_rewards() -> void:
	# Warden + Currency room on floor 10 (seed 42): killing currency guard must not unlock Warden room.
	var main := _spawn_main(42, 10)
	var boss: FinalBoss = null
	for enemy: DamageableEntity in main.enemies:
		if enemy is FinalBoss:
			boss = enemy as FinalBoss
	_clear_live_enemies(main, boss)
	var grid: GridMapData = main.floor_data.grid
	var view: FloorView = main.get_node("World/FloorView")
	var w_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	var c_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.CURRENCY)
	assert_not_null(w_enc)
	assert_not_null(c_enc)

	main._begin_miniboss_encounter(w_enc, false)
	main._begin_miniboss_encounter(c_enc, false)
	var w_doors := w_enc.entrances.duplicate()
	var c_doors := c_enc.entrances.duplicate()
	var w_skulls := w_enc.hallway_skull_cells(grid)
	var c_skulls := c_enc.hallway_skull_cells(grid)
	assert_gt(w_doors.size(), 0)
	assert_gt(c_doors.size(), 0)

	# Kill currency guard -> currency doors unseal, currency skulls gone, currency paid;
	# Warden doors & skulls stay locked, upgrade table stays locked.
	var currency_before: int = main.currency.total
	c_enc.enemy.take_damage(99)
	assert_true(main.currency_reward_granted)
	assert_eq(main.currency.total, currency_before + RewardConfig.MINIBOSS_KILL_CURRENCY + 5)
	for door: Vector2i in c_doors:
		assert_false(grid.is_door_sealed(door))
		assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	for skull: Vector2i in c_skulls:
		assert_eq(
			view.has_lock_skull(skull),
			w_skulls.has(skull),
			"currency skull clears unless shared with still-locked Warden entrance"
		)
	for door: Vector2i in w_doors:
		assert_true(grid.is_miniboss_door_sealed(door), "Warden door remains sealed")
	for skull: Vector2i in w_skulls:
		assert_true(view.has_lock_skull(skull), "Warden skull remains drawn")
	assert_eq(main.upgrade_table.state, UpgradeTable.State.LOCKED)

	# Seal final boss on floor 10 and kill it -> final boss doors unseal, Warden doors stay locked!
	main.player.cell = main.floor_data.elevator_cell
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(main._offer_popup.visible)
	main._offer_popup._cancel()
	var boss_doors := BossSpawner.beacon_room_doors(main.floor_data)
	for door: Vector2i in boss_doors:
		assert_true(grid.is_boss_door_sealed(door))
		assert_true(view.is_boss_door_sealed(door))
	boss.take_damage(999)
	assert_true(main.is_boss_defeated)
	for door: Vector2i in boss_doors:
		assert_false(grid.is_door_sealed(door), "final boss door unsealed on boss death")
	for door: Vector2i in w_doors:
		assert_true(grid.is_miniboss_door_sealed(door), "final boss death must not unseal Warden room")

	# Now kill the Warden -> Warden doors unseal, skulls vanish, upgrade table unlocks.
	w_enc.enemy.take_damage(99)
	assert_true(main.is_miniboss_defeated)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.OPEN)
	for door: Vector2i in w_doors:
		assert_false(grid.is_door_sealed(door))
		assert_eq(grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	assert_true(view.lock_skull_cells().is_empty())
	main.free()

	# Secret room: killing secret guard unseals door, clears skull, hides marker, reveals chest + potion.
	var secret_main := _spawn_with_secret_room(7)
	var s_enc: MinibossEncounter = secret_main.get_miniboss_encounter(MinibossEncounter.Kind.SECRET)
	var before_chests: int = secret_main.chests.size()
	var before_potions: int = secret_main.potions.size()
	secret_main._begin_miniboss_encounter(s_enc, false)
	var s_doors := s_enc.entrances.duplicate()
	assert_gt(s_doors.size(), 0)
	s_enc.enemy.take_damage(99)
	for door: Vector2i in s_doors:
		assert_false(secret_main.floor_data.grid.is_door_sealed(door))
		assert_eq(secret_main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	assert_true(secret_main.get_node("World/FloorView").lock_skull_cells().is_empty())
	assert_false(secret_main.get_node("World/FloorView/SecretDoor").visible)
	assert_eq(secret_main.chests.size(), before_chests + 1)
	assert_eq(secret_main.potions.size(), before_potions + 1)
	secret_main.free()


func test_save_load_pending_locked_telegraphing_and_legacy_saves() -> void:
	# 1. Pending encounter round-trip.
	var main := _spawn_main(42, 1)
	var pending_snap: Dictionary = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	assert_true(pending_snap.has("pending_minibosses"))
	assert_false(pending_snap.has("locked_minibosses"))
	assert_false(pending_snap.has("sealed_doors"))
	assert_eq(RunSnapshot.validate(pending_snap), OK)
	var restored_pending := _spawn_main(1, 1)
	assert_eq(restored_pending.resume_from(pending_snap), OK)
	var r_enc: MinibossEncounter = restored_pending.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	assert_not_null(r_enc)
	assert_eq(r_enc.state, MinibossEncounter.State.PENDING)
	assert_false(restored_pending.enemies.any(func(e: DamageableEntity) -> bool: return e is Miniboss))
	restored_pending.free()

	# 2. Save during telegraph restores room locked and finishes spawn without losing the miniboss.
	_clear_live_enemies(main)
	main.instant_miniboss_telegraph = false
	var room: Rect2i = main.floor_data.upgrade_table_room
	var geom := _door_geometry(main, room)
	main.floor_data.grid.set_cell(geom["door"], GridMapData.Cell.DOOR_OPEN)
	main.player.cell = geom["door"]
	main.player.facing = geom["dir_in"]
	assert_true(main.movement.try_move(geom["dir_in"]))
	assert_true(main.is_miniboss_telegraph_active())
	var tele_snap: Dictionary = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	assert_true(tele_snap.has("locked_minibosses"))
	assert_true(tele_snap.has("sealed_doors"))
	assert_eq(RunSnapshot.validate(tele_snap), OK)

	var restored_tele := _spawn_main(1, 1)
	restored_tele.sound.clear_history()
	assert_eq(restored_tele.resume_from(tele_snap), OK)
	assert_true(restored_tele.sound.last_played.is_empty(), "finishing spawn on load plays no sound")
	var tele_warden: Miniboss = restored_tele._find_living_miniboss(MinibossEncounter.Kind.WARDEN)
	assert_not_null(tele_warden, "miniboss is spawned on load and not lost")
	assert_true(restored_tele.floor_data.grid.is_miniboss_door_sealed(geom["door"]))
	assert_false(restored_tele.get_node("World/FloorView").lock_skull_cells().is_empty())

	# 3. Save while locked & fighting round-trips doors, skulls, and unseals on kill.
	tele_warden.take_damage(2)
	var locked_snap: Dictionary = JSON.parse_string(JSON.stringify(RunSnapshot.capture(restored_tele)))
	assert_true(locked_snap.has("locked_minibosses"))
	assert_false(locked_snap.locked_minibosses[0].has("cell"))
	var restored_locked := _spawn_main(1, 1)
	assert_eq(restored_locked.resume_from(locked_snap), OK)
	var lw: Miniboss = restored_locked._find_living_miniboss(MinibossEncounter.Kind.WARDEN)
	assert_not_null(lw)
	assert_eq(lw.hp, CombatConfig.MINIBOSS_HP - 2)
	assert_true(restored_locked.floor_data.grid.is_miniboss_door_sealed(geom["door"]))
	lw.take_damage(99)
	assert_false(restored_locked.floor_data.grid.is_door_sealed(geom["door"]))
	assert_true(restored_locked.get_node("World/FloorView").lock_skull_cells().is_empty())

	# 4. Older save without pending_minibosses / locked_minibosses loads with saved miniboss and open doors.
	var legacy: Dictionary = locked_snap.duplicate(true)
	legacy.erase("locked_minibosses")
	legacy.erase("pending_minibosses")
	legacy.erase("sealed_doors")
	for d: Dictionary in legacy.doors:
		d.open = true
	var restored_legacy := _spawn_main(1, 1)
	assert_eq(restored_legacy.resume_from(legacy), OK)
	assert_not_null(restored_legacy._find_living_miniboss(MinibossEncounter.Kind.WARDEN))
	assert_true(restored_legacy.floor_data.grid.sealed_doors.is_empty(), "older save is not locked retroactively")
	assert_true(restored_legacy.get_node("World/FloorView").lock_skull_cells().is_empty())

	# 5. Tampered sealed_doors without matching locked_minibosses is rejected on floor 1.
	var bad_sealed: Dictionary = locked_snap.duplicate(true)
	bad_sealed.erase("locked_minibosses")
	assert_eq(RunSnapshot.validate(bad_sealed), ERR_INVALID_DATA)

	restored_tele.free()
	restored_locked.free()
	restored_legacy.free()
	main.free()


func test_last_ap_entry_resolves_fire_and_spawn_after_actor_moves_onto_planned_cell() -> void:
	var main := _spawn_main(42, 1)
	_clear_live_enemies(main)
	main.instant_miniboss_telegraph = false
	var enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	var planned: Vector2i = enc.planned_cell
	var room: Rect2i = main.floor_data.upgrade_table_room
	var grid: GridMapData = main.floor_data.grid
	var effects: AttackEffects = main.get_node("World/AttackEffects")
	var geom := _door_geometry(main, room)
	var door: Vector2i = geom["door"]
	var inside: Vector2i = geom["inside"]
	var dir_in: Facing.Dir = geom["dir_in"]
	assert_ne(inside, planned, "planned spawn starts free when knight steps onto entry tile")
	grid.set_cell(door, GridMapData.Cell.DOOR_OPEN)

	# Place a live actor on another room tile that moves onto `planned` on its turn.
	var actor_start := Vector2i(-1, -1)
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			var tile := Vector2i(x, y)
			if tile != planned and tile != inside and tile != room.get_center() and grid.is_walkable(tile):
				actor_start = tile
				break
		if actor_start != Vector2i(-1, -1):
			break
	assert_ne(actor_start, Vector2i(-1, -1), "found free starting tile for actor")

	var mover := _StepOntoActor.new(
		actor_start, planned, door, effects, grid, main.player, main.turns
	)
	main._register_floor_enemy(mover, RewardConfig.Tier.NORMAL)

	# Spend the knight's last AP to step inside the room.
	assert_true(main.turns.set_turn(0, 1))
	main.player.cell = door
	main.player.facing = dir_in
	assert_true(main.movement.try_move(dir_in))

	# Entrance sealed before actors ran; fire waited until after actor moved onto `planned`.
	assert_true(mover.saw_door_sealed, "doorway sealed immediately on step-in before actor turns")
	assert_false(mover.saw_fire_before_turn, "fire telegraph waited until after actor turns")
	assert_eq(mover.cell, planned, "actor moved onto the planned spawn tile during the turn")
	assert_true(main.is_miniboss_telegraph_active())

	var fire_cells: Array[Vector2i] = []
	for child in effects.get_children():
		if child is MinibossFireEffect:
			fire_cells.append((child as MinibossFireEffect).cell)
	assert_eq(fire_cells.size(), 1, "exactly one fire telegraph played")
	var fire_cell := fire_cells[0]
	assert_eq(fire_cell, main.telegraphing_miniboss_cell())
	assert_ne(fire_cell, planned, "fire reflects post-actor fallback tile instead of occupied planned tile")
	assert_true(room.has_point(fire_cell))
	assert_ne(fire_cell, room.get_center())

	# Finishing the telegraph spawns the miniboss on the exact same tile as the fire.
	assert_true(main.finish_miniboss_telegraph())
	assert_eq(enc.state, MinibossEncounter.State.LOCKED)
	assert_not_null(enc.enemy)
	assert_eq(enc.enemy.cell, fire_cell, "fire telegraph tile and actual miniboss spawn agree")
	assert_ne(enc.enemy.cell, planned)
	main.free()


func test_same_seed_lock_in_replays_deterministically() -> void:
	var results: Array = []
	for _run in 2:
		var main := _spawn_main(42, 1)
		_clear_live_enemies(main)
		var room: Rect2i = main.floor_data.upgrade_table_room
		var geom := _door_geometry(main, room)
		main.floor_data.grid.set_cell(geom["door"], GridMapData.Cell.DOOR_OPEN)
		main.player.cell = geom["door"]
		main.player.facing = geom["dir_in"]
		assert_true(main.movement.try_move(geom["dir_in"]))
		var enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
		results.append([enc.enemy.cell, enc.entrances, main.floor_data.grid.sealed_doors.keys()])
		main.free()
	assert_eq(results[0], results[1])
