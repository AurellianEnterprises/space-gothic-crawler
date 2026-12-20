extends GutTest
## Kill currency and HUD counter integration in the real main scene.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport
var main: Node2D
var counter: CurrencyCounter
var counter_number: Label


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)
	main = load(MAIN_SCENE).instantiate()
	viewport.add_child(main)
	await wait_process_frames(2)
	counter = main.get_node("Hud/CurrencyCounter")
	counter_number = main.get_node("Hud/CurrencyCounter/Row/Number")


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _step_onto_elevator() -> void:
	main.player.cell = main.floor_data.elevator_cell + Vector2i.LEFT
	_key(KEY_RIGHT)
	main.get_node("Hud/ElevatorPopup").find_child("ConfirmElevator", true, false).pressed.emit()


func test_hud_starts_at_zero_with_icon_and_clear_of_other_ui() -> void:
	assert_eq(main.currency.total, 0)
	assert_eq(counter_number.text, "0")

	var icon: TextureRect = main.get_node("Hud/CurrencyCounter/Row/Icon")
	assert_eq(icon.texture.resource_path, WorldConfig.CURRENCY_ICON_TEXTURE)
	assert_eq(icon.texture.get_size(), Vector2(WorldConfig.TILE_SIZE, WorldConfig.TILE_SIZE))
	assert_eq(
		icon.get_global_rect().size,
		Vector2.ONE * WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE
	)

	var row: HBoxContainer = main.get_node("Hud/CurrencyCounter/Row")
	var row_rect := row.get_global_rect()
	assert_true(Rect2(Vector2.ZERO, SCREEN).encloses(row_rect), "counter fits on screen")

	var floor_rect: Rect2 = main.get_node("Hud/FloorCounter/Number").get_global_rect()
	assert_false(row_rect.intersects(floor_rect), "clear of floor counter")
	assert_gte(row_rect.position.y, floor_rect.end.y, "placed below floor counter")

	for heart: TextureRect in main.get_node("Hud/Hearts/Row").get_children():
		assert_false(row_rect.intersects(heart.get_global_rect()), "clear of hearts")

	var debug_label: Label = main.get_node("Hud/DebugOverlay").find_child("Label", true, false)
	var debug_rect := Rect2(debug_label.global_position, debug_label.get_minimum_size())
	assert_false(row_rect.intersects(debug_rect), "clear of debug overlay")

	var button_row: Control = main.get_node("Hud/ActionButtons").get_child(0)
	assert_false(row_rect.intersects(button_row.get_global_rect()), "clear of action buttons")

	var tile_px := Vector2.ONE * WorldConfig.TILE_SIZE * WorldConfig.PIXEL_SCALE
	var knight_rect := Rect2(Vector2(SCREEN) * 0.5 - tile_px * 0.5, tile_px)
	assert_false(row_rect.intersects(knight_rect), "clear of knight")


func test_killing_every_enemy_type_with_real_keys_updates_hud() -> void:
	main.free()
	main = load(MAIN_SCENE).instantiate()
	main.floor_index = 3
	viewport.add_child(main)
	await wait_process_frames(2)
	counter_number = main.get_node("Hud/CurrencyCounter/Row/Number")

	var demon: BasicDemon
	var swarm: SwarmUnit
	var ranged: RangedUnit
	for enemy in main.enemies:
		if enemy is BasicDemon and demon == null:
			demon = enemy
		elif enemy is SwarmUnit and swarm == null:
			swarm = enemy
		elif enemy is RangedUnit and ranged == null:
			ranged = enemy
	assert_not_null(demon)
	assert_not_null(swarm)
	assert_not_null(ranged)

	# Keep all other enemies asleep away from the front lane.
	var front := Facing.cell_front(main.player.cell, main.player.facing)
	demon.cell = front
	assert_eq(main.currency.total, 0)
	assert_eq(counter_number.text, "0")

	# Non-lethal ranged shot on demon awards nothing.
	assert_true(main.attacks.try_ranged_at(front))
	assert_true(demon.is_alive())
	assert_eq(main.currency.total, 0)
	assert_eq(counter_number.text, "0")

	# Melee kill on demon awards 1.
	_key(KEY_J)
	assert_false(demon.is_alive())
	assert_eq(main.currency.total, 1)
	assert_eq(counter_number.text, "1")

	# Ranged kill on swarm unit awards 1 (total 2).
	swarm.cell = front
	assert_true(main.attacks.try_ranged_at(front))
	assert_false(swarm.is_alive())
	assert_eq(main.currency.total, 2)
	assert_eq(counter_number.text, "2")

	# Ranged unit has 2 HP: first shot adds nothing, second kills and awards 1 (total 3).
	ranged.cell = front
	assert_true(main.attacks.try_ranged_at(front))
	assert_true(ranged.is_alive())
	assert_eq(main.currency.total, 2)
	assert_eq(counter_number.text, "2")

	assert_true(main.attacks.try_ranged_at(front))
	assert_false(ranged.is_alive())
	assert_eq(main.currency.total, 3)
	assert_eq(counter_number.text, "3")


func test_removing_enemy_without_died_awards_no_currency_in_scene() -> void:
	var target: DamageableEntity = main.enemies[0]
	main.turns.unregister_actor(target)
	main.attacks.remove_target(target)
	main.currency.unwatch(target)
	main.enemies.erase(target)

	assert_eq(main.currency.total, 0)
	assert_eq(counter_number.text, "0")
	target.take_damage(99)
	assert_eq(main.currency.total, 0)
	assert_eq(counter_number.text, "0")


func test_currency_persists_across_elevator_and_resets_on_restart() -> void:
	var demon: BasicDemon = main.enemies[0]
	demon.cell = Facing.cell_front(main.player.cell, main.player.facing)
	_key(KEY_J)
	assert_eq(main.currency.total, 1)
	assert_eq(counter_number.text, "1")

	# Descending to floor 2 preserves total and HUD.
	_step_onto_elevator()
	assert_eq(main.floor_index, 2)
	assert_eq(main.currency.total, 1)
	assert_eq(counter_number.text, "1")

	# Killing an enemy on floor 2 adds on top of floor 1's total.
	var floor_two_enemy: DamageableEntity = main.enemies[0]
	floor_two_enemy.cell = Facing.cell_front(main.player.cell, main.player.facing)
	_key(KEY_J)
	assert_eq(main.currency.total, 2)
	assert_eq(counter_number.text, "2")

	# Restarting resets total and HUD back to zero, and kills count again.
	main.restart()
	assert_eq(main.floor_index, 1)
	assert_eq(main.currency.total, 0)
	assert_eq(counter_number.text, "0")

	var new_demon: BasicDemon = main.enemies[0]
	new_demon.cell = Facing.cell_front(main.player.cell, main.player.facing)
	_key(KEY_J)
	assert_eq(main.currency.total, 1)
	assert_eq(counter_number.text, "1")


func test_same_seed_and_keys_give_the_same_currency_total() -> void:
	var results := []
	for run in 2:
		var sub := SubViewport.new()
		sub.size = SCREEN
		add_child_autofree(sub)
		var scene: Node2D = load(MAIN_SCENE).instantiate()
		scene.run_seed = 42
		scene.floor_index = 3
		sub.add_child(scene)
		await wait_process_frames(2)

		var front := Facing.cell_front(scene.player.cell, scene.player.facing)
		scene.enemies[0].cell = front
		var ranged: RangedUnit = scene.enemies.filter(func(e: Object) -> bool: return e is RangedUnit)[0]
		ranged.cell = front + Vector2i.UP
		for pressed: bool in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = KEY_J
			event.pressed = pressed
			sub.push_input(event)
		assert_true(scene.attacks.try_ranged_at(ranged.cell))
		assert_true(scene.attacks.try_ranged_at(ranged.cell))

		var label: Label = scene.get_node("Hud/CurrencyCounter/Row/Number")
		results.append([scene.currency.total, label.text, scene.turns.get_turn()])
		sub.free()

	assert_eq(results[0], [2, "2", 3])
	assert_eq(results[0], results[1])
