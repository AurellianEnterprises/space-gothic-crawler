extends GutTest
## The Warden in the real main scene, driven with key events.

var viewport: SubViewport
var main: Node2D
var warden: Miniboss


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)
	_load_main(1)


func _load_main(floor_index: int, spawn_warden: bool = true) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.floor_index = floor_index
	viewport.add_child(main)
	warden = _spawn_miniboss(MinibossEncounter.Kind.WARDEN) if spawn_warden else null


func _spawn_miniboss(kind: MinibossEncounter.Kind) -> Miniboss:
	var enc: MinibossEncounter = main.get_miniboss_encounter(kind)
	if enc == null:
		return null
	if enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(enc, false)
	return enc.enemy


func _wardens() -> Array:
	return main.enemies.filter(func(enemy: Object) -> bool: return enemy is Miniboss and not enemy.guards_currency)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _kill_normal_enemies() -> void:
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy != warden:
			enemy.take_damage(99)


## Puts the knight directly south of the Warden, facing it, with the Warden facing south.
func _face_off() -> void:
	var room: Rect2i = main.floor_data.upgrade_table_room
	warden.cell = room.position
	main.player.cell = warden.cell + Vector2i.DOWN
	main.player.facing = Facing.Dir.NORTH


func test_every_floor_has_one_drawn_warden_in_its_table_room() -> void:
	for floor_index in range(CombatConfig.MINIBOSS_FIRST_FLOOR, main.LAST_FLOOR + 1):
		_load_main(floor_index)
		assert_eq(_wardens().size(), 1)
		var room: Rect2i = main.floor_data.upgrade_table_room
		assert_true(room.has_point(warden.cell))
		assert_ne(warden.cell, room.get_center())
		assert_false(main.is_miniboss_defeated)
		var view: MinibossView = main.get_node("World/Enemies").get_child(main.enemies.find(warden))
		assert_eq(view.position, WorldConfig.cell_center(warden.cell))
		assert_eq(view.texture.get_size(), Vector2.ONE * WorldConfig.TILE_SIZE)


func test_keys_fight_shove_dodge_and_kill_the_warden_for_five() -> void:
	_kill_normal_enemies()
	var paid: int = main.currency.total
	watch_signals(main)
	_face_off()
	_key(KEY_SPACE)
	assert_eq(main.telegraph_board.active_cells().size(), 3)
	assert_eq(main.health.half_hearts, 6)
	var turn: int = main.turns.get_turn()
	_key(KEY_L)
	assert_eq(main.turns.get_turn(), turn, "a shove against it fails for free")
	_key(KEY_J)
	assert_eq(main.health.half_hearts, 4, "the slam costs a whole heart")
	_key(KEY_J)
	assert_eq(main.telegraph_board.active_cells().size(), 3)
	assert_signal_not_emitted(main, "miniboss_defeated")
	_key(KEY_J)
	assert_false(warden.is_alive())
	assert_true(main.telegraph_board.active_cells().is_empty())
	assert_eq(main.health.half_hearts, 4, "its last warning never lands")
	assert_eq(main.currency.total, paid + 5)
	assert_true(main.is_miniboss_defeated)
	assert_signal_emit_count(main, "miniboss_defeated", 1)
	warden.take_damage(99)
	assert_eq(main.currency.total, paid + 5, "pays once")
	assert_eq(main.enemies.size(), 0)


func test_sanctifying_leaves_the_warden_and_killing_it_later_still_pays() -> void:
	var survivors: Array = main.enemies.filter(func(e: Object) -> bool: return e is Miniboss)
	main.player.cell = main.floor_data.altar_room.get_center()
	_key(KEY_SPACE)
	assert_true(main.sanctification.is_sanctified(1))
	assert_eq(main.enemies, survivors)
	assert_eq(main.turns.get_actors(), survivors)
	assert_eq(main.attacks.get_targets(), survivors)
	assert_true(main.enemies.has(warden))
	assert_eq(main.currency.total, 0)
	assert_false(main.is_miniboss_defeated)
	_face_off()
	for i in 3:
		_key(KEY_J)
	assert_false(warden.is_alive())
	assert_eq(main.currency.total, 5)


func test_caged_demon_is_fearful_when_only_the_warden_is_left() -> void:
	assert_eq(main.demonstration.state, DemonstrationDemon.State.MENACING)
	_kill_normal_enemies()
	assert_eq(main.enemies, [warden])
	assert_eq(main.demonstration.state, DemonstrationDemon.State.FEARFUL)


func test_the_next_floor_has_a_new_undefeated_warden() -> void:
	warden.take_damage(99)
	assert_true(main.is_miniboss_defeated)
	main.player.cell = main.floor_data.elevator_cell + Vector2i.LEFT
	_key(KEY_RIGHT)
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()
	assert_eq(main.floor_index, 2)
	assert_false(main.is_miniboss_defeated)
	assert_not_null(_spawn_miniboss(MinibossEncounter.Kind.WARDEN))
	assert_eq(_wardens().size(), 1)
	_wardens()[0].take_damage(99)
	main.restart()
	assert_false(main.is_miniboss_defeated)


func test_same_seed_and_keys_give_the_same_fight() -> void:
	var results := []
	for run in 2:
		_load_main(1)
		_kill_normal_enemies()
		_face_off()
		var trace := []
		for key: Key in [KEY_J, KEY_RIGHT, KEY_SPACE, KEY_LEFT, KEY_J, KEY_DOWN, KEY_SPACE]:
			_key(key)
			trace.append([
				main.player.cell, main.health.half_hearts, warden.cell, warden.facing, warden.hp,
				main.telegraph_board.active_cells()
			])
		results.append(trace)
	assert_eq(results[0], results[1])


func _currency_guard() -> Miniboss:
	for enemy in main.enemies:
		if enemy is Miniboss and enemy.guards_currency:
			return enemy
	return null


func test_currency_room_is_optional_repeatable_and_marked() -> void:
	_load_main(10)
	var data: FloorData = main.floor_data
	var room := data.currency_room
	assert_true(room.has_area())
	assert_false(room.has_point(data.start_cell))
	assert_false(room.has_point(data.elevator_cell))
	assert_ne(room, data.altar_room)
	assert_ne(room, data.upgrade_table_room)
	var marker: Sprite2D = main.get_node("World/FloorView/CurrencyDoor")
	assert_true(marker.is_visible_in_tree())
	assert_eq(marker.texture, load(WorldConfig.CURRENCY_ICON_TEXTURE))
	assert_eq(marker.position, WorldConfig.cell_center(data.currency_door))
	assert_true(data.grid.get_cell(data.currency_door) in [GridMapData.Cell.DOOR_OPEN, GridMapData.Cell.DOOR_CLOSED])
	data.grid.set_cell(data.currency_door, GridMapData.Cell.DOOR_CLOSED)
	assert_true(DoorBreaking.try_break(data.grid, data.currency_door))
	assert_true(marker.visible)
	var guard := _spawn_miniboss(MinibossEncounter.Kind.CURRENCY)
	assert_not_null(guard)
	assert_true(room.has_point(guard.cell))
	var tile := guard.cell
	_load_main(10)
	assert_eq(main.floor_data.currency_room, room)
	assert_eq(main.floor_data.currency_door, data.currency_door)
	assert_eq(_spawn_miniboss(MinibossEncounter.Kind.CURRENCY).cell, tile)
	var absent_seed := -1
	for s in range(1, 50):
		if not FloorGenerator.generate(s, 1).currency_room.has_area():
			absent_seed = s
			break
	assert_ne(absent_seed, -1, "some floors must omit the optional currency room")
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.run_seed = absent_seed
	main.floor_index = 1
	viewport.add_child(main)
	warden = _spawn_miniboss(MinibossEncounter.Kind.WARDEN)
	assert_null(_currency_guard())
	assert_false(main.get_node("World/FloorView/CurrencyDoor").visible)


func test_currency_guard_save_reward_and_warden_are_independent() -> void:
	_load_main(10)
	_spawn_miniboss(MinibossEncounter.Kind.CURRENCY).take_damage(1)
	var live := RunSnapshot.capture(main)
	_load_main(1)
	assert_eq(RunSnapshot.restore(main, JSON.parse_string(JSON.stringify(live))), OK)
	var guard := _currency_guard()
	assert_eq(guard.hp, CombatConfig.MINIBOSS_HP - 1)
	assert_true(main.get_node("World/FloorView/CurrencyDoor").visible)
	assert_false(main.currency_reward_granted)
	guard.take_damage(99)
	guard.take_damage(99)
	assert_eq(main.currency.total, RewardConfig.MINIBOSS_KILL_CURRENCY + 5)
	assert_true(main.currency_reward_granted)
	assert_false(main.is_miniboss_defeated)
	assert_eq(main.upgrade_table.state, UpgradeTable.State.LOCKED)
	assert_true(main.currency.spend(5))
	var paid := RunSnapshot.capture(main)
	_load_main(1)
	assert_eq(RunSnapshot.restore(main, paid), OK)
	assert_null(_currency_guard())
	assert_false(main.get_node("World/FloorView/CurrencyDoor").visible)
	assert_true(main.currency_reward_granted)
	assert_eq(main.currency.total, RewardConfig.MINIBOSS_KILL_CURRENCY)
	assert_eq(_wardens().size(), 1)
	_wardens()[0].take_damage(99)
	assert_eq(main.currency.total, 2 * RewardConfig.MINIBOSS_KILL_CURRENCY)
	assert_ne(main.upgrade_table.state, UpgradeTable.State.LOCKED)
	live.currency_reward_granted = true
	assert_eq(RunSnapshot.restore(main, live), ERR_INVALID_DATA)
