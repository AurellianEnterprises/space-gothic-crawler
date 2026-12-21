extends GutTest

class DummyAbility extends UtilityAbility:
	func use(_grid: GridMapData, _player: PlayerState, _targets: Array[DamageableEntity]) -> bool:
		return true


var grid: GridMapData
var player: PlayerState
var turns: TurnManager
var attacks: PlayerAttacks
var slot: PlayerUtility
const FRONT := Vector2i(3, 2)
const DEST := Vector2i(3, 1)


func before_each() -> void:
	grid = GridMapData.new(Vector2i(7, 7), GridMapData.Cell.FLOOR)
	player = PlayerState.new(Vector2i(3, 3))
	turns = TurnManager.new()
	attacks = PlayerAttacks.new(grid, player, turns)
	slot = PlayerUtility.new(grid, player, turns, attacks)
	slot.equip(ShoveAbility.new())


func test_cardinal_shoves_cost_one_point_without_damage_or_noise() -> void:
	var enemy := DamageableEntity.new(FRONT)
	attacks.add_target(enemy)
	watch_signals(attacks)
	for facing: Facing.Dir in Facing.Dir.values():
		player.facing = facing
		enemy.cell = Facing.cell_front(player.cell, facing)
		var turn := turns.get_turn()
		assert_true(slot.try_use())
		assert_eq(turns.get_turn(), turn)
		assert_eq(turns.action_points, 1)
		turns.submit_action(TurnAction.turn())
		assert_eq(turns.get_turn(), turn + 1)
		assert_eq(enemy.cell, player.cell + Facing.offset(facing) * 2)
		assert_eq(enemy.hp, enemy.max_hp)
		assert_eq(slot.cooldown_remaining, 3)
		for remaining in [3, 2, 1]:
			enemy.cell = Facing.cell_front(player.cell, facing)
			turns.submit_action(TurnAction.interact())
			assert_false(slot.try_use())
			assert_eq(slot.cooldown_remaining, remaining)
			turns.submit_action(TurnAction.wait())
		assert_eq(turns.get_turn(), turn + 4)
	assert_signal_not_emitted(attacks, "noise_emitted")
	assert_eq(player.cell, Vector2i(3, 3))


func test_invalid_attempts_are_free() -> void:
	assert_false(slot.try_use())
	var enemy := DamageableEntity.new(FRONT)
	attacks.add_target(enemy)
	enemy.shove_immune = true
	assert_false(slot.try_use())
	enemy.shove_immune = false
	for tile in [GridMapData.Cell.WALL, GridMapData.Cell.DOOR_CLOSED]:
		grid.set_cell(DEST, tile)
		assert_false(slot.try_use())
	grid.set_cell(DEST, GridMapData.Cell.FLOOR)
	grid.movement_blocker = DEST
	assert_false(slot.try_use())
	grid.movement_blocker = Vector2i(-1, -1)
	var blocker := DamageableEntity.new(DEST)
	attacks.add_target(blocker)
	assert_false(slot.try_use())
	assert_eq(enemy.cell, FRONT)
	enemy.take_damage(enemy.hp)
	assert_false(slot.try_use())
	assert_eq(turns.get_turn(), 0)
	assert_eq(slot.cooldown_remaining, 0)


func test_awake_demon_walks_back_and_slot_can_swap_during_cooldown() -> void:
	var demon := BasicDemon.new(FRONT, grid, player)
	demon.awake = true
	demon.register_with(turns)
	attacks.add_target(demon)
	watch_signals(demon)
	assert_true(slot.try_use())
	turns.submit_action(TurnAction.wait())
	assert_eq(demon.cell, FRONT)
	assert_signal_emitted(demon, "moved")
	# An awake demon is not interrupted, so its step back next to the knight also hits (#240).
	assert_signal_emit_count(demon, "attacked_player", 1)
	slot.equip(DummyAbility.new())
	assert_true(slot.try_use())
	assert_eq(turns.get_turn(), 2)


func test_interrupted_lane_stays_clear_until_next_turn() -> void:
	var board := TelegraphBoard.new()
	var unit := RangedUnit.new(FRONT, grid, player, board)
	unit.register_with(turns)
	attacks.add_target(unit)
	watch_signals(unit.attack)
	turns.submit_action(TurnAction.wait())
	assert_true(board.active_cells().has(player.cell))
	assert_true(slot.try_use())
	assert_eq(unit.cell, DEST)
	var restored := RangedUnit.new(DEST, grid, player, TelegraphBoard.new())
	restored.restore_state(unit.to_dict(), turns.get_turn())
	assert_true(board.active_cells().is_empty())
	turns.submit_action(TurnAction.wait())
	assert_true(board.active_cells().is_empty())
	restored.take_turn(turns.get_turn())
	assert_false(restored.attack.is_active())
	assert_signal_not_emitted(unit.attack, "hit_player")
	turns.submit_action(TurnAction.wait())
	assert_true(unit.attack.is_active())
	restored.take_turn(turns.get_turn())
	assert_true(restored.attack.is_active())


func test_sleeping_swarm_ignores_peer_wake_only_during_shove() -> void:
	var target := SwarmUnit.new(FRONT, grid, player)
	target.awake = false # Simulate a legacy sleeper before save.
	var peer := SwarmUnit.new(Vector2i(4, 3), grid, player)
	peer.set_group([target, peer])
	target.register_with(turns)
	peer.register_with(turns)
	attacks.add_target(target)
	attacks.add_target(peer)
	assert_true(slot.try_use())
	var restored := SwarmUnit.new(DEST, grid, player)
	restored.restore_state(target.to_dict(), turns.get_turn())
	turns.submit_action(TurnAction.wait())
	restored.take_turn(turns.get_turn())
	assert_true(restored.awake)
	assert_true(peer.awake)
	assert_false(target.awake)
	assert_eq(target.cell, DEST)
	turns.submit_action(TurnAction.wait())
	assert_true(target.awake)
	restored.take_turn(turns.get_turn())
	assert_true(restored.awake)
