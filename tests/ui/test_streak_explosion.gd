extends GutTest
## Design doc "Streak Reset Visuals": the station explodes on the game-over screen only
## when a death actually breaks a win streak above 0.

var _temp_dir := ""
var _viewport: SubViewport


func before_each() -> void:
	_temp_dir = "user://test_streak_explosion_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_temp_dir)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1080, 1920)
	add_child_autofree(_viewport)


func after_each() -> void:
	var dir := DirAccess.open(_temp_dir)
	if dir != null:
		for file: String in dir.get_files():
			DirAccess.remove_absolute(_temp_dir.path_join(file))
		for sub: String in dir.get_directories():
			DirAccess.remove_absolute(_temp_dir.path_join(sub))
	DirAccess.remove_absolute(_temp_dir)


func _screen() -> SlotScreen:
	var screen := SlotScreen.new()
	screen.save_dir = _temp_dir
	_viewport.add_child(screen)
	return screen


## Kills the knight with a hit from behind, where directional defense never helps.
func _kill_knight(main: Node2D) -> void:
	var behind := Facing.cell_behind(main.player.cell, main.player.facing)
	main._unregister_enemies()
	main.health.take_hit(main.health.max_half_hearts * 2, behind, main.player)
	assert_false(main.health.is_alive())


func _game_over(main: Node2D) -> GameOverScreen:
	return main.get_node("Hud/GameOver")


func test_death_that_breaks_streak_shows_explosion() -> void:
	var screen := _screen()
	for _i in 3:
		assert_true(screen.slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	screen.open_slot(1)
	var main: Node2D = screen.main
	_kill_knight(main)
	var game_over := _game_over(main)
	assert_true(game_over.visible)
	assert_true(game_over.is_explosion_shown())
	assert_eq(game_over.explosion_frame(), 0, "starts on the hull breach frame")
	assert_eq(screen.slots.win_streak(1), 0, "the streak itself still breaks as before")
	await wait_seconds(GameOverScreen.EXPLOSION_SECONDS + 0.2)
	assert_eq(game_over.explosion_frame(), GameOverScreen.EXPLOSION_FRAMES - 1, "ends on wreckage")
	var explosion: TextureRect = game_over.find_child("StationExplosion", true, false)
	assert_eq(explosion.modulate, Color.WHITE)


func test_failed_loss_write_keeps_streak_and_shows_no_explosion() -> void:
	var screen := _screen()
	for _i in 3:
		assert_true(screen.slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	screen.open_slot(1)
	# A directory where the temp file should go makes the atomic progress write fail.
	var blocker := screen.slots.progress_path(1) + ".tmp"
	assert_eq(DirAccess.make_dir_recursive_absolute(blocker), OK)
	_kill_knight(screen.main)
	var game_over := _game_over(screen.main)
	assert_true(game_over.visible)
	assert_false(game_over.is_explosion_shown(), "no explosion when the reset never saved")
	assert_eq(screen.slots.win_streak(1), 3, "failed write leaves the saved streak intact")


func test_shield_absorbed_death_shows_no_explosion() -> void:
	var screen := _screen()
	assert_true(screen.slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	assert_true(screen.slots.record_win(1, EndingRules.Kind.SHEPHERD))
	assert_true(screen.slots.has_shield(1))
	screen.open_slot(1)
	_kill_knight(screen.main)
	var game_over := _game_over(screen.main)
	assert_true(game_over.visible)
	assert_false(game_over.is_explosion_shown())
	assert_eq(screen.slots.win_streak(1), 2, "shield kept the streak")
	assert_false(screen.slots.has_shield(1))


func test_death_at_streak_zero_shows_no_explosion() -> void:
	var screen := _screen()
	assert_eq(screen.slots.win_streak(1), 0)
	screen.open_slot(1)
	_kill_knight(screen.main)
	var game_over := _game_over(screen.main)
	assert_true(game_over.visible)
	assert_false(game_over.is_explosion_shown())


func test_challenge_run_death_shows_no_explosion() -> void:
	var screen := _screen()
	for _i in 4:
		assert_true(screen.slots.record_win(1, EndingRules.Kind.CALL_OF_AID))
	screen.open_slot(1, true)
	assert_true(screen.main.save_slots.is_challenge)
	_kill_knight(screen.main)
	var game_over := _game_over(screen.main)
	assert_true(game_over.visible)
	assert_false(game_over.is_explosion_shown())
	assert_eq(screen.slots.win_streak(1), 4, "challenge deaths never touch the streak")


func test_next_plain_game_over_hides_previous_explosion() -> void:
	var game_over := GameOverScreen.new()
	add_child_autofree(game_over)
	game_over.show_game_over(true)
	assert_true(game_over.is_explosion_shown())
	game_over.hide()
	game_over.show_game_over(false)
	assert_true(game_over.visible)
	assert_false(game_over.is_explosion_shown())
	assert_eq(game_over.explosion_frame(), 0)
