extends GutTest
## Planting the cross at the altar in the real main scene, driven with key events.

const MAIN_SCENE := "res://scenes/main.tscn"

var viewport: SubViewport
var main: Node2D
var altar_view: AltarView
var altar: Vector2i
var actions: Array[TurnAction.Type]


## Floor 3 is the first with demons, a swarm and a ranged unit.
func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	_load_main(3)


func _load_main(floor_index: int) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load(MAIN_SCENE).instantiate()
	main.floor_index = floor_index
	viewport.add_child(main)
	altar_view = main.get_node("World/Altar")
	altar = main.floor_data.altar_room.get_center()
	actions = []
	main.turns.player_acted.connect(
		func(action: TurnAction) -> void: actions.append(action.type)
	)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _place_knight(cell: Vector2i, facing: Facing.Dir) -> void:
	main.player.cell = cell
	main.player.facing = facing


## Sends every enemy to a far corner of the start room, asleep.
func _move_enemies_away() -> void:
	for enemy: DamageableEntity in main.enemies:
		enemy.cell = main.floor_data.rooms[0].position


func _dust_puffs() -> Array[Node]:
	return main.get_node("World/AttackEffects").get_children().filter(
		func(node: Node) -> bool: return node is DustEffect
	)


func test_every_floor_shows_a_bare_altar_in_the_altar_room() -> void:
	for floor_index in range(1, main.LAST_FLOOR + 1):
		_load_main(floor_index)
		var expected: Vector2i = FloorGenerator.generate(
			main.run_seed, floor_index
		).altar_room.get_center()
		assert_eq(altar_view.position, WorldConfig.cell_center(expected))
		assert_eq(altar_view.texture.resource_path, WorldConfig.ALTAR_TEXTURE)
		assert_true(altar_view.is_visible_in_tree())
		assert_true(main.floor_data.grid.is_walkable(expected))


func test_art_matches_the_tile_size() -> void:
	for path: String in [
		WorldConfig.ALTAR_TEXTURE, WorldConfig.ALTAR_SANCTIFIED_TEXTURE, WorldConfig.DUST_TEXTURE
	]:
		assert_eq((load(path) as Texture2D).get_size(), Vector2.ONE * WorldConfig.TILE_SIZE, path)


func test_planting_dusts_every_normal_enemy_without_kills_or_currency() -> void:
	var warden_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if warden_enc != null and warden_enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(warden_enc, false)
	var dusted: Array[DamageableEntity] = []
	var survivors: Array[DamageableEntity] = []
	for enemy: DamageableEntity in main.enemies:
		if enemy is Miniboss:
			survivors.append(enemy)
		else:
			dusted.append(enemy)
	assert_gt(survivors.size(), 0)
	assert_true(dusted.any(func(enemy: Object) -> bool: return enemy is BasicDemon))
	assert_true(dusted.any(func(enemy: Object) -> bool: return enemy is SwarmUnit))
	assert_true(dusted.any(func(enemy: Object) -> bool: return enemy is RangedUnit))
	for enemy in dusted:
		watch_signals(enemy)
	_place_knight(altar, Facing.Dir.NORTH)

	_key(KEY_SPACE)

	assert_eq(main.enemies, survivors)
	assert_eq(main.turns.get_actors(), survivors)
	assert_eq(main.attacks.get_targets(), survivors)
	assert_eq(main.get_node("World/Enemies").get_child_count(), survivors.size())
	var puffs := _dust_puffs()
	assert_eq(puffs.size(), dusted.size() + 1)
	assert_eq(puffs.back().position, WorldConfig.cell_center(main.demonstration.cell))
	for i in dusted.size():
		assert_signal_not_emitted(dusted[i], "died")
		assert_eq((puffs[i] as DustEffect).position, WorldConfig.cell_center(dusted[i].cell))
		# Even a later hit on a dusted enemy must not pay.
		dusted[i].take_damage(99)
	assert_eq(main.currency.total, 0)

	await wait_seconds(0.8)
	assert_eq(_dust_puffs().size(), 0, "dust fades away")


func test_planting_is_free_marks_the_floor_and_lights_the_altar() -> void:
	main.apply_hit_to_player(5, altar)
	_place_knight(altar, Facing.Dir.NORTH)
	main.enemies[0].cell = altar + Vector2i.LEFT
	main.enemies[0].awake = true

	_key(KEY_SPACE)

	assert_eq(actions, [TurnAction.Type.INTERACT])
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(main.health.half_hearts, 5, "healed 2 hearts and the demon next to it didn't hit")
	assert_true(main.sanctification.is_sanctified(3))
	assert_eq(altar_view.texture.resource_path, WorldConfig.ALTAR_SANCTIFIED_TEXTURE)


func test_healing_stops_at_max_and_updates_the_hearts() -> void:
	main.apply_hit_to_player(1, altar)
	_place_knight(altar, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	assert_eq(main.health.half_hearts, main.health.max_half_hearts)
	for heart: TextureRect in main.get_node("Hud/Hearts/Row").get_children():
		if heart.visible:
			assert_eq(heart.texture.resource_path, WorldConfig.HEART_FULL_TEXTURE)


func test_walking_up_to_the_altar_and_facing_it_is_enough() -> void:
	_move_enemies_away()
	main.enemies[0].cell = altar
	_place_knight(altar + Vector2i.DOWN, Facing.Dir.EAST)
	_key(KEY_Q) # Turn north, toward the altar.
	_key(KEY_SPACE)
	assert_eq(actions, [TurnAction.Type.TURN, TurnAction.Type.INTERACT])
	assert_true(main.sanctification.is_sanctified(3))
	_key(KEY_UP)
	assert_eq(main.player.cell, altar, "the dusted demon no longer blocks the altar")


func test_adjacent_but_not_facing_and_far_away_still_wait() -> void:
	_move_enemies_away()
	_place_knight(altar + Vector2i.DOWN, Facing.Dir.SOUTH)
	_key(KEY_SPACE)
	_place_knight(main.floor_data.elevator_cell, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	assert_eq(actions, [TurnAction.Type.WAIT, TurnAction.Type.WAIT])
	assert_eq(main.turns.get_turn(), 2)
	assert_false(main.sanctification.is_sanctified(3))
	assert_gt(main.enemies.size(), 0)


func test_planting_again_waits_and_does_not_heal_again() -> void:
	_place_knight(altar, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	main.apply_hit_to_player(2, altar)
	_key(KEY_SPACE)
	assert_eq(actions, [TurnAction.Type.INTERACT, TurnAction.Type.WAIT])
	assert_eq(main.turns.get_turn(), 1)
	assert_eq(main.health.half_hearts, 4)
	assert_eq(main.sanctification.sanctified_count(), 1)


func test_planting_cancels_a_ranged_warning() -> void:
	_move_enemies_away()
	var unit: RangedUnit = main.enemies.filter(func(e: Object) -> bool: return e is RangedUnit)[0]
	unit.cell = altar + Vector2i.UP
	_place_knight(altar, Facing.Dir.SOUTH)
	_key(KEY_J) # Swing away from the unit to spend a turn so the unit starts its warning.
	assert_true(main.telegraph_board.active_cells().has(altar))
	var half_hearts: int = main.health.half_hearts

	_key(KEY_SPACE)
	assert_true(main.telegraph_board.active_cells().is_empty())
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), 2)
	assert_eq(main.health.half_hearts, half_hearts, "the warned shot never lands")


func test_caged_demon_fears_last_kill_then_dusts_without_reward() -> void:
	var demo: DemonstrationDemon = main.demonstration
	var view: DemonstrationDemonView = main.get_node("World/DemonstrationDemon")
	assert_true(view.visible)
	assert_eq(view.texture, DemonstrationDemonView.MENACING)
	assert_false(demo.has_method("take_damage"))
	for collection in [main.turns.get_actors(), main.attacks.get_targets(), main.enemies]:
		for member in collection:
			assert_ne(member, demo)
	var normal: Array = main.enemies.filter(func(enemy: Object) -> bool: return not (enemy is Miniboss))
	for enemy in normal:
		assert_eq(demo.state, DemonstrationDemon.State.MENACING)
		enemy.take_damage(99)
	assert_eq(demo.state, DemonstrationDemon.State.FEARFUL)
	assert_eq(view.texture, DemonstrationDemonView.FEARFUL)
	_place_knight(altar, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	assert_eq(demo.state, DemonstrationDemon.State.DUST)
	assert_false(view.visible)
	assert_true(main.floor_data.grid.is_walkable(demo.cell))
	assert_eq(_dust_puffs().size(), 1)
	assert_eq(main.currency.total, normal.size() *RewardConfig.NORMAL_KILL_CURRENCY)
	main.restart()
	assert_ne(main.demonstration, demo)
	assert_true(view.visible)


func test_sanctified_floors_survive_the_elevator_and_reset_on_restart() -> void:
	_place_knight(altar, Facing.Dir.NORTH)
	_key(KEY_SPACE)
	_place_knight(main.floor_data.elevator_cell + Vector2i.LEFT, Facing.Dir.EAST)
	_key(KEY_RIGHT)
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(main.floor_index, 4)
	assert_eq(main.demonstration.state, DemonstrationDemon.State.MENACING)
	assert_true(main.get_node("World/DemonstrationDemon").visible)
	assert_true(main.sanctification.is_sanctified(3))
	assert_false(main.sanctification.is_sanctified(4))
	assert_eq(altar_view.texture.resource_path, WorldConfig.ALTAR_TEXTURE)
	assert_eq(_dust_puffs().size(), 0, "dust doesn't follow the knight down")
	assert_gt(main.enemies.size(), 0)

	_place_knight(main.floor_data.altar_room.get_center(), Facing.Dir.NORTH)
	_key(KEY_SPACE)
	assert_eq(main.sanctification.sanctified_count(), 2)

	main.restart()
	assert_eq(main.sanctification.sanctified_count(), 0)
	assert_eq(altar_view.texture.resource_path, WorldConfig.ALTAR_TEXTURE)


func test_same_seed_and_keys_give_the_same_result() -> void:
	var results := []
	for run in 2:
		_load_main(3)
		_place_knight(altar + Vector2i.DOWN, Facing.Dir.WEST)
		# Attack, turn to face the altar, plant, then wait. Enemies share this room on
		# this floor, so a longer fight would kill the knight first.
		for key: Key in [KEY_J, KEY_E, KEY_SPACE, KEY_SPACE]:
			_key(key)
		results.append([
			main.player.cell,
			main.turns.get_turn(),
			main.health.half_hearts,
			main.currency.total,
			main.enemies.size(),
			main.sanctification.sanctified_count(),
			actions.duplicate(),
		])
	assert_eq(results[0], results[1])
	assert_eq(results[0][5], 1, "the keys do plant the cross")
	assert_gt(results[0][2], 0, "the knight is still alive")
