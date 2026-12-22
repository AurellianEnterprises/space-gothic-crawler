class_name TelegraphedAttack
extends RefCounted
## One per enemy. The board owns the locked cells, so clearing it cancels all attacks.

signal hit_player(damage_half_hearts: int, from_cell: Vector2i)
signal resolved(hit: bool)

var _board: TelegraphBoard
var _origin: Vector2i
var _damage: int
var _due: int
var _dead := false
var _last_origin: Vector2i
var _last_cells: Array[Vector2i] = []
var _last_damage := 0
## Lane color on the board; set once by the owning enemy.
var style := TelegraphBoard.Style.DEFAULT


func _init(board: TelegraphBoard, enemy: DamageableEntity) -> void:
	_board = board
	_dead = not enemy.is_alive()
	enemy.died.connect(_on_died)
	enemy.frozen_turn_skipped.connect(_delay_warning)


func _delay_warning() -> void:
	if is_active():
		_due += 1


func is_active() -> bool:
	return _board.has_warning(get_instance_id())


func is_due(turn: int) -> bool:
	return is_active() and turn == _due


func begin(
	origin: Vector2i,
	cells: Array[Vector2i],
	damage_half_hearts: int,
	turn: int,
	warning_turns: int = CombatConfig.DEFAULT_WARNING_TURNS
) -> bool:
	if _dead or is_active() or cells.is_empty() or warning_turns < 1 or damage_half_hearts <= 0:
		return false
	_origin = origin
	_damage = damage_half_hearts
	_due = turn + warning_turns
	_board.add(get_instance_id(), cells, style)
	return true


## A hit or a dodge spends the enemy's entire turn. Pass reaches = false when something
## now stands between the origin and the knight, so the shot lands but misses.
func advance(turn: int, player_cell: Vector2i, reaches: bool = true) -> bool:
	if not is_active() or turn != _due:
		return false
	var hit := reaches and _board.covers(get_instance_id(), player_cell)
	var damage := _damage
	var source := _from_cell(player_cell)
	_last_origin = _origin
	_last_cells = _board.warning_cells(get_instance_id())
	_last_damage = damage
	cancel()
	if hit:
		hit_player.emit(damage, source)
	resolved.emit(hit)
	return true


## Where the active warning was fired from.
func origin() -> Vector2i:
	return _origin


## The active warning's cells in the order they were locked (from the origin outward).
func lane_cells() -> Array[Vector2i]:
	if not is_active():
		return []
	return _board.warning_cells(get_instance_id())


## Origin of the most recently resolved warning.
func last_origin() -> Vector2i:
	return _last_origin


## Locked cells of the most recently resolved warning, in order from the origin outward.
func last_cells() -> Array[Vector2i]:
	return _last_cells.duplicate()


## Damage (in half-hearts) of the most recently resolved warning.
func last_damage() -> int:
	return _last_damage


func cancel() -> void:
	_board.remove(get_instance_id())


func _on_died() -> void:
	_dead = true
	cancel()


func _from_cell(player_cell: Vector2i) -> Vector2i:
	var delta := _origin - player_cell
	var distance := maxi(absi(delta.x), absi(delta.y))
	# The first matching direction breaks diagonal ties in N/E/S/W order.
	for dir: Facing.Dir in Facing.Dir.values():
		var step := Facing.offset(dir)
		if step.x * delta.x + step.y * delta.y == distance:
			return player_cell + step
	return player_cell


func to_dict() -> Dictionary:
	if not is_active():
		return {}
	var cells := []
	for cell in _board.warning_cells(get_instance_id()):
		cells.append([cell.x, cell.y])
	return {"origin": [_origin.x, _origin.y], "cells": cells, "damage": _damage, "due": _due}


func restore_warning(data: Dictionary, turn: int) -> void:
	if data.is_empty():
		return
	var cells: Array[Vector2i] = []
	for pair: Array in data.cells:
		cells.append(Vector2i(pair[0], pair[1]))
	begin(Vector2i(data.origin[0], data.origin[1]), cells, int(data.damage), turn, int(data.due) - turn)
