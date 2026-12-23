extends GutTest
## Scene tests for crate cracks, breakage feedback, drops and their save/load (#270).

const MAIN_SCENE := "res://scenes/main.tscn"

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_main(seed_value: int, depth: int) -> Node2D:
	var instance: Node2D = load(MAIN_SCENE).instantiate()
	instance.run_seed = seed_value
	instance.floor_index = depth
	viewport.add_child(instance)
	return instance


## Finds a generated floor with a crate whose fixed drop is `drop`.
func _find_crate(drop: CrateDrops.Drop) -> Dictionary:
	for depth in range(3, CombatConfig.BOSS_FLOOR):
		for seed_value in range(1, 200):
			var data := FloorGenerator.generate(seed_value, depth)
			var crates: Array[Vector2i] = []
			for cell: Vector2i in data.grid.cover:
				if data.grid.cover[cell] == GridMapData.Cover.CRATE:
					crates.append(cell)
			crates.sort()
			for cell in crates:
				if CrateDrops.roll(seed_value, depth, cell) == drop:
					return {"seed": seed_value, "depth": depth, "cell": cell}
	return {}


func _popups(scene: Node2D) -> Array[CurrencyPopup]:
	var found: Array[CurrencyPopup] = []
	for child in scene.get_node("World/AttackEffects").get_children():
		if child is CurrencyPopup:
			found.append(child)
	return found


func _dust(scene: Node2D) -> Array[DustEffect]:
	var found: Array[DustEffect] = []
	for child in scene.get_node("World/AttackEffects").get_children():
		if child is DustEffect:
			found.append(child)
	return found


func _potions_at(scene: Node2D, cell: Vector2i) -> int:
	return scene.potions.filter(func(p: HealingPotion) -> bool: return p.cell == cell).size()


## Stands the knight on an open neighbor facing the crate, so melee reaches it.
func _face_crate(scene: Node2D, crate: Vector2i) -> bool:
	for dir: Facing.Dir in [Facing.Dir.NORTH, Facing.Dir.EAST, Facing.Dir.SOUTH, Facing.Dir.WEST]:
		var stand: Vector2i = crate - Facing.offset(dir)
		if not scene.floor_data.grid.is_walkable(stand):
			continue
		if scene.enemies.any(func(e: DamageableEntity) -> bool: return e.is_alive() and e.cell == stand):
			continue
		scene.player.cell = stand
		scene.player.facing = dir
		return true
	return false


func test_knight_melee_cracks_then_breaks_crate_with_debris_and_sound() -> void:
	var found := _find_crate(CrateDrops.Drop.NONE)
	assert_false(found.is_empty())
	var main := _spawn_main(found["seed"], found["depth"])
	var crate: Vector2i = found["cell"]
	assert_true(_face_crate(main, crate))
	var view: FloorView = main.get_node("World/FloorView")
	assert_eq(view.crate_damage_stage(crate), 0)

	main.sound.clear_history()
	assert_true(main.attacks.try_melee())
	assert_eq(main.floor_data.grid.get_crate_hp(crate), 8)
	assert_eq(view.crate_damage_stage(crate), 1, "one hit shows the cracked look")
	assert_eq(main.sound.last_played.count(&"crate_hit"), 1)
	assert_eq(main.sound.last_played.count(&"enemy_hit"), 0, "a crate hit no longer sounds like an enemy hit")
	assert_eq(main.sound.last_played.count(&"crate_break"), 0)
	main.floor_data.grid.damage_crate(crate, 2)
	assert_eq(view.crate_damage_stage(crate), 2, "below half HP adds more cracks")

	if not main.turns.is_waiting_for_player():
		await wait_until(func() -> bool: return main.turns.is_waiting_for_player(), 2.0)
	assert_true(_face_crate(main, crate))
	main.sound.clear_history()
	var currency_before: int = main.currency.total
	var potions_before: int = main.potions.size()
	assert_true(main.attacks.try_melee())
	assert_false(main.floor_data.grid.cover.has(crate))
	assert_eq(main.floor_data.grid.get_cell(crate), GridMapData.Cell.FLOOR)
	assert_eq(view.get_cell_atlas_coords(crate), Vector2i(GridMapData.Cell.FLOOR, 0))
	assert_eq(view.crate_damage_stage(crate), 0)
	assert_eq(main.sound.last_played.count(&"crate_break"), 1)
	assert_eq(main.sound.last_played.count(&"crate_hit"), 0, "a breaking hit plays only crate_break")
	assert_eq(_dust(main).size(), 1)
	assert_eq(main.currency.total, currency_before, "a NONE crate drops nothing")
	assert_eq(main.potions.size(), potions_before)


func test_potion_drop_lands_on_broken_cell_and_survives_save_without_rerolling() -> void:
	var found := _find_crate(CrateDrops.Drop.POTION)
	assert_false(found.is_empty())
	var main := _spawn_main(found["seed"], found["depth"])
	var crate: Vector2i = found["cell"]
	var currency_before: int = main.currency.total
	assert_true(main.floor_data.grid.damage_crate(crate, CombatConfig.crate_max_half_points()))
	assert_eq(_potions_at(main, crate), 1)
	assert_eq(main.currency.total, currency_before)
	assert_eq(_popups(main).size(), 0)

	var snap: Variant = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	main.free()
	var target := _spawn_main(1, 1)
	target.sound.clear_history()
	assert_eq(RunSnapshot.restore(target, snap), OK)
	assert_eq(target.sound.last_played.count(&"crate_hit"), 0, "restoring plays no crate sound")
	assert_eq(target.sound.last_played.count(&"crate_break"), 0, "restoring plays no crate sound")
	assert_eq(_potions_at(target, crate), 1, "restoring never drops a second potion")
	assert_eq(target.currency.total, currency_before)
	assert_true(target.floor_data.grid.broken_crates.has(crate))
	assert_eq(target.floor_data.grid.get_cell(crate), GridMapData.Cell.FLOOR)
	assert_eq(_dust(target).size(), 0)

	# The dropped potion uses the normal step-on pickup.
	target.player.cell = crate
	assert_true(target._try_pickup_potion())
	assert_true(target.has_potion)


func test_currency_drop_adds_one_with_skull_popup_and_survives_save() -> void:
	var found := _find_crate(CrateDrops.Drop.CURRENCY)
	assert_false(found.is_empty())
	var main := _spawn_main(found["seed"], found["depth"])
	var crate: Vector2i = found["cell"]
	var before: int = main.currency.total
	var potions_before: int = main.potions.size()
	assert_true(main.floor_data.grid.damage_crate(crate, CombatConfig.crate_max_half_points()))
	assert_eq(main.currency.total - before, RewardConfig.CRATE_KILL_CURRENCY)
	assert_eq(main.potions.size(), potions_before)
	var popups := _popups(main)
	assert_eq(popups.size(), 1)
	assert_eq(popups[0].get_text(), "+%d" % RewardConfig.CRATE_KILL_CURRENCY)
	assert_eq(popups[0].get_icon_texture().resource_path, WorldConfig.CURRENCY_ICON_TEXTURE)

	var total_after: int = main.currency.total
	var snap: Variant = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	main.free()
	var target := _spawn_main(1, 1)
	assert_eq(RunSnapshot.restore(target, snap), OK)
	assert_eq(target.currency.total, total_after, "restoring never grants the drop again")
	assert_eq(_popups(target).size(), 0)


func test_damaged_crate_keeps_cracked_look_after_save() -> void:
	var found := _find_crate(CrateDrops.Drop.NONE)
	assert_false(found.is_empty())
	var main := _spawn_main(found["seed"], found["depth"])
	var crate: Vector2i = found["cell"]
	assert_false(main.floor_data.grid.damage_crate(crate, 8))
	var snap: Variant = JSON.parse_string(JSON.stringify(RunSnapshot.capture(main)))
	main.free()
	var target := _spawn_main(1, 1)
	assert_eq(RunSnapshot.restore(target, snap), OK)
	assert_eq(target.floor_data.grid.get_crate_hp(crate), 8)
	var view: FloorView = target.get_node("World/FloorView")
	assert_eq(view.crate_damage_stage(crate), 1)
