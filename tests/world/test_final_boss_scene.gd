extends GutTest
## The final boss in the real main scene, driven with key events.

var viewport: SubViewport
var main: Node2D


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _load_main(floor_index: int) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.floor_index = floor_index
	viewport.add_child(main)


func _bosses() -> Array:
	return main.enemies.filter(func(enemy: Object) -> bool: return enemy is FinalBoss)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func test_only_the_last_floor_has_one_drawn_boss_in_the_beacon_room() -> void:
	for floor_index in [1, 9]:
		_load_main(floor_index)
		assert_eq(_bosses().size(), 0, "floor %d" % floor_index)
		assert_false(main.is_boss_defeated)
	_load_main(CombatConfig.BOSS_FLOOR)
	assert_eq(_bosses().size(), 1)
	var boss: FinalBoss = _bosses()[0]
	var room := BossSpawner.beacon_room(main.floor_data)
	assert_true(room.has_point(boss.cell))
	assert_ne(boss.cell, main.floor_data.elevator_cell)
	assert_false(main.is_boss_defeated)
	var view: BossView = main.get_node("World/Enemies").get_child(main.enemies.find(boss))
	assert_eq(view.position, WorldConfig.cell_center(boss.cell))
	assert_eq(view.texture.get_size(), Vector2.ONE * WorldConfig.TILE_SIZE)


func test_keys_fight_dodge_and_kill_the_boss_for_ten() -> void:
	_load_main(CombatConfig.BOSS_FLOOR)
	var boss: FinalBoss = _bosses()[0]
	for enemy: DamageableEntity in main.enemies.duplicate():
		if enemy != boss:
			enemy.take_damage(99)
	var paid: int = main.currency.total
	watch_signals(main)
	var room := BossSpawner.beacon_room(main.floor_data)
	boss.cell = room.position
	boss.facing = Facing.Dir.SOUTH
	main.player.cell = boss.cell + Vector2i.DOWN
	main.player.facing = Facing.Dir.NORTH
	_key(KEY_SPACE)
	assert_true(main._offer_popup.visible)
	assert_true(main.turns.paused)
	assert_false(boss.awake)
	var paused_turn: int = main.turns.get_turn()
	_key(KEY_SPACE)
	assert_eq(main.turns.get_turn(), paused_turn)
	main._offer_popup._cancel()
	assert_true(main.offer_resolved)
	assert_false(main.offer_accepted)
	assert_true(boss.awake)
	assert_false(main.turns.paused)
	assert_eq(main.telegraph_board.active_cells().size(), 3)
	var turn: int = main.turns.get_turn()
	_key(KEY_L)
	assert_eq(main.turns.get_turn(), turn, "a shove against it fails for free")
	_key(KEY_J)
	assert_eq(main.health.half_hearts, 4, "the slam costs a whole heart")
	assert_eq(boss.hp, CombatConfig.BOSS_HP - CombatConfig.MELEE_DAMAGE)
	# Skip ahead to the last hit so the knight survives without dodging.
	boss.take_damage(boss.hp - CombatConfig.MELEE_DAMAGE)
	_key(KEY_SPACE)
	assert_eq(main.telegraph_board.active_cells().size(), 3)
	assert_true(boss.is_alive())
	assert_signal_not_emitted(main, "boss_defeated")
	var hearts: int = main.health.half_hearts
	_key(KEY_J)
	assert_false(boss.is_alive())
	assert_true(main.telegraph_board.active_cells().is_empty())
	assert_eq(main.health.half_hearts, hearts, "its last warning never lands")
	assert_eq(main.currency.total, paid + 10)
	assert_true(main.is_boss_defeated)
	assert_signal_emit_count(main, "boss_defeated", 1)
	boss.take_damage(99)
	assert_eq(main.currency.total, paid + 10, "pays once")
	assert_eq(_bosses().size(), 0)


func test_rejection_is_deterministic_and_legacy_fights_stay_awake() -> void:
	var first := {}
	for attempt in range(2):
		_load_main(CombatConfig.BOSS_FLOOR)
		main.player.cell = main.floor_data.elevator_cell
		_key(KEY_SPACE)
		main._offer_popup._cancel()
		var boss: FinalBoss = _bosses()[0]
		assert_true(boss.awake)
		if attempt == 0:
			first = boss.to_dict()
		else:
			assert_eq(boss.to_dict(), first)
	var rejected := RunSnapshot.capture(main)
	for legacy in [false, true]:
		if legacy:
			rejected.erase("offer_resolved")
			rejected.erase("offer_accepted")
			rejected.erase("sealed_doors")
		_load_main(CombatConfig.BOSS_FLOOR)
		assert_eq(main.resume_from(rejected), OK)
		assert_eq(main.offer_resolved, not legacy)
		assert_false(main.offer_accepted)
		_key(KEY_SPACE)
		assert_false(main._offer_popup.visible)
		assert_true(_bosses()[0].awake)


func test_surrender_survives_pending_and_accepted_saves() -> void:
	_load_main(CombatConfig.BOSS_FLOOR)
	main.player.cell = main.floor_data.elevator_cell
	_key(KEY_SPACE)
	assert_true(main._offer_popup.visible)
	var pending := RunSnapshot.capture(main)
	_load_main(CombatConfig.BOSS_FLOOR)
	assert_eq(main.resume_from(pending), OK)
	assert_true(main.turns.paused)
	main._offer_popup._confirm()
	assert_true(main.offer_accepted)
	assert_true(main.offer_resolved)
	assert_false(main.turns.paused)
	var accepted := RunSnapshot.capture(main)
	_load_main(CombatConfig.BOSS_FLOOR)
	assert_eq(main.resume_from(JSON.parse_string(JSON.stringify(accepted))), OK)
	var boss: FinalBoss = _bosses()[0]
	var start := boss.cell
	for turn in range(3):
		boss.take_turn(turn)
	assert_eq(boss.cell, start)
	assert_false(boss.attack.is_active())
	assert_false(main._offer_popup.visible)
	assert_true(main._try_light_beacon())
	assert_true(main.is_run_won)
	assert_true(boss.is_alive())
	assert_false(main.is_boss_defeated)
	main.restart()
	assert_false(main.offer_resolved)
	assert_false(main.offer_accepted)


func test_sanctifying_leaves_the_boss() -> void:
	_load_main(CombatConfig.BOSS_FLOOR)
	var boss: FinalBoss = _bosses()[0]
	main.player.cell = main.floor_data.altar_room.get_center()
	_key(KEY_SPACE)
	assert_true(main.sanctification.is_sanctified(CombatConfig.BOSS_FLOOR))
	assert_true(main.enemies.has(boss))
	assert_true(main.turns.get_actors().has(boss))
	assert_true(main.attacks.get_targets().has(boss))
	assert_false(main.is_boss_defeated)


func test_restart_clears_boss_defeated() -> void:
	_load_main(CombatConfig.BOSS_FLOOR)
	_bosses()[0].take_damage(99)
	assert_true(main.is_boss_defeated)
	main.restart()
	assert_false(main.is_boss_defeated)
