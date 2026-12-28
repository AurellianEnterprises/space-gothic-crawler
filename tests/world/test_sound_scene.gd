extends GutTest
## Scene-level tests for Sound v1 hooks in Main.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport
var main: Node2D


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	main = _spawn_main(42, 1)


func _spawn_main(seed_value: int, depth: int) -> Node2D:
	var instance: Node2D = load(MAIN_SCENE).instantiate()
	instance.run_seed = seed_value
	instance.floor_index = depth
	viewport.add_child(instance)
	return instance


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _first_demon(scene: Node2D) -> BasicDemon:
	for enemy in scene.enemies:
		if enemy is BasicDemon:
			return enemy as BasicDemon
	return null


func _warden(scene: Node2D) -> Miniboss:
	for enemy in scene.enemies:
		if enemy is Miniboss and not enemy.is_optional():
			return enemy as Miniboss
	var enc: MinibossEncounter = scene.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if enc != null and enc.state == MinibossEncounter.State.PENDING:
		scene._begin_miniboss_encounter(enc, false)
		scene.sound.clear_history()
		return enc.enemy
	return null


func _boss(scene: Node2D) -> FinalBoss:
	for enemy in scene.enemies:
		if enemy is FinalBoss:
			return enemy as FinalBoss
	return null


func test_scene_start_plays_no_sounds_and_uses_default_volume() -> void:
	assert_not_null(main.sound)
	assert_false(main.sound.muted)
	assert_almost_eq(main.sound.volume, SoundConfig.DEFAULT_VOLUME, 0.0001)
	assert_true(main.sound.last_played.is_empty(), "no sounds play before player action")


func test_melee_plays_once_on_swing() -> void:
	main.sound.clear_history()
	assert_true(main.attacks.try_melee())
	assert_eq(main.sound.last_played.count(&"melee"), 1)


func test_shot_plays_once_on_ranged_fire() -> void:
	main.sound.clear_history()
	assert_true(main.attacks.try_ranged())
	assert_eq(main.sound.last_played.count(&"shot"), 1)


func test_shove_plays_once_only_when_shove_succeeds() -> void:
	# Failed shove (no enemy in front) plays nothing.
	main.sound.clear_history()
	assert_false(main.utility.try_use())
	assert_eq(main.sound.last_played.count(&"shove"), 0)

	# Place an enemy directly in front with an open destination behind it.
	var demon := _first_demon(main)
	assert_not_null(demon)
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position + Vector2i(0, 1)
	main.player.facing = Facing.Dir.EAST
	demon.cell = main.player.cell + Vector2i.RIGHT
	demon.awake = false
	main.sound.clear_history()
	assert_true(main.utility.try_use())
	assert_eq(main.sound.last_played.count(&"shove"), 1)


func test_player_hit_plays_once_on_damage_and_not_when_dead() -> void:
	main.sound.clear_history()
	main.apply_hit_to_player(1, main.player.cell + Vector2i.UP)
	assert_eq(main.sound.last_played, [&"player_hit"] as Array[StringName])

	main.sound.clear_history()
	main.apply_hit_to_player(0, main.player.cell + Vector2i.UP)
	assert_true(main.sound.last_played.is_empty())

	# Kill the knight, then verify another hit on the dead knight plays nothing.
	main.apply_hit_to_player(main.health.half_hearts, main.player.cell + Vector2i.UP)
	main.sound.clear_history()
	main.apply_hit_to_player(1, main.player.cell + Vector2i.UP)
	assert_true(main.sound.last_played.is_empty())


func test_enemy_hit_and_enemy_death_play_once_each() -> void:
	var demon := _first_demon(main)
	assert_not_null(demon)
	demon.hp = 4
	main.sound.clear_history()
	demon.take_damage(1)
	assert_eq(main.sound.last_played, [&"enemy_hit"] as Array[StringName])

	main.sound.clear_history()
	demon.take_damage(demon.hp)
	assert_eq(main.sound.last_played, [&"enemy_hit", &"enemy_death"] as Array[StringName])


func test_warning_plays_once_when_enemy_warning_starts_and_not_on_cancel() -> void:
	var warden := _warden(main)
	assert_not_null(warden)
	# Put the knight inside the Warden's front arc so it starts a warning on its turn.
	warden.awake = true
	warden.facing = Facing.Dir.SOUTH
	var target := Facing.cell_front(warden.cell, warden.facing)
	if not main.floor_data.grid.is_walkable(target):
		warden.facing = Facing.Dir.NORTH
		target = Facing.cell_front(warden.cell, warden.facing)
	main.player.cell = target
	main.sound.clear_history()
	warden.take_turn(main.turns.get_turn() + 1)
	assert_true(warden.attack.is_active())
	assert_eq(main.sound.last_played, [&"warning"] as Array[StringName])

	# Cancelling the warning does not play warning again.
	main.sound.clear_history()
	warden.attack.cancel()
	assert_true(main.sound.last_played.is_empty())

	# RushCrawler's jump warning also routes through TelegraphBoard once.
	var crawler := RushCrawler.new(
		main.player.cell + Vector2i.RIGHT * (CombatConfig.RUSH_JUMP_GAP + 1),
		main.floor_data.grid,
		main.player,
		main.telegraph_board
	)
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position + Vector2i(0, 1)
	crawler.cell = main.player.cell + Vector2i.RIGHT * (CombatConfig.RUSH_JUMP_GAP + 1)
	crawler.awake = true
	main.sound.clear_history()
	crawler.take_turn(main.turns.get_turn() + 1)
	assert_true(crawler.paused)
	assert_eq(main.sound.last_played, [&"warning"] as Array[StringName])
	crawler.cancel_pause()


func test_sanctify_plays_once_without_enemy_death_for_dusted_demons() -> void:
	main.player.cell = main.floor_data.altar_room.get_center()
	main.sound.clear_history()
	assert_true(main._try_interact())
	assert_eq(main.sound.last_played, [&"sanctify"] as Array[StringName])


func test_upgrade_bought_plays_once_on_confirm_and_not_on_cancel() -> void:
	main.upgrade_table.unlock()
	main.currency.set_total(20)
	main.player.cell = main.floor_data.upgrade_table_room.get_center()
	assert_true(main._try_interact())
	var screen: UpgradeScreen = main.get_node("Hud/UpgradeScreen")
	var close_btn: TextureButton = screen.find_child("CloseButton", true, false)
	var confirm_btn: TextureButton = screen.find_child("ConfirmButton", true, false)

	# Closing without confirming plays nothing.
	main.sound.clear_history()
	close_btn.pressed.emit()
	assert_true(main.sound.last_played.is_empty())

	# Re-open, add a pick, confirm: plays upgrade_bought once.
	assert_true(main._try_interact())
	assert_true(main.upgrade_table.add(&"keen_edge"))
	main.sound.clear_history()
	confirm_btn.pressed.emit()
	assert_eq(main.sound.last_played, [&"upgrade_bought"] as Array[StringName])


func test_elevator_plays_once_on_descent() -> void:
	main._unregister_enemies()
	var elevator: Vector2i = main.floor_data.elevator_cell
	var approach: Vector2i = main.floor_data.grid.get_walkable_neighbors(elevator)[0]
	main.player.cell = approach
	var step: Vector2i = elevator - approach
	var move_dir := Facing.Dir.NORTH
	for dir: Facing.Dir in Facing.Dir.values():
		if Facing.offset(dir) == step:
			move_dir = dir
			break
	main.sound.clear_history()
	var movement := PlayerMovement.new(main.floor_data.grid, main.player, main.turns)
	assert_true(movement.try_move(move_dir))
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(main.floor_index, 2)
	assert_eq(main.sound.last_played, [&"elevator"] as Array[StringName])


func test_boss_defeated_and_victory_play_once_each() -> void:
	var floor10 := _spawn_main(42, CombatConfig.BOSS_FLOOR)
	var boss := _boss(floor10)
	assert_not_null(boss)

	floor10.sound.clear_history()
	boss.take_damage(boss.hp)
	assert_eq(floor10.sound.last_played.count(&"boss_defeated"), 1)
	assert_eq(floor10.sound.last_played.count(&"enemy_death"), 1)

	floor10.player.cell = floor10.floor_data.elevator_cell
	floor10.sound.clear_history()
	assert_true(floor10._try_interact())
	assert_true(floor10.is_run_won)
	assert_eq(floor10.sound.last_played, [&"victory"] as Array[StringName])
	floor10.free()


func test_game_over_plays_once_after_lethal_player_hit() -> void:
	main.sound.clear_history()
	main.apply_hit_to_player(main.health.half_hearts, main.player.cell + Vector2i.UP)
	assert_eq(main.sound.last_played, [&"player_hit", &"game_over"] as Array[StringName])


func test_muted_plays_nothing_and_keeps_gameplay_identical() -> void:
	var a := _spawn_main(101, 1)
	var b := _spawn_main(101, 1)
	b.sound.muted = true

	for scene: Node2D in [a, b]:
		var movement := PlayerMovement.new(scene.floor_data.grid, scene.player, scene.turns)
		movement.try_move(Facing.Dir.EAST)
		scene.attacks.try_melee()
		scene.attacks.try_ranged()
		scene.apply_hit_to_player(1, scene.player.cell + Vector2i.UP)

	assert_false(a.sound.last_played.is_empty(), "unmuted run played sounds")
	assert_true(b.sound.last_played.is_empty(), "muted run played nothing")
	assert_eq(RunSnapshot.capture(a), RunSnapshot.capture(b), "muted gameplay is identical")
	a.free()
	b.free()


func test_snapshot_restore_plays_no_spurious_sounds() -> void:
	# Give the Warden an active warning, capture mid-floor snapshot, and restore it.
	var warden := _warden(main)
	assert_not_null(warden)
	warden.awake = true
	warden.facing = Facing.Dir.SOUTH
	var target := Facing.cell_front(warden.cell, warden.facing)
	if not main.floor_data.grid.is_walkable(target):
		warden.facing = Facing.Dir.NORTH
		target = Facing.cell_front(warden.cell, warden.facing)
	main.player.cell = target
	warden.take_turn(main.turns.get_turn() + 1)
	assert_true(warden.attack.is_active())

	var snap := RunSnapshot.capture(main)
	var restored: Node2D = load(MAIN_SCENE).instantiate()
	assert_eq(restored.resume_from(snap), OK)
	viewport.add_child(restored)
	assert_true(restored.sound.last_played.is_empty(), "restoring active warning plays no sound")
	restored.free()


func test_first_real_input_unlocks_web_audio_before_gameplay_action() -> void:
	main.sound.require_gesture_unlock = true
	main.sound.clear_history()
	assert_false(main.sound.is_unlocked())
	assert_false(main.sound.play(&"melee"), "blocked before first gesture")

	_key(KEY_J)
	assert_true(main.sound.is_unlocked(), "first key press unlocks SoundService in _input")
	assert_eq(main.sound.last_played.count(&"melee"), 1)


func test_music_tracks_exploration_awake_enemies_and_guarded_rooms() -> void:
	main.music.set_enabled(true)
	var music: MusicPlayer = main.music
	assert_gt(music._targets[MusicPlayer.Layer.DRONE], 0.0)
	assert_eq(music._targets[MusicPlayer.Layer.PERCUSSION], 0.0)
	assert_eq(music._targets[MusicPlayer.Layer.CHOIR], 0.0)
	var demon := _first_demon(main)
	demon.awake = true
	main._refresh()
	assert_gt(music._targets[MusicPlayer.Layer.PERCUSSION], 0.0)
	assert_eq(music._targets[MusicPlayer.Layer.CHOIR], 0.0)
	demon.take_damage(99)
	main.player.cell = main.floor_data.upgrade_table_room.get_center()
	main._refresh()
	assert_eq(music._targets[MusicPlayer.Layer.PERCUSSION], 0.0)
	assert_gt(music._targets[MusicPlayer.Layer.CHOIR], 0.0)
	var last := _spawn_main(42, CombatConfig.BOSS_FLOOR)
	last.music.set_enabled(true)
	last.player.cell = last.floor_data.elevator_cell
	last._refresh()
	assert_gt(last.music._targets[MusicPlayer.Layer.CHOIR], 0.0)


func test_corruption_layer_is_silent_at_zero_and_grows_to_a_capped_max() -> void:
	var cap := MusicPlayer.CORRUPTION_MAX_GAIN
	assert_eq(MusicPlayer.corruption_gain(0), 0.0)
	var previous := 0.0
	for level in range(1, CombatConfig.MAX_STREAK_DIFFICULTY + 1):
		var gain := MusicPlayer.corruption_gain(level)
		assert_gt(gain, previous, "difficulty %d is louder than %d" % [level, level - 1])
		previous = gain
	assert_almost_eq(MusicPlayer.corruption_gain(CombatConfig.MAX_STREAK_DIFFICULTY), cap, 0.0001)
	assert_almost_eq(MusicPlayer.corruption_gain(99), cap, 0.0001, "clamped above max")
	assert_eq(MusicPlayer.corruption_gain(-3), 0.0, "clamped below zero")
	# Stays under the quietest sound-effect peak and every other music layer.
	var quietest_sfx := 1.0
	for spec: Variant in SoundConfig._DEFINITIONS.values():
		if spec is Dictionary:
			quietest_sfx = minf(quietest_sfx, float(spec.get("gain", 0.35)))
	assert_lt(cap, quietest_sfx)
	assert_lt(cap, 0.14, "quieter than the choir bed")


func test_music_corruption_layer_follows_streak_difficulty() -> void:
	main.music.set_enabled(true)
	assert_eq(main.streak_difficulty, 0)
	assert_eq(main.music._targets[MusicPlayer.Layer.CORRUPTION], 0.0, "no corruption at difficulty 0")

	var corrupted := load(MAIN_SCENE).instantiate() as Node2D
	corrupted.run_seed = 42
	corrupted.floor_index = 1
	corrupted.streak_difficulty = CombatConfig.MAX_STREAK_DIFFICULTY
	viewport.add_child(corrupted)
	var music: MusicPlayer = corrupted.music
	music.set_enabled(true)
	assert_almost_eq(
		music._targets[MusicPlayer.Layer.CORRUPTION], MusicPlayer.CORRUPTION_MAX_GAIN, 0.0001
	)
	# Combat and choir still mix on top of the corruption layer.
	var demon := _first_demon(corrupted)
	demon.awake = true
	corrupted._refresh()
	assert_gt(music._targets[MusicPlayer.Layer.PERCUSSION], 0.0)
	assert_almost_eq(
		music._targets[MusicPlayer.Layer.CORRUPTION], MusicPlayer.CORRUPTION_MAX_GAIN, 0.0001
	)
	# Turning music off silences the corruption layer too.
	music.set_enabled(false)
	assert_eq(music._targets[MusicPlayer.Layer.CORRUPTION], 0.0)
	assert_false(music._players[MusicPlayer.Layer.CORRUPTION].playing)


func test_sanctification_swell_fades_back_to_exploration() -> void:
	var music: MusicPlayer = main.music
	music.set_enabled(true)
	main.player.cell = main.floor_data.altar_room.get_center()
	assert_true(main._try_interact())
	var choir := music._players[MusicPlayer.Layer.CHOIR]
	assert_gt(music._targets[MusicPlayer.Layer.CHOIR], 0.0)
	await wait_seconds(1.1)
	assert_gt(choir.volume_linear, 0.1)
	await wait_seconds(1.6)
	assert_lt(choir.volume_linear, 0.001)


func _find_door_pair(scene: Node2D) -> Dictionary:
	var grid: GridMapData = scene.floor_data.grid
	for y in grid.size.y:
		for x in grid.size.x:
			var door := Vector2i(x, y)
			var cell_type := grid.get_cell(door)
			if cell_type != GridMapData.Cell.DOOR_OPEN and cell_type != GridMapData.Cell.DOOR_CLOSED:
				continue
			for dir: Facing.Dir in Facing.Dir.values():
				var approach := door - Facing.offset(dir)
				if grid.is_walkable(approach) and grid.get_cell(approach) == GridMapData.Cell.FLOOR:
					return {"door": door, "approach": approach, "facing": dir}
	return {}


func _clear_enemies(scene: Node2D) -> void:
	for enemy in scene.enemies.duplicate():
		scene.turns.unregister_actor(enemy)
		scene._remove_enemy(enemy)


func test_potion_plays_once_when_drunk_and_not_when_empty() -> void:
	main.sound.clear_history()
	assert_false(main._try_drink_potion())
	assert_true(main.sound.last_played.is_empty())

	main.has_potion = true
	main.health.take_hit(2, main.player.cell + Vector2i.UP, main.player)
	main.sound.clear_history()
	assert_true(main._try_drink_potion())
	assert_eq(main.sound.last_played.count(&"potion"), 1)

	main.sound.clear_history()
	assert_false(main._try_drink_potion())
	assert_eq(main.sound.last_played.count(&"potion"), 0)


func test_door_open_close_and_break_play_once_each() -> void:
	_clear_enemies(main)
	var pair := _find_door_pair(main)
	assert_false(pair.is_empty(), "floor has an approachable door")
	var door: Vector2i = pair["door"]
	main.player.cell = pair["approach"]
	main.player.facing = pair["facing"]

	# Start closed, open -> door_open once.
	main.floor_data.grid.set_cell(door, GridMapData.Cell.DOOR_CLOSED)
	main.sound.clear_history()
	assert_true(main._try_interact())
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_OPEN)
	assert_eq(main.sound.last_played, [&"door_open"] as Array[StringName])

	# Close -> door_close once.
	main.sound.clear_history()
	assert_true(main._try_interact())
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_CLOSED)
	assert_eq(main.sound.last_played, [&"door_close"] as Array[StringName])

	# Break closed door -> door_break once.
	main.sound.clear_history()
	assert_true(DoorBreaking.try_break(main.floor_data.grid, door))
	assert_eq(main.floor_data.grid.get_cell(door), GridMapData.Cell.DOOR_BROKEN)
	assert_eq(main.sound.last_played, [&"door_break"] as Array[StringName])


func test_grenade_blast_plays_once_on_landing() -> void:
	_clear_enemies(main)
	var room: Rect2i = main.floor_data.rooms[0]
	var origin := room.position
	var target := room.position + Vector2i(2, 0)
	main.player.cell = target
	for grenade_type: Grenadier.Type in [Grenadier.Type.FIRE, Grenadier.Type.ACID]:
		var grenadier := Grenadier.new(
			origin, main.floor_data.grid, main.player, main.telegraph_board, grenade_type
		)
		grenadier.awake = true
		main.register_enemy(grenadier, GrenadierView.new(), RewardConfig.Tier.NORMAL)
		var turn: int = main.turns.get_turn() + 1
		main.sound.clear_history()
		grenadier.take_turn(turn)
		assert_true(grenadier.attack.is_active())
		assert_eq(main.sound.last_played.count(&"grenade_blast"), 0)

		main.sound.clear_history()
		grenadier.take_turn(turn + CombatConfig.DEFAULT_WARNING_TURNS)
		assert_eq(main.sound.last_played.count(&"grenade_blast"), 1)
		if grenade_type == Grenadier.Type.ACID:
			var pools: Array = main.hazard_field.hazards.filter(func(h: Hazard) -> bool: return h is AcidPool)
			assert_gt(pools.size(), 1)
			assert_eq(main.sound.last_played.count(&"acid_place"), 1)
		else:
			assert_eq(main.sound.last_played.count(&"acid_place"), 0)
		main.turns.unregister_actor(grenadier)
		main._remove_enemy(grenadier)


func test_chest_open_plays_once_and_not_when_already_open() -> void:
	_clear_enemies(main)
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position
	main.player.facing = Facing.Dir.EAST
	var chest := TreasureChest.new(main.player.cell + Vector2i.RIGHT)
	main.chests.append(chest)

	main.sound.clear_history()
	assert_true(main._try_interact())
	assert_true(chest.opened)
	assert_eq(main.sound.last_played, [&"chest_open"] as Array[StringName])

	main.sound.clear_history()
	assert_false(main._try_open_chest())
	assert_true(main.sound.last_played.is_empty())


func test_hazard_hit_plays_once_on_hazard_damage_and_not_when_dead() -> void:
	_clear_enemies(main)
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position
	var acid_cell := room.position + Vector2i.RIGHT
	main.add_hazard(AcidPool.new(acid_cell))

	main.sound.clear_history()
	assert_true(main.movement.try_move(Facing.Dir.EAST))
	assert_eq(main.sound.last_played, [&"hazard_hit"] as Array[StringName])

	# A dead knight takes no damage and plays no hazard_hit.
	main.apply_hit_to_player(main.health.half_hearts, main.player.cell + Vector2i.UP)
	main.sound.clear_history()
	main.hazard_field.resolve_player_step(
		main.player, main.enemies, main.apply_hit_to_player, main.health.is_alive
	)
	assert_true(main.sound.last_played.is_empty())


func test_aim_toggle_plays_once_per_toggle_and_not_when_firing() -> void:
	_clear_enemies(main)
	main.sound.clear_history()
	_key(KEY_K)
	assert_true(main._player_input.ranged_aiming)
	assert_eq(main.sound.last_played, [&"aim_toggle"] as Array[StringName])

	main.sound.clear_history()
	_key(KEY_K)
	assert_false(main._player_input.ranged_aiming)
	assert_eq(main.sound.last_played, [&"aim_toggle"] as Array[StringName])

	# Entering aim mode and tapping a cone cell fires shot without an extra aim_toggle.
	_key(KEY_K)
	var cone: Array[Vector2i] = main.attacks.get_ranged_cone_cells()
	assert_false(cone.is_empty())
	main.sound.clear_history()
	assert_true(main._player_input.try_tap_cell(cone[0]))
	assert_false(main._player_input.ranged_aiming)
	assert_eq(main.sound.last_played, [&"shot"] as Array[StringName])


func test_new_placeholder_sounds_stay_silent_when_muted() -> void:
	_clear_enemies(main)
	main.sound.muted = true
	main.sound.clear_history()

	# aim_toggle
	_key(KEY_K)
	_key(KEY_K)

	# potion
	main.has_potion = true
	assert_true(main._try_drink_potion())

	# chest_open
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position
	main.player.facing = Facing.Dir.EAST
	main.chests.append(TreasureChest.new(main.player.cell + Vector2i.RIGHT))
	assert_true(main._try_open_chest())

	# door_open, door_close, door_break
	var pair := _find_door_pair(main)
	var door: Vector2i = pair["door"]
	main.player.cell = pair["approach"]
	main.player.facing = pair["facing"]
	main.floor_data.grid.set_cell(door, GridMapData.Cell.DOOR_CLOSED)
	assert_true(main._try_toggle_door())
	assert_true(main._try_toggle_door())
	assert_true(DoorBreaking.try_break(main.floor_data.grid, door))

	# hazard_hit
	main.player.cell = room.position
	main.add_hazard(AcidPool.new(room.position + Vector2i.RIGHT))
	assert_true(main.movement.try_move(Facing.Dir.EAST))

	# grenade_blast
	var grenadier := Grenadier.new(
		room.position, main.floor_data.grid, main.player, main.telegraph_board, Grenadier.Type.ACID
	)
	grenadier.awake = true
	main.register_enemy(grenadier, GrenadierView.new(), RewardConfig.Tier.NORMAL)
	var turn: int = main.turns.get_turn() + 1
	grenadier.take_turn(turn)
	grenadier.take_turn(turn + CombatConfig.DEFAULT_WARNING_TURNS)

	assert_true(main.sound.last_played.is_empty(), "muted sound plays none of the new cues")


func test_enemy_wake_plays_once_per_turn_including_aggro_spread_and_silent_on_restore() -> void:
	_clear_enemies(main)
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position
	var demon_a := BasicDemon.new(room.position + Vector2i(2, 0), main.floor_data.grid, main.player)
	var demon_b := BasicDemon.new(room.position + Vector2i(3, 0), main.floor_data.grid, main.player)
	main.register_enemy(demon_a, DemonView.new(), RewardConfig.Tier.NORMAL)
	main.register_enemy(demon_b, DemonView.new(), RewardConfig.Tier.NORMAL)

	# Both demons wake on sight during the same turn -> enemy_wake plays once.
	main.sound.clear_history()
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(demon_a.awake)
	assert_true(demon_b.awake)
	assert_eq(main.sound.last_played.count(&"enemy_wake"), 1)

	# Aggro spread on the next real turn wakes multiple sleeping allies -> enemy_wake plays once.
	# Place walls blocking player sight to demon_c/demon_d while keeping spotter -> ally sight clear.
	main.floor_data.grid.set_cell(room.position + Vector2i(1, 1), GridMapData.Cell.WALL)
	main.floor_data.grid.set_cell(room.position + Vector2i(1, 2), GridMapData.Cell.WALL)
	demon_a.cell = room.position + Vector2i(2, 0)
	var demon_c := BasicDemon.new(room.position + Vector2i(2, 2), main.floor_data.grid, main.player)
	var demon_d := BasicDemon.new(room.position + Vector2i(2, 3), main.floor_data.grid, main.player)
	main.register_enemy(demon_c, DemonView.new(), RewardConfig.Tier.NORMAL)
	main.register_enemy(demon_d, DemonView.new(), RewardConfig.Tier.NORMAL)
	main.sound.clear_history()
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(demon_c.awake)
	assert_true(demon_d.awake)
	assert_eq(main.sound.last_played.count(&"enemy_wake"), 1)

	# Across a 2-AP turn, an AP #1 noise wake and an end-of-turn sight wake share one cue,
	# and a wake on the following turn plays again.
	_clear_enemies(main)
	var swarm := SwarmUnit.new(room.position + Vector2i(3, 2), main.floor_data.grid, main.player)
	swarm.awake = false
	var demon_e := BasicDemon.new(room.position + Vector2i(2, 0), main.floor_data.grid, main.player)
	main.register_enemy(swarm, SwarmView.new(), RewardConfig.Tier.NORMAL)
	main.register_enemy(demon_e, DemonView.new(), RewardConfig.Tier.NORMAL)
	main.sound.clear_history()
	main.noise_bus.emit_noise(room.position + Vector2i(3, 2), 1)
	assert_true(swarm.awake)
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(demon_e.awake)
	assert_eq(main.sound.last_played.count(&"enemy_wake"), 1)

	var demon_f := BasicDemon.new(room.position + Vector2i(3, 0), main.floor_data.grid, main.player)
	main.register_enemy(demon_f, DemonView.new(), RewardConfig.Tier.NORMAL)
	main.sound.clear_history()
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(demon_f.awake)
	assert_eq(main.sound.last_played.count(&"enemy_wake"), 1)

	# Restoring a save with awake enemies plays no enemy_wake cue.
	var live := _spawn_main(42, 1)
	var live_demon := _first_demon(live)
	assert_not_null(live_demon)
	live_demon.awake = true
	var snap := RunSnapshot.capture(live)
	var restored: Node2D = load(MAIN_SCENE).instantiate()
	assert_eq(restored.resume_from(snap), OK)
	viewport.add_child(restored)
	assert_true(restored.sound.last_played.is_empty(), "restoring awake enemies plays no sound")
	restored.free()
	live.free()


func test_hazard_phase_cues_play_once_per_phase_per_turn_and_silent_on_restore() -> void:
	_clear_enemies(main)
	main.hazard_field.clear()
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position
	var off_last := CombatConfig.HAZARD_OFF_TURNS - 1
	var strip_a := ElectricFloor.new([room.position + Vector2i(2, 0)], off_last)
	var strip_b := ElectricFloor.new([room.position + Vector2i(2, 1)], off_last)
	var vent := FireVent.new(room.position + Vector2i(2, 2), off_last)
	var spikes := SpikeTrap.new(room.position + Vector2i(3, 0))
	var acid := AcidPool.new(room.position + Vector2i(3, 1))
	main.add_hazard(strip_a)
	main.add_hazard(strip_b)
	main.add_hazard(vent)
	main.add_hazard(spikes)
	main.add_hazard(acid)

	# All three cycling hazards enter WARN on the same turn -> hazard_warn plays once.
	main.sound.clear_history()
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_eq(strip_a.phase(), Hazard.Phase.WARN)
	assert_eq(strip_b.phase(), Hazard.Phase.WARN)
	assert_eq(vent.phase(), Hazard.Phase.WARN)
	assert_eq(main.sound.last_played, [&"hazard_warn"] as Array[StringName])

	# Advance to ON -> all three enter ON on the same turn -> hazard_on plays once.
	for _i in range(CombatConfig.HAZARD_WARN_TURNS - 1):
		assert_true(main.turns.submit_action(TurnAction.wait()))
	main.sound.clear_history()
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_eq(strip_a.phase(), Hazard.Phase.ON)
	assert_eq(strip_b.phase(), Hazard.Phase.ON)
	assert_eq(vent.phase(), Hazard.Phase.ON)
	assert_eq(main.sound.last_played, [&"hazard_on"] as Array[StringName])

	# Entering OFF coincides with acid expiry. Only the expiry cue plays.
	for _i in range(CombatConfig.HAZARD_ON_TURNS - 1):
		assert_true(main.turns.submit_action(TurnAction.wait()))
	main.sound.clear_history()
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_eq(strip_a.phase(), Hazard.Phase.OFF)
	assert_eq(main.sound.last_played, [&"acid_expire"] as Array[StringName])

	# One hazard entering WARN and another entering ON on the same turn play once each.
	main.hazard_field.clear()
	var warn_bound := ElectricFloor.new([room.position + Vector2i(2, 0)], off_last)
	var on_bound := VacuumBreach.new(
		room.position + Vector2i(2, 2),
		CombatConfig.HAZARD_OFF_TURNS + CombatConfig.HAZARD_WARN_TURNS - 1
	)
	main.add_hazard(warn_bound)
	main.add_hazard(on_bound)
	main.sound.clear_history()
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_eq(main.sound.last_played.count(&"hazard_warn"), 1)
	assert_eq(main.sound.last_played.count(&"hazard_on"), 1)

	# Muted sound blocks enemy_wake, hazard_warn and hazard_on.
	main.sound.muted = true
	main.sound.clear_history()
	main.hazard_field.clear()
	main.add_hazard(ElectricFloor.new([room.position + Vector2i(2, 0)], off_last))
	var muted_demon := BasicDemon.new(room.position + Vector2i(2, 1), main.floor_data.grid, main.player)
	main.register_enemy(muted_demon, DemonView.new(), RewardConfig.Tier.NORMAL)
	assert_true(main.turns.submit_action(TurnAction.wait()))
	assert_true(muted_demon.awake)
	assert_true(main.sound.last_played.is_empty(), "muted wake and hazard phase play nothing")

	# Restoring a floor with cycling hazards plays no phase sounds.
	var floor2 := _spawn_main(42, 2)
	var snap := RunSnapshot.capture(floor2)
	var restored: Node2D = load(MAIN_SCENE).instantiate()
	assert_eq(restored.resume_from(snap), OK)
	viewport.add_child(restored)
	assert_true(restored.sound.last_played.is_empty(), "restoring floor hazards plays no sound")
	restored.free()
	floor2.free()


func test_acid_refresh_and_simultaneous_expiry() -> void:
	_clear_enemies(main)
	main.hazard_field.clear()
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position
	var tiles: Array[Vector2i] = [room.position + Vector2i.RIGHT, room.position + Vector2i.DOWN]
	main.sound.clear_history()
	main._add_acid_pools(tiles)
	assert_eq(main.sound.last_played, [&"acid_place"] as Array[StringName])
	assert_true(main.turns.submit_action(TurnAction.wait()))
	main.sound.clear_history()
	main._add_acid_pools(tiles)
	assert_eq(main.sound.last_played, [&"acid_place"] as Array[StringName])
	assert_eq(main.hazard_field.hazards.size(), 2)
	main.sound.clear_history()
	for i in CombatConfig.ACID_TURNS:
		assert_true(main.turns.submit_action(TurnAction.wait()))
		assert_eq(main.sound.last_played.count(&"acid_expire"), int(i == CombatConfig.ACID_TURNS - 1))
	assert_true(main.hazard_field.hazards.is_empty())
	assert_eq(main.sound.last_played.count(&"sawblade_move"), 0)


func test_blade_steps_and_acid_restore_silently() -> void:
	var floor5 := _spawn_main(1337, 5)
	var tile: Vector2i = floor5.player.cell + Vector2i.RIGHT
	floor5._add_acid_pools([tile] as Array[Vector2i])
	var snap := RunSnapshot.capture(floor5)
	floor5.free()
	main.sound.clear_history()
	assert_eq(RunSnapshot.restore(main, snap), OK)
	assert_true(main.sound.last_played.is_empty())
	for i in 4:
		main.sound.clear_history()
		assert_true(main.turns.submit_action(TurnAction.wait()))
		assert_eq(main.sound.last_played.count(&"sawblade_move"), 1)
		assert_eq(main.sound.last_played.count(&"acid_expire"), int(i == CombatConfig.ACID_TURNS - 1))


func test_charged_shot_release_plays_charge_release_and_not_shot() -> void:
	_clear_enemies(main)
	var room: Rect2i = main.floor_data.rooms[0]
	main.player.cell = room.position
	main.player.facing = Facing.Dir.EAST
	main.floor_data.grid.set_cell(room.position + Vector2i.RIGHT, GridMapData.Cell.FLOOR)
	main.floor_data.grid.cover.erase(room.position + Vector2i.RIGHT)

	# Normal and aimed shots still play `shot` and never `charge_release`.
	main.sound.clear_history()
	assert_true(main.attacks.try_ranged())
	assert_eq(main.sound.last_played, [&"shot"] as Array[StringName])

	assert_true(main.turns.submit_action(TurnAction.wait()))
	main.sound.clear_history()
	assert_true(main.attacks.try_ranged_at(room.position + Vector2i.RIGHT))
	assert_eq(main.sound.last_played, [&"shot"] as Array[StringName])

	# Buy Charged Shot: toggling mode and entering charged aim play nothing;
	# committing plays `charge_release` once when the delayed shot resolves, and not `shot`.
	assert_true(main.turns.submit_action(TurnAction.wait()))
	main.upgrades.apply_purchase([&"true_aim", &"piercing_shot", &"charged_shot"] as Array[StringName])
	main.sound.clear_history()
	for action: StringName in [GameActions.RANGED_MODE, GameActions.RANGED]:
		for pressed: bool in [true, false]:
			var press_ev := InputEventAction.new()
			press_ev.action = action
			press_ev.pressed = pressed
			viewport.push_input(press_ev, true)
		Input.flush_buffered_events()
	assert_true(main._player_input.is_charged_aiming())
	assert_true(main.sound.last_played.is_empty(), "entering charged aim plays nothing")

	assert_true(main._player_input.try_tap_cell(room.position + Vector2i.RIGHT))
	assert_false(main._player_input.ranged_aiming)
	assert_true(main.sound.last_played.is_empty(), "charge_release waits for resolution")
	await wait_for_signal(main.turns.turn_ended, 1.0)
	assert_eq(main.sound.last_played.count(&"charge_release"), 1)
	assert_eq(main.sound.last_played.count(&"shot"), 0)

	# Muted sound blocks `charge_release`.
	main.sound.muted = true
	main.sound.clear_history()
	assert_true(main.attacks.try_charged_shot())
	await wait_for_signal(main.turns.turn_ended, 1.0)
	assert_true(main.sound.last_played.is_empty(), "muted blocks charge_release")

	# Web first-gesture gate blocks `charge_release` until a user press arrives.
	var gated := _spawn_main(42, 1)
	_clear_enemies(gated)
	gated.upgrades.apply_purchase([&"true_aim", &"piercing_shot", &"charged_shot"] as Array[StringName])
	gated.sound.require_gesture_unlock = true
	gated.sound.clear_history()
	assert_true(gated.attacks.try_charged_shot())
	await wait_for_signal(gated.turns.turn_ended, 1.0)
	assert_true(gated.sound.last_played.is_empty(), "gesture gate blocks charge_release before press")

	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	gated.sound._input(tap)
	assert_true(gated.sound.is_unlocked())
	assert_true(gated.attacks.try_charged_shot())
	await wait_for_signal(gated.turns.turn_ended, 1.0)
	assert_eq(gated.sound.last_played.count(&"charge_release"), 1)
	assert_eq(gated.sound.last_played.count(&"shot"), 0)
	gated.free()
