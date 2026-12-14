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


func _load_main(floor_index: int) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.floor_index = floor_index
	viewport.add_child(main)
	warden = _wardens()[0]


func _wardens() -> Array:
	return main.enemies.filter(func(enemy: Object) -> bool: return enemy is Miniboss)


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
	main.player.cell = main.floor_data.altar_room.get_center()
	_key(KEY_SPACE)
	assert_true(main.sanctification.is_sanctified(1))
	assert_eq(main.enemies, [warden])
	assert_eq(main.turns.get_actors(), [warden])
	assert_eq(main.attacks.get_targets(), [warden])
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
	assert_eq(main.floor_index, 2)
	assert_false(main.is_miniboss_defeated)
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
