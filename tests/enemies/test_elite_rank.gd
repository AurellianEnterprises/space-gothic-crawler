extends GutTest
## Elite rank data, look and save (#251).

const DANGER_RED := Color("#ff3b4e")

var viewport: SubViewport


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1080, 1920)
	add_child_autofree(viewport)


func _spawn_main(seed_value: int = 42, depth: int = 4) -> Node2D:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	main.run_seed = seed_value
	main.floor_index = depth
	viewport.add_child(main)
	return main


func _elite(main: Node2D) -> Elite:
	for enemy in main.enemies:
		if enemy is Elite:
			return enemy
	return null


func _make_elite() -> Elite:
	var data := FloorGenerator.generate(42, 4)
	return Elite.new(data.start_cell, data.grid, PlayerState.new(data.start_cell), TelegraphBoard.new())


func _view_for(elite: Elite) -> DemonView:
	var view := DemonView.new()
	add_child_autofree(view)
	view.show_demon(elite)
	return view


func test_default_rank_is_one_and_looks_like_today() -> void:
	var elite := _make_elite()
	assert_eq(elite.rank, 1)
	var view := _view_for(elite)
	assert_eq(view.texture.resource_path, "res://assets/placeholder/elite_placeholder.svg")
	assert_eq(view.self_modulate, Color.WHITE, "rank 1 keeps the current elite art untinted")
	assert_eq(view.modulate, Color.WHITE)
	assert_eq(view.visible_crest_count(), 0)


func test_higher_ranks_show_tint_and_crests_never_danger_red() -> void:
	var elite := _make_elite()
	for rank in [2, 3]:
		elite.rank = rank
		var view := _view_for(elite)
		assert_eq(view.self_modulate, Elite.RANK_COLORS[rank - 1])
		assert_eq(view.visible_crest_count(), rank - 1, "one crest per rank above base")
	assert_eq(Elite.RANK_COLORS.size(), Elite.MAX_RANK)
	for color: Color in Elite.RANK_COLORS:
		assert_ne(color, DANGER_RED)
		# Far from red: the hue sits between green-cyan and magenta-pink, never near 0.
		assert_true(color.h > 0.1 and color.h < 0.95, "rank hue %f is not red" % color.h)


func test_rank_is_clamped_and_view_resets_when_rank_drops() -> void:
	var elite := _make_elite()
	elite.rank = 9
	assert_eq(elite.rank, Elite.MAX_RANK)
	elite.rank = 0
	assert_eq(elite.rank, 1)
	elite.rank = 3
	var view := _view_for(elite)
	assert_eq(view.visible_crest_count(), 2)
	elite.rank = 1
	view.show_demon(elite)
	assert_eq(view.visible_crest_count(), 0)
	assert_eq(view.self_modulate, Color.WHITE)


func test_hit_flash_does_not_clear_rank_tint() -> void:
	var elite := _make_elite()
	elite.rank = 2
	var view := _view_for(elite)
	view.flash_hit()
	assert_eq(view.self_modulate, Elite.RANK_COLORS[1])


func test_rank_survives_save_and_legacy_rows_load_as_rank_one() -> void:
	var main := _spawn_main()
	var elite := _elite(main)
	assert_not_null(elite)
	assert_eq(elite.rank, 1)
	assert_false(elite.to_dict().has("rank"), "rank 1 rows match pre-#251 saves")
	elite.rank = 3
	assert_eq(elite.to_dict().rank, 3)
	var snap := RunSnapshot.capture(main)
	var resumed := _spawn_main(100, 1)
	assert_eq(resumed.resume_from(JSON.parse_string(JSON.stringify(snap))), OK)
	var restored := _elite(resumed)
	assert_eq(restored.rank, 3)
	assert_eq(resumed._enemy_views[restored].self_modulate, Elite.RANK_COLORS[2])
	assert_eq(resumed._enemy_views[restored].visible_crest_count(), 2)

	var legacy := RunSnapshot.capture(main)
	for row in legacy.enemies:
		if row.kind == "elite":
			row.erase("rank")
	var old := _spawn_main(100, 1)
	assert_eq(old.resume_from(legacy), OK)
	assert_eq(_elite(old).rank, 1)


func test_bad_rank_is_rejected() -> void:
	var main := _spawn_main()
	for bad: Variant in [0, 4, -1, 1.5, "2", true, null]:
		var snap := RunSnapshot.capture(main)
		for row in snap.enemies:
			if row.kind == "elite":
				row.rank = bad
		var target := _spawn_main(100, 1)
		assert_ne(target.resume_from(snap), OK, "rank %s is rejected" % [bad])
