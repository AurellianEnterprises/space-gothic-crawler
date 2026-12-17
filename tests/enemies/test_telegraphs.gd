extends GutTest


class WarningEnemy extends DamageableEntity:
	var attack: TelegraphedAttack
	var target := Vector2i.ZERO

	func _init(board: TelegraphBoard) -> void:
		super(Vector2i(4, 2))
		attack = TelegraphedAttack.new(board, self)

	func take_turn(turn: int) -> void:
		if attack.advance(turn, target) or attack.is_active():
			return
		attack.begin(cell, [target], 2, turn)


func _replay(run_seed: int) -> Array:
	RngService.start_run(run_seed)
	var board := TelegraphBoard.new()
	var enemy := WarningEnemy.new(board)
	var turns := TurnManager.new()
	turns.register_actor(enemy)
	var events := []
	enemy.attack.hit_player.connect(func(amount, source): events.append([amount, source]))
	enemy.attack.resolved.connect(func(hit): events.append(hit))
	turns.submit_action(TurnAction.wait())
	assert_eq(board.active_cells(), [Vector2i.ZERO])
	turns.submit_action(TurnAction.interact())
	assert_eq(turns.get_turn(), 1)
	assert_true(events.is_empty())
	turns.submit_action(TurnAction.turn())
	assert_true(events.is_empty())
	turns.submit_action(TurnAction.wait())
	assert_eq(events, [[2, Vector2i.RIGHT], true])
	assert_true(board.active_cells().is_empty())
	turns.submit_action(TurnAction.wait())
	enemy.target = Vector2i.UP
	turns.submit_action(TurnAction.move())
	assert_eq(board.active_cells(), [Vector2i.ZERO])
	turns.submit_action(TurnAction.wait())
	assert_true(board.active_cells().is_empty())
	return events


func test_same_seed_replays_one_hit_then_one_dodge() -> void:
	var first := _replay(42)
	assert_eq(first, [[2, Vector2i.RIGHT], true, false])
	assert_eq(_replay(42), first)


func test_long_warning_locks_cells_and_rejects_replacement() -> void:
	var board := TelegraphBoard.new()
	var enemy := WarningEnemy.new(board)
	var cells: Array[Vector2i] = [Vector2i.ONE, Vector2i.ZERO]
	assert_true(enemy.attack.begin(enemy.cell, cells, 2, 7, 2))
	cells.clear()
	assert_false(enemy.attack.begin(enemy.cell, [Vector2i.UP], 1, 8))
	assert_false(enemy.attack.advance(7, Vector2i.ZERO))
	assert_false(enemy.attack.advance(8, Vector2i.ZERO))
	assert_eq(board.active_cells().size(), 2)
	watch_signals(enemy.attack)
	assert_true(enemy.attack.advance(9, Vector2i.ONE))
	assert_false(enemy.attack.advance(9, Vector2i.ONE))
	assert_signal_emitted_with_parameters(enemy.attack, "hit_player", [2, Vector2i(2, 1)])
	assert_signal_emit_count(enemy.attack, "hit_player", 1)


func test_death_and_clear_cancel_overlapping_warnings() -> void:
	var board := TelegraphBoard.new()
	var a := WarningEnemy.new(board)
	var b := WarningEnemy.new(board)
	watch_signals(board)
	a.attack.begin(a.cell, [Vector2i.ZERO, Vector2i.UP], 2, 1)
	b.attack.begin(b.cell, [Vector2i.ZERO], 2, 1)
	assert_eq(board.active_cells().size(), 2)
	a.take_damage(a.hp)
	assert_eq(board.active_cells(), [Vector2i.ZERO])
	assert_false(a.attack.advance(2, Vector2i.ZERO))
	assert_false(a.attack.begin(a.cell, [Vector2i.ZERO], 2, 2))
	board.clear()
	assert_false(b.attack.advance(2, Vector2i.ZERO))
	assert_true(board.active_cells().is_empty())
	assert_signal_emit_count(board, "changed", 4)


func test_diagonal_ties_and_western_origin() -> void:
	var enemy := WarningEnemy.new(TelegraphBoard.new())
	var hits := []
	enemy.attack.hit_player.connect(func(_amount, source): hits.append(source))
	for delta in [Vector2i(2, -2), Vector2i(2, 2), Vector2i(-2, 2), Vector2i(-2, -2), Vector2i(-3, 2)]:
		enemy.attack.begin(delta, [Vector2i.ZERO], 1, 1)
		enemy.attack.advance(2, Vector2i.ZERO)
	assert_eq(hits, [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT])


func test_main_connects_view_and_clears_pending_hit_on_restart() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(main)
	var view: TelegraphView = main.get_node("World/TelegraphView")
	assert_true(main.telegraph_board.changed.is_connected(view.queue_redraw))
	assert_eq(view._tile.get_size(), Vector2(24, 24))
	var enemy := WarningEnemy.new(main.telegraph_board)
	enemy.target = main.player.cell
	enemy.cell = enemy.target + Vector2i.LEFT * 3
	enemy.attack.hit_player.connect(main.apply_hit_to_player)
	enemy.take_turn(1)
	await get_tree().process_frame
	enemy.take_turn(2)
	assert_eq(main.health.half_hearts, CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS - 2)
	enemy.take_turn(3)
	main.restart()
	assert_false(enemy.attack.advance(4, enemy.target))
	assert_true(main.telegraph_board.active_cells().is_empty())
