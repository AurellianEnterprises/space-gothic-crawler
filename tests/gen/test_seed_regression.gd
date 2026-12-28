extends GutTest
## Seed regression: floors 1-10 must keep the same layout, hazards, pickups and enemies for
## fixed seeds, so existing saves and challenge seeds replay the same run.
##
## Each floor is built by the real Main scene (same order as play) and reduced to a text
## fingerprint: rooms, doors, cover, hazards, chests, potions and enemy type plus cell.
## The expected fingerprints live in res://tests/gen/seed_fingerprints.json.
##
## Updating the stored fingerprints ON PURPOSE (only when a change is meant to alter layouts):
## 1. Set the environment variable SEED_FINGERPRINTS_UPDATE=1 (PowerShell:
##      $env:SEED_FINGERPRINTS_UPDATE = "1"   bash: export SEED_FINGERPRINTS_UPDATE=1)
## 2. Run only this test:
##      godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/gen/test_seed_regression.gd -gexit
##    It rewrites seed_fingerprints.json and reports the test as pending.
## 3. Clear the variable (PowerShell: $env:SEED_FINGERPRINTS_UPDATE = $null), rerun to see it
##    pass, review the JSON diff and say in the PR which seeds/floors changed and why.

const FINGERPRINT_PATH := "res://tests/gen/seed_fingerprints.json"
const UPDATE_ENV := "SEED_FINGERPRINTS_UPDATE"
const SEEDS: Array[int] = [42, 1337, 987654321]
const DIFFICULTIES: Array[int] = [0, 7]
const FIRST_FLOOR := 1
const LAST_FLOOR := 10

var _temp_dir := ""


func before_all() -> void:
	_temp_dir = "user://test_seed_regression_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_temp_dir)


func after_all() -> void:
	var dir := DirAccess.open(_temp_dir)
	if dir != null:
		for file in dir.get_files():
			DirAccess.remove_absolute(_temp_dir.path_join(file))
		DirAccess.remove_absolute(_temp_dir)


func test_fixed_seeds_keep_every_floor_fingerprint() -> void:
	var actual := {}
	for seed_value in SEEDS:
		for difficulty in DIFFICULTIES:
			for depth in range(FIRST_FLOOR, LAST_FLOOR + 1):
				actual[_key(seed_value, difficulty, depth)] = _floor_fingerprint(seed_value, depth, difficulty)

	if OS.get_environment(UPDATE_ENV) == "1":
		var file := FileAccess.open(FINGERPRINT_PATH, FileAccess.WRITE)
		assert_not_null(file, "could not write %s" % FINGERPRINT_PATH)
		if file != null:
			file.store_string(JSON.stringify(actual, "\t", true) + "\n")
			file.close()
		pending("Rewrote %s; unset %s and rerun." % [FINGERPRINT_PATH, UPDATE_ENV])
		return

	var expected := _load_expected()
	assert_eq(expected.size(), actual.size(), "stored fingerprint count")
	for key: String in actual:
		assert_true(expected.has(key), "missing stored fingerprint %s" % key)
		assert_eq(actual[key], expected.get(key, ""), "seed:difficulty:floor %s changed" % key)


func test_fingerprint_detects_a_moved_element() -> void:
	# Guards the fingerprint itself: moving any one tracked element must change it.
	var main := _spawn_main(42, 6, 0)
	var before := _fingerprint_of(main)
	main.enemies[0].cell += Vector2i.RIGHT
	assert_ne(_fingerprint_of(main), before, "enemy move")
	main.enemies[0].cell += Vector2i.LEFT
	if not main.hazard_field.hazards.is_empty():
		main.hazard_field.hazards[0].cells[0] += Vector2i.DOWN
		assert_ne(_fingerprint_of(main), before, "hazard move")
		main.hazard_field.hazards[0].cells[0] += Vector2i.UP
	var cover_cell: Vector2i = main.floor_data.grid.cover.keys()[0]
	var cover_kind = main.floor_data.grid.cover[cover_cell]
	main.floor_data.grid.cover.erase(cover_cell)
	main.floor_data.grid.cover[cover_cell + Vector2i.RIGHT] = cover_kind
	assert_ne(_fingerprint_of(main), before, "cover move")
	main.floor_data.grid.cover.erase(cover_cell + Vector2i.RIGHT)
	main.floor_data.grid.cover[cover_cell] = cover_kind
	main.floor_data.rooms[0].position += Vector2i.ONE
	assert_ne(_fingerprint_of(main), before, "room move")
	main.floor_data.rooms[0].position -= Vector2i.ONE
	assert_eq(_fingerprint_of(main), before, "restored")
	main.get_parent().free()


func _key(seed_value: int, difficulty: int, depth: int) -> String:
	return "%d:%d:%d" % [seed_value, difficulty, depth]


func _load_expected() -> Dictionary:
	var text := FileAccess.get_file_as_string(FINGERPRINT_PATH)
	assert_false(text.is_empty(), "missing %s" % FINGERPRINT_PATH)
	var parsed: Variant = JSON.parse_string(text)
	assert_true(parsed is Dictionary, "invalid %s" % FINGERPRINT_PATH)
	return parsed if parsed is Dictionary else {}


func _floor_fingerprint(seed_value: int, depth: int, difficulty: int) -> String:
	var main := _spawn_main(seed_value, depth, difficulty)
	var result := _fingerprint_of(main)
	main.get_parent().free()
	return result


func _spawn_main(seed_value: int, depth: int, difficulty: int) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child(viewport)
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	main.streak_difficulty = difficulty
	main.settings_path = _temp_dir.path_join("settings.json")
	viewport.add_child(main)
	return main


func _fingerprint_of(main: Node2D) -> String:
	var data: FloorData = main.floor_data
	var grid := data.grid
	var parts := PackedStringArray()
	parts.append("size=%s start=%s exit=%s" % [grid.size, data.start_cell, data.elevator_cell])
	parts.append("rooms=" + ",".join(PackedStringArray(data.rooms.map(_rect))))
	parts.append("special=%s|%s|%s|%s" % [
		_rect(data.altar_room), _rect(data.upgrade_table_room), _rect(data.currency_room),
		data.currency_door,
	])
	var doors := PackedStringArray()
	for y in grid.size.y:
		for x in grid.size.x:
			var tile := grid.get_cell(Vector2i(x, y))
			if tile in [GridMapData.Cell.DOOR_OPEN, GridMapData.Cell.DOOR_CLOSED, GridMapData.Cell.DOOR_BROKEN]:
				doors.append("%d,%d:%d" % [x, y, tile])
	parts.append("doors=" + " ".join(doors))
	var cover := PackedStringArray()
	var cover_cells: Array = grid.cover.keys()
	cover_cells.sort()
	for cell: Vector2i in cover_cells:
		cover.append("%d,%d:%d" % [cell.x, cell.y, grid.cover[cell]])
	parts.append("cover=" + " ".join(cover))
	var hazards := PackedStringArray()
	for hazard: Hazard in main.hazard_field.hazards:
		hazards.append("%s%s" % [_type_name(hazard), _cells(hazard.cells)])
	parts.append("hazards=" + " ".join(hazards))
	var chests := PackedStringArray()
	for chest: TreasureChest in main.chests:
		chests.append(_cell(chest.cell))
	parts.append("chests=" + " ".join(chests))
	var potions := PackedStringArray()
	for potion: HealingPotion in main.potions:
		potions.append(_cell(potion.cell))
	parts.append("potions=" + " ".join(potions))
	var enemies: Array[String] = []
	for enemy: DamageableEntity in main.enemies:
		enemies.append("%s@%s" % [_type_name(enemy), _cell(enemy.cell)])
	var pending: Array[MinibossEncounter] = []
	for enc: MinibossEncounter in main.miniboss_encounters:
		if enc.state == MinibossEncounter.State.PENDING and enc.roster_index >= 0:
			pending.append(enc)
	pending.sort_custom(
		func(a: MinibossEncounter, b: MinibossEncounter) -> bool:
			return a.roster_index < b.roster_index
	)
	for enc: MinibossEncounter in pending:
		enemies.insert(mini(enc.roster_index, enemies.size()), "Miniboss@%s" % _cell(enc.planned_cell))
	if main.demonstration != null:
		enemies.append("DemonstrationDemon@%s" % _cell(main.demonstration.cell))
	parts.append("enemies=" + " ".join(PackedStringArray(enemies)))
	return "\n".join(parts)


func _type_name(object: Object) -> String:
	var script: Script = object.get_script()
	var name := script.get_global_name()
	return name if not name.is_empty() else script.resource_path.get_file().get_basename()


func _rect(rect: Rect2i) -> String:
	return "%d,%d,%d,%d" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


func _cell(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


func _cells(cells: Array[Vector2i]) -> String:
	return "[" + " ".join(PackedStringArray(cells.map(_cell))) + "]"
