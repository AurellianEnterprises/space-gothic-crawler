class_name Hazard
extends RefCounted

enum Phase { OFF, WARN, ON }

var affects_enemies := true
var cells: Array[Vector2i] = []
var _off: int
var _on_start: int
var _period: int
var _tick: int


func _init(tiles: Array[Vector2i], off: int, warn: int, on: int, offset: int = 0) -> void:
	assert(off >= 0 and warn >= 0 and on > 0)
	for tile in tiles:
		if not cells.has(tile):
			cells.append(tile)
	_off = off
	_on_start = off + warn
	_period = _on_start + on
	_tick = posmod(offset, _period)


func phase() -> Phase:
	return _phase_at(_tick)


func next_phase() -> Phase:
	return _phase_at((_tick + 1) % _period)


func _phase_at(tick_value: int) -> Phase:
	if tick_value < _off:
		return Phase.OFF
	return Phase.WARN if tick_value < _on_start else Phase.ON


## Position in the off -> warn -> on cycle, for saving.
func tick() -> int:
	return _tick


func period() -> int:
	return _period


func advance() -> void:
	_tick = (_tick + 1) % _period
