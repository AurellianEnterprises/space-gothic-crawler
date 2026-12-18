extends GutTest
## Scene tests for the "+N" skull popup shown when a treasure chest is opened (#234).

const MAIN_SCENE := "res://scenes/main.tscn"

var viewport: SubViewport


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


## A main whose generated floor has at least one chest, so its save stays valid.
func _main_with_chest() -> Node2D:
	for seed_value in range(1, 60):
		var instance := _spawn_main(seed_value, 1)
		if not instance.chests.is_empty():
			return instance
		instance.free()
	return null


func _popups(scene: Node2D) -> Array[CurrencyPopup]:
	var found: Array[CurrencyPopup] = []
	for child in scene.get_node("World/AttackEffects").get_children():
		if child is CurrencyPopup:
			found.append(child)
	return found


func _open_first_chest(scene: Node2D) -> TreasureChest:
	var chest: TreasureChest = scene.chests[0]
	scene.player.cell = chest.cell
	assert_true(scene._try_open_chest())
	return chest


func test_opening_closed_chest_shows_plus_amount_and_skull_above_it() -> void:
	var main := _main_with_chest()
	assert_not_null(main, "some seed generates a floor-1 chest")
	var before: int = main.currency.total
	assert_eq(_popups(main).size(), 0)
	var chest := _open_first_chest(main)
	var popups := _popups(main)
	assert_eq(popups.size(), 1)
	var popup := popups[0]
	assert_eq(main.currency.total - before, RewardConfig.CHEST_KILL_CURRENCY)
	assert_eq(popup.amount, RewardConfig.CHEST_KILL_CURRENCY)
	assert_eq(popup.get_text(), "+%d" % RewardConfig.CHEST_KILL_CURRENCY)
	assert_eq(popup.get_icon_texture().resource_path, WorldConfig.CURRENCY_ICON_TEXTURE)
	var center := WorldConfig.cell_center(chest.cell)
	assert_almost_eq(popup.position.x, center.x, 0.01)
	assert_lt(popup.position.y, center.y, "popup sits above the chest")
	for control in popup.find_children("*", "Control", true, false):
		assert_eq((control as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_already_open_chest_shows_no_popup() -> void:
	var main := _main_with_chest()
	_open_first_chest(main)
	main.get_node("World/AttackEffects").clear()
	assert_false(main._try_open_chest())
	assert_eq(_popups(main).size(), 0)


func test_loading_save_with_opened_chest_shows_no_popup() -> void:
	var main := _main_with_chest()
	var chest := _open_first_chest(main)
	var snap := RunSnapshot.capture(main)
	var copy := _spawn_main(main.run_seed, 1)
	assert_eq(copy.resume_from(snap), OK)
	assert_true(copy.chests.any(func(c: TreasureChest) -> bool: return c.cell == chest.cell and c.opened))
	assert_eq(_popups(copy).size(), 0)


func test_popup_rises_fades_and_frees_itself() -> void:
	var effects := AttackEffects.new()
	add_child_autofree(effects)
	effects.show_currency_gain(Vector2i(3, 4), 5)
	var popup: CurrencyPopup = effects.get_child(0)
	var start_y := popup.position.y
	assert_eq(popup.get_text(), "+5")
	await wait_seconds(CurrencyPopup.SECONDS * 0.5)
	assert_lt(popup.position.y, start_y, "popup rises")
	assert_lt(popup.modulate.a, 1.0, "popup fades")
	await wait_seconds(CurrencyPopup.SECONDS * 0.5 + 0.2)
	assert_eq(effects.get_child_count(), 0)


func test_popup_cleared_on_floor_change_and_restart() -> void:
	var main := _main_with_chest()
	_open_first_chest(main)
	assert_eq(_popups(main).size(), 1)
	main._descend()
	assert_eq(_popups(main).size(), 0)

	main.chests.append(TreasureChest.new(main.player.cell))
	assert_true(main._try_open_chest())
	assert_eq(_popups(main).size(), 1)
	main.restart()
	assert_eq(_popups(main).size(), 0)
