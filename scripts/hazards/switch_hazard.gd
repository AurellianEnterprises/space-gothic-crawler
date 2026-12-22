class_name SwitchHazard
extends Hazard
## Machinery strip that stays dormant until the knight uses its console. Once switched on it
## starts at WARN and keeps cycling OFF -> WARN -> ON for the rest of the floor.

var console: Vector2i
var active := false


func _init(tiles: Array[Vector2i], console_cell: Vector2i) -> void:
	super(tiles, CombatConfig.HAZARD_OFF_TURNS, CombatConfig.HAZARD_WARN_TURNS,
			CombatConfig.HAZARD_ON_TURNS, 0)
	console = console_cell


func phase() -> Phase:
	return super() if active else Phase.OFF


func next_phase() -> Phase:
	return super() if active else Phase.OFF


func advance() -> void:
	if active:
		super()


## Switches the machinery on at the start of its warning. Returns false if already active.
func activate() -> bool:
	if active:
		return false
	active = true
	_tick = _off
	return true


## Restores a saved state. A dormant hazard always sits at tick 0.
func restore(is_active: bool, tick_value: int) -> void:
	active = is_active
	_tick = posmod(tick_value, _period) if is_active else 0


## True when the knight stands on the console or faces it.
func can_use(cell: Vector2i, facing: Facing.Dir) -> bool:
	return not active and (cell == console or Facing.cell_front(cell, facing) == console)
