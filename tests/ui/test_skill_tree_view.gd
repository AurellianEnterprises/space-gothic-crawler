extends GutTest
## SkillTreeView layout, visual states, read-only reuse, and UpgradeScreen tree toggle clicks.

const MAIN_SCENE := "res://scenes/main.tscn"
const SCREEN := Vector2i(1080, 1920)

var viewport: SubViewport


func before_each() -> void:
	SkillLayout.reset()
	viewport = SubViewport.new()
	viewport.size = SCREEN
	add_child_autofree(viewport)


func _click(control: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		viewport.push_input(event, true)


func _key(physical_keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical_keycode
		event.pressed = pressed
		viewport.push_input(event)


func _mount_standalone_tree() -> SkillTreeView:
	var root := Control.new()
	root.size = Vector2(SCREEN)
	viewport.add_child(root)
	var tree := SkillTreeView.new()
	tree.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(tree)
	return tree


func _edge_for(tree: SkillTreeView, from_id: StringName, to_id: StringName) -> Dictionary:
	for edge in tree.get_edges():
		if edge["from"] == from_id and edge["to"] == to_id:
			return edge
	return {}


func _pips_of(tree: SkillTreeView, id: StringName) -> Array[ColorRect]:
	var btn := tree.get_node_control(id)
	var pips_box: Control = btn.find_child("Pips", true, false)
	var result: Array[ColorRect] = []
	for child in pips_box.get_children():
		result.append(child as ColorRect)
	return result


func _border_color(button: Button) -> Color:
	var box := button.get_theme_stylebox(&"normal") as StyleBoxFlat
	return box.border_color


func _content_alpha(button: Button) -> float:
	var content: Control = button.find_child("Content", true, false)
	return content.modulate.a


func test_toggle_button_art_matches_tile_size() -> void:
	for path: String in [WorldConfig.BUTTON_TREE_TEXTURE, WorldConfig.BUTTON_LIST_TEXTURE]:
		assert_eq((load(path) as Texture2D).get_size(), Vector2.ONE * WorldConfig.TILE_SIZE, path)


func after_each() -> void:
	SkillLayout.reset()


func test_shuffled_layouts_draw_each_prerequisite_directly_above_its_pick() -> void:
	for run_seed in range(1, 13):
		var rng := RandomNumberGenerator.new()
		rng.seed = run_seed
		SkillLayout.apply(SkillLayout.shuffled(rng))
		var tree := _mount_standalone_tree()
		tree.show_owned({})
		await wait_process_frames(2)
		assert_eq(tree.get_edges().size(), 8)
		for edge in tree.get_edges():
			var top_rect := tree.get_node_control(edge["from"]).get_global_rect()
			var bot_rect := tree.get_node_control(edge["to"]).get_global_rect()
			assert_lt(top_rect.end.y, bot_rect.position.y, "%s above %s" % [edge["from"], edge["to"]])
			assert_almost_eq(top_rect.get_center().x, bot_rect.get_center().x, 1.0)
		tree.get_parent().free()


func test_tree_draws_three_branches_positions_edges_and_fits_portrait_width() -> void:
	var tree := _mount_standalone_tree()
	tree.show_owned({})
	await wait_process_frames(2)

	var blade := tree.get_branch_control(UpgradeDef.Branch.BLADE)
	var gun := tree.get_branch_control(UpgradeDef.Branch.GUN)
	var spirit := tree.get_branch_control(UpgradeDef.Branch.SPIRIT)
	assert_not_null(blade)
	assert_not_null(gun)
	assert_not_null(spirit)
	assert_lt(blade.get_global_rect().end.x, gun.get_global_rect().position.x)
	assert_lt(gun.get_global_rect().end.x, spirit.get_global_rect().position.x)

	# All picks fit inside 1080x1920 with touch targets >= InputConfig.BUTTON_SIZE wide and no overlap.
	var screen_rect := Rect2(Vector2.ZERO, SCREEN)
	var rects: Array[Rect2] = []
	for id: StringName in UpgradeConfig.definitions:
		var btn := tree.get_node_control(id)
		assert_not_null(btn, id)
		var rect := btn.get_global_rect()
		assert_gte(rect.size.x, float(InputConfig.BUTTON_SIZE), "%s width" % String(id))
		assert_gte(rect.size.y, float(InputConfig.BUTTON_SIZE), "%s height" % String(id))
		assert_true(screen_rect.encloses(rect), "%s fits on screen: %s" % [String(id), rect])
		for other in rects:
			assert_false(rect.intersects(other), "%s overlaps another node" % String(id))
		rects.append(rect)

	# Row 0 sits above row 1; Spirit columns 2 and 3 sit left to right.
	for pair: Array in [
		[&"keen_edge", &"wide_sweep"],
		[&"wide_sweep", &"lunge"],
		[&"true_aim", &"piercing_shot"],
		[&"piercing_shot", &"charged_shot"],
		[&"charged_shot", &"mobile_charge"],
		[&"extra_heart", &"steadfast"],
		[&"quick_shove", &"dash"],
		[&"dash", &"freeze"],
	]:
		var top_rect := tree.get_node_control(pair[0]).get_global_rect()
		var bot_rect := tree.get_node_control(pair[1]).get_global_rect()
		assert_lt(top_rect.end.y, bot_rect.position.y)
		assert_almost_eq(top_rect.get_center().x, bot_rect.get_center().x, 1.0)
	assert_lt(
		tree.get_node_control(&"extra_heart").get_global_rect().end.x,
		tree.get_node_control(&"quick_shove").get_global_rect().position.x
	)

	# Eight prerequisite edges exist, all dimmed when nothing is owned.
	assert_eq(tree.get_edges().size(), 8)
	for edge in tree.get_edges():
		assert_true(edge["dimmed"], "%s -> %s" % [edge["from"], edge["to"]])


func test_node_states_pips_and_edges_across_owned_sets() -> void:
	var tree := _mount_standalone_tree()

	# 1. Fresh run: tier 1 reachable, tier 2 locked and dimmed.
	tree.show_owned({})
	await wait_process_frames(2)
	for id: StringName in [&"keen_edge", &"true_aim", &"extra_heart", &"quick_shove", &"run_and_gun"]:
		assert_eq(tree.get_node_state(id), SkillTreeView.NodeState.REACHABLE, id)
		assert_true(tree.is_node_reachable(id), id)
		assert_eq(_content_alpha(tree.get_node_control(id)), 1.0, id)
	for id: StringName in [&"wide_sweep", &"lunge", &"piercing_shot", &"steadfast", &"dash", &"freeze"]:
		assert_eq(tree.get_node_state(id), SkillTreeView.NodeState.LOCKED, id)
		assert_false(tree.is_node_reachable(id), id)
		assert_lt(_content_alpha(tree.get_node_control(id)), 0.5, id)
	assert_ne(
		_border_color(tree.get_node_control(&"keen_edge")),
		_border_color(tree.get_node_control(&"wide_sweep"))
	)

	# 2. Partial tier 1 owned: owned + still reachable; its dependant unlocks with a bright edge.
	tree.show_owned({&"keen_edge": 1, &"extra_heart": 3})
	await wait_process_frames(2)
	assert_eq(tree.get_node_state(&"keen_edge"), SkillTreeView.NodeState.OWNED)
	assert_true(tree.is_node_reachable(&"keen_edge"))
	assert_false(tree.is_node_maxed(&"keen_edge"))
	var keen_pips := _pips_of(tree, &"keen_edge")
	assert_eq(keen_pips.size(), 2)
	assert_ne(keen_pips[0].color, keen_pips[1].color)

	assert_eq(tree.get_node_state(&"wide_sweep"), SkillTreeView.NodeState.REACHABLE)
	assert_true(tree.is_node_reachable(&"wide_sweep"))
	assert_eq(_content_alpha(tree.get_node_control(&"wide_sweep")), 1.0)
	assert_true(_edge_for(tree, &"keen_edge", &"wide_sweep")["active"])
	assert_true(_edge_for(tree, &"true_aim", &"piercing_shot")["dimmed"])

	# Maxed pick has a full pip row and distinct owned border vs reachable/locked.
	assert_eq(tree.get_node_state(&"extra_heart"), SkillTreeView.NodeState.OWNED)
	assert_false(tree.is_node_reachable(&"extra_heart"))
	assert_true(tree.is_node_maxed(&"extra_heart"))
	var heart_pips := _pips_of(tree, &"extra_heart")
	assert_eq(heart_pips.size(), 3)
	assert_eq(heart_pips[0].color, heart_pips[1].color)
	assert_eq(heart_pips[1].color, heart_pips[2].color)
	assert_ne(
		_border_color(tree.get_node_control(&"extra_heart")),
		_border_color(tree.get_node_control(&"steadfast"))
	)
	assert_ne(
		_border_color(tree.get_node_control(&"extra_heart")),
		_border_color(tree.get_node_control(&"dash"))
	)

	# 3. Tier 2 owned: maxed, full pip, active edge.
	tree.show_owned({&"keen_edge": 2, &"wide_sweep": 1})
	await wait_process_frames(2)
	assert_eq(tree.get_node_state(&"wide_sweep"), SkillTreeView.NodeState.OWNED)
	assert_true(tree.is_node_maxed(&"wide_sweep"))
	assert_true(_edge_for(tree, &"keen_edge", &"wide_sweep")["active"])


func test_hidden_unimplemented_picks_are_not_drawn() -> void:
	var tree := _mount_standalone_tree()
	UpgradeConfig.definitions[&"dash"].implemented = false
	tree.show_owned({&"quick_shove": 1})
	await wait_process_frames(2)
	var dash_node := tree.get_node_control(&"dash")
	var dash_edge := _edge_for(tree, &"quick_shove", &"dash")
	UpgradeConfig.definitions[&"dash"].implemented = true
	tree.refresh()
	await wait_process_frames(2)
	assert_null(dash_node)
	assert_true(dash_edge.is_empty())
	assert_not_null(tree.get_node_control(&"dash"))


func test_read_only_mode_shows_state_without_table_and_blocks_purchases() -> void:
	var health := PlayerHealth.new()
	var upgrades := RunUpgrades.new(health)
	upgrades.apply_purchase([&"true_aim"])
	var tree := _mount_standalone_tree()
	tree.show_upgrades(upgrades)
	await wait_process_frames(2)

	assert_eq(tree.get_node_state(&"true_aim"), SkillTreeView.NodeState.OWNED)
	assert_eq(tree.get_node_state(&"piercing_shot"), SkillTreeView.NodeState.REACHABLE)
	assert_eq(tree.get_node_state(&"wide_sweep"), SkillTreeView.NodeState.LOCKED)
	watch_signals(tree)
	for id: StringName in [&"keen_edge", &"true_aim", &"piercing_shot"]:
		var btn := tree.get_node_control(id)
		assert_true(btn.disabled, id)
		_click(btn)
	assert_signal_not_emitted(tree, "pick_tapped")
	assert_signal_not_emitted(tree, "basket_changed")

	# Read-only with an open table also rejects clicks.
	var table := UpgradeTable.new(upgrades)
	table.unlock()
	tree.show_table(table, true)
	await wait_process_frames(2)
	_click(tree.get_node_control(&"keen_edge"))
	assert_eq(table.total_cost(), 0)
	assert_eq(table.pending_count(&"keen_edge"), 0)


func test_upgrade_screen_toggle_tree_taps_and_confirm_update() -> void:
	var main: Node2D = load(MAIN_SCENE).instantiate()
	viewport.add_child(main)
	await wait_process_frames(2)

	# Clear room, unlock table, give plenty of currency, and open table with real key.
	var warden_enc: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if warden_enc != null and warden_enc.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(warden_enc, false)
	for enemy: DamageableEntity in main.enemies:
		if enemy is Miniboss:
			enemy.take_damage(99)
		else:
			enemy.cell = main.floor_data.rooms[0].position
	main.currency.total = 30
	main.player.cell = main.floor_data.upgrade_table_room.get_center()
	main.player.facing = Facing.Dir.NORTH
	_key(KEY_SPACE)
	await wait_process_frames(2)

	var screen: UpgradeScreen = main.get_node("Hud/UpgradeScreen")
	var tree := screen.get_tree_view()
	var toggle_btn: TextureButton = screen.find_child("TreeToggleButton", true, false)
	var confirm_btn: TextureButton = screen.find_child("ConfirmButton", true, false)
	var close_btn: TextureButton = screen.find_child("CloseButton", true, false)
	var basket_label: Label = screen.find_child("BasketTotal", true, false)
	var currency_label: Label = screen.find_child("CurrencyTotal", true, false)

	assert_true(screen.visible)
	assert_false(screen.is_showing_tree(), "list stays the default")
	assert_eq(toggle_btn.texture_normal.resource_path, WorldConfig.BUTTON_TREE_TEXTURE)

	# Add one pick in list view, then toggle to tree: basket stays intact.
	var true_aim_plus: Control = screen.find_child("true_aim", true, false).find_child(
		"PlusButton", true, false
	)
	_click(true_aim_plus)
	assert_eq(basket_label.text, "4")

	_click(toggle_btn)
	await wait_process_frames(2)
	assert_true(screen.is_showing_tree())
	assert_eq(toggle_btn.texture_normal.resource_path, WorldConfig.BUTTON_LIST_TEXTURE)
	assert_eq(basket_label.text, "4")
	assert_eq(currency_label.text, "30")

	# Footer buttons, toggle button, prices, and all tree nodes fit cleanly on 1080x1920.
	var screen_rect := Rect2(Vector2.ZERO, SCREEN)
	for btn: Control in [close_btn, toggle_btn, confirm_btn]:
		assert_true(btn.is_visible_in_tree(), btn.name)
		assert_gte(btn.get_global_rect().size.x, float(InputConfig.BUTTON_SIZE), btn.name)
		assert_true(screen_rect.encloses(btn.get_global_rect()), btn.name)
	for id: StringName in UpgradeConfig.definitions:
		var node_btn := tree.get_node_control(id)
		var rect := node_btn.get_global_rect()
		assert_gte(rect.size.x, float(InputConfig.BUTTON_SIZE), id)
		assert_true(screen_rect.encloses(rect), id)
		var price_label: Label = node_btn.find_child("PriceLabel", true, false)
		assert_true(price_label.is_visible_in_tree(), id)

	# Locked pick (wide_sweep) cannot be tapped.
	var wide_btn := tree.get_node_control(&"wide_sweep")
	assert_true(wide_btn.disabled)
	_click(wide_btn)
	assert_eq(main.upgrade_table.pending_count(&"wide_sweep"), 0)
	assert_eq(basket_label.text, "4")

	# Tap keen_edge in tree -> adds it (4 + 4 = 8) and unlocks wide_sweep.
	var keen_btn := tree.get_node_control(&"keen_edge")
	_click(keen_btn)
	assert_eq(main.upgrade_table.pending_count(&"keen_edge"), 1)
	assert_eq(basket_label.text, "8")
	assert_false(wide_btn.disabled)
	assert_eq(tree.get_node_state(&"wide_sweep"), SkillTreeView.NodeState.REACHABLE)
	assert_true(_edge_for(tree, &"keen_edge", &"wide_sweep")["active"])

	# Tap wide_sweep -> adds it (8 + 10 = 18); tap wide_sweep again -> removes it (back to 8).
	_click(wide_btn)
	assert_eq(main.upgrade_table.pending_count(&"wide_sweep"), 1)
	assert_eq(basket_label.text, "18")
	_click(wide_btn)
	assert_eq(main.upgrade_table.pending_count(&"wide_sweep"), 0)
	assert_eq(basket_label.text, "8")

	# Re-add wide_sweep, toggle back to list, confirm basket stayed intact, toggle back to tree.
	_click(wide_btn)
	assert_eq(basket_label.text, "18")
	_click(toggle_btn)
	await wait_process_frames(2)
	assert_false(screen.is_showing_tree())
	assert_eq(basket_label.text, "18")
	assert_not_null(screen.find_child("wide_sweep", true, false))
	_click(toggle_btn)
	await wait_process_frames(2)
	assert_true(screen.is_showing_tree())

	# Confirm purchase from tree view: tree state updates to reflect owned picks.
	_click(confirm_btn)
	assert_false(screen.visible)
	assert_eq(main.currency.total, 12)
	assert_eq(main.upgrades.level(&"true_aim"), 1)
	assert_eq(main.upgrades.level(&"keen_edge"), 1)
	assert_eq(main.upgrades.level(&"wide_sweep"), 1)
	assert_eq(tree.get_node_state(&"keen_edge"), SkillTreeView.NodeState.OWNED)
	assert_eq(tree.get_node_state(&"wide_sweep"), SkillTreeView.NodeState.OWNED)
	assert_true(tree.is_node_maxed(&"wide_sweep"))
	assert_eq(tree.get_node_state(&"piercing_shot"), SkillTreeView.NodeState.REACHABLE)
	assert_true(tree.get_node_control(&"wide_sweep").disabled)

	# Opening a fresh table on floor 2 shows the confirmed state in tree view too.
	main.floor_index = 2
	main._enter_floor()
	var warden_enc2: MinibossEncounter = main.get_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if warden_enc2 != null and warden_enc2.state == MinibossEncounter.State.PENDING:
		main._begin_miniboss_encounter(warden_enc2, false)
	for enemy: DamageableEntity in main.enemies:
		if enemy is Miniboss:
			enemy.take_damage(99)
		else:
			enemy.cell = main.floor_data.rooms[0].position
	main.player.cell = main.floor_data.upgrade_table_room.get_center()
	main.player.facing = Facing.Dir.NORTH
	_key(KEY_SPACE)
	await wait_process_frames(2)
	_click(toggle_btn)
	await wait_process_frames(2)
	assert_eq(tree.get_node_state(&"keen_edge"), SkillTreeView.NodeState.OWNED)
	assert_false(tree.get_node_control(&"keen_edge").disabled, "level 2 of keen_edge is buyable")
	assert_eq(tree.get_node_state(&"wide_sweep"), SkillTreeView.NodeState.OWNED)
	assert_true(tree.get_node_control(&"wide_sweep").disabled, "maxed wide_sweep is not buyable")
	assert_eq(tree.get_node_state(&"piercing_shot"), SkillTreeView.NodeState.REACHABLE)
	assert_false(tree.get_node_control(&"piercing_shot").disabled)
