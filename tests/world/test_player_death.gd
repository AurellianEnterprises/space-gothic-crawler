extends GutTest
## Hearts, hits, death and restart in the real main scene.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport
var main: Node2D
var game_over: GameOverScreen


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	main = load(MAIN_SCENE).instantiate()
	viewport.add_child(main)
	game_over = main.get_node("Hud/GameOver")
	await wait_process_frames(2)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _click(control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		viewport.push_input(event, true)


func _kill_player() -> void:
	main.apply_hit_to_player(main.health.half_hearts, main.player.cell + Vector2i.UP)


## Puts awake demons next to the knight on the given sides.
func _surround(offsets: Array[Vector2i]) -> void:
	for i in offsets.size():
		main.enemies[i].cell = main.player.cell + offsets[i]
		main.enemies[i].awake = true


func _hearts() -> Array[TextureRect]:
	var hearts: Array[TextureRect] = []
	for heart: TextureRect in main.get_node("Hud/Hearts/Row").get_children():
		if heart.visible:
			hearts.append(heart)
	return hearts


func _assert_hearts(expected: Array, label: String) -> void:
	var shown := _hearts().map(
		func(heart: TextureRect) -> String: return heart.texture.resource_path
	)
	assert_eq(shown, expected, label)


func test_hearts_follow_health() -> void:
	const F := WorldConfig.HEART_FULL_TEXTURE
	const H := WorldConfig.HEART_HALF_TEXTURE
	const E := WorldConfig.HEART_EMPTY_TEXTURE
	_assert_hearts([F, F, F], "start")
	for expected: Array in [
		[F, F, H], [F, F, E], [F, H, E], [F, E, E], [H, E, E], [E, E, E]
	]:
		main.apply_hit_to_player(1, main.player.cell + Vector2i.UP)
		_assert_hearts(expected, "%d half-hearts" % main.health.half_hearts)


func test_hearts_fit_on_screen_clear_of_the_overlay_and_the_knight() -> void:
	var label: Label = main.get_node("Hud/DebugOverlay").find_child("Label", true, false)
	main.restart()
	await wait_process_frames(2)
	var text := Rect2(label.global_position, label.get_minimum_size())
	for heart in _hearts():
		var rect := heart.get_global_rect()
		assert_eq(rect.size, Vector2.ONE * WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE)
		assert_true(Rect2(Vector2.ZERO, SCREEN).encloses(rect), "on screen: %s" % rect)
		assert_false(rect.intersects(text), "%s is clear of the overlay text %s" % [rect, text])
		assert_lt(rect.end.y, SCREEN.y / 4.0)


func test_a_demon_attack_costs_half_a_heart_and_flashes_the_knight() -> void:
	var knight: KnightView = main.get_node("World/Knight")
	_surround([Vector2i.RIGHT])
	assert_eq(knight.modulate, Color.WHITE)
	_key(KEY_SPACE)
	assert_eq(main.health.half_hearts, 5)
	assert_ne(knight.modulate, Color.WHITE)
	await wait_seconds(0.6)
	assert_eq(knight.modulate, Color.WHITE)


func test_a_hit_on_a_dead_knight_does_not_flash() -> void:
	var knight: KnightView = main.get_node("World/Knight")
	_kill_player()
	await wait_seconds(0.6)
	main.apply_hit_to_player(1, main.player.cell + Vector2i.UP)
	assert_eq(knight.modulate, Color.WHITE)


func test_demons_kill_the_knight_and_the_rest_of_the_turn_is_skipped() -> void:
	_surround([Vector2i.RIGHT, Vector2i.LEFT])
	# Holds cells, not demons: a demon's signal keeps this array alive, so holding
	# the demon here would leak both.
	var attacks: Array[Vector2i] = []
	for enemy in main.enemies:
		if enemy is BasicDemon:
			var demon: BasicDemon = enemy
			demon.attacked_player.connect(
				func(_demon: BasicDemon, _amount: int, cell: Vector2i, _dir: Facing.Dir) -> void:
					attacks.append(cell)
			)
	main.apply_hit_to_player(1, main.player.cell + Vector2i.UP)

	_key(KEY_SPACE)
	_key(KEY_SPACE)
	assert_eq(main.health.half_hearts, 1)
	assert_false(game_over.visible)
	assert_eq(attacks.size(), 4)

	_key(KEY_SPACE)
	assert_eq(main.health.half_hearts, 0)
	assert_true(game_over.visible)
	assert_eq(attacks.size(), 5, "the second demon doesn't act after the killing blow")
	assert_eq(main.turns.get_actors().size(), 0)


func test_input_is_ignored_after_death() -> void:
	_kill_player()
	await wait_process_frames(2)
	var cell: Vector2i = main.player.cell
	var facing: Facing.Dir = main.player.facing
	for key: Key in [KEY_RIGHT, KEY_DOWN, KEY_E, KEY_J, KEY_K, KEY_L, KEY_SPACE]:
		_key(key)
	assert_eq(main.player.cell, cell)
	assert_eq(main.player.facing, facing)
	assert_eq(main.turns.get_turn(), 0)


func test_action_buttons_cannot_be_pressed_after_death() -> void:
	var buttons: ActionButtons = main.get_node("Hud/ActionButtons")
	var melee: TextureButton = buttons.find_child(GameActions.MELEE, true, false)
	watch_signals(melee)
	_click(melee)
	assert_signal_emit_count(melee, "pressed", 1)
	_kill_player()
	await wait_process_frames(2)
	_click(melee)
	assert_signal_emit_count(melee, "pressed", 1)


func test_restart_button_begins_a_new_run() -> void:
	main.floor_index = 4
	var old_seed: int = main.run_seed
	_surround([Vector2i.RIGHT])
	_key(KEY_SPACE)
	_kill_player()
	await wait_process_frames(2)

	_click(game_over.find_child("RestartButton", true, false))
	assert_false(game_over.visible)
	assert_ne(main.run_seed, old_seed)
	assert_eq(RngService.get_run_seed(), main.run_seed)
	assert_eq(main.floor_index, 1)
	assert_eq(main.floor_data.to_ascii(), FloorGenerator.generate(main.run_seed, 1).to_ascii())
	assert_eq(main.player.cell, main.floor_data.start_cell)
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(main.health.half_hearts, main.health.max_half_hearts)
	var full := WorldConfig.HEART_FULL_TEXTURE
	_assert_hearts([full, full, full], "after restart")

	var enemy_count := 2 * CombatConfig.demon_pack_count_for_floor(1) + 1 + int(main.floor_data.currency_room.has_area())
	assert_eq(main.enemies.size(), enemy_count)
	assert_eq(main.turns.get_actors().size(), enemy_count)
	assert_eq(main.get_node("World/Enemies").get_child_count(), enemy_count)

	_key(KEY_RIGHT)
	assert_eq(main.player.cell, main.floor_data.start_cell + Vector2i.RIGHT)
	assert_eq(main.turns.get_turn(), 0)
	assert_eq(main.turns.action_points, 1)


func test_every_restart_changes_the_seed_and_the_knight_can_die_again() -> void:
	for i in 5:
		var old_seed: int = main.run_seed
		_kill_player()
		assert_true(game_over.visible)
		main.restart()
		assert_false(game_over.visible)
		assert_ne(main.run_seed, old_seed)
