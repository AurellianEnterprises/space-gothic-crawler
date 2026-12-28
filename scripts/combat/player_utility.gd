class_name PlayerUtility
extends RefCounted

signal changed

var ability: UtilityAbility
var cooldown_remaining := 0
var _grid: GridMapData
var _player: PlayerState
var _turns: TurnManager
var _attacks: PlayerAttacks
var _used_on_turn := -1


func _init(grid: GridMapData, player: PlayerState, turns: TurnManager, attacks: PlayerAttacks) -> void:
	_grid = grid
	_player = player
	_turns = turns
	_attacks = attacks
	_turns.turn_ended.connect(_on_turn_ended)


func equip(next: UtilityAbility) -> void:
	ability = next
	cooldown_remaining = 0
	_used_on_turn = -1
	changed.emit()


## Swaps the equipped ability but keeps the slot's shared cooldown and used-this-turn state,
## so cycling utilities never resets or bypasses the cooldown.
func swap(next: UtilityAbility) -> void:
	ability = next
	changed.emit()


func used_this_turn() -> bool:
	return _used_on_turn == _turns.get_turn() + 1


func set_cooldown(remaining: int, just_used: bool = false) -> void:
	cooldown_remaining = maxi(0, remaining)
	_used_on_turn = _turns.get_turn() + 1 if just_used else -1
	changed.emit()


func try_use() -> bool:
	if _turns.attacked_this_turn or ability == null or cooldown_remaining > 0 or not _turns.is_waiting_for_player():
		return false
	var start_cell := _player.cell
	if not ability.use(_grid, _player, _attacks.get_targets()):
		return false
	_used_on_turn = _turns.get_turn() + 1
	cooldown_remaining = ability.get_cooldown_turns()
	changed.emit()
	var payload := {&"ability": ability.id}
	if _player.cell != start_cell:
		payload[&"moved"] = true
	return _turns.submit_action(TurnAction.utility(payload))


func _on_turn_ended(turn: int) -> void:
	if turn > _used_on_turn and cooldown_remaining > 0:
		cooldown_remaining -= 1
		changed.emit()
