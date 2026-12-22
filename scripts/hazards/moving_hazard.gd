class_name MovingHazard
extends Hazard
## Sawblade that slides back and forth along a straight 2-4 cell track, one cell per turn,
## reversing at each end. Always live: `cells` holds only the blade's current cell, which hurts
## the knight and enemies. It never blocks movement, and enemies do not avoid it.

var track: Array[Vector2i] = []
var index := 0
## +1 moves toward the end of `track`, -1 toward its start.
var direction := 1
## Instance ids already hit on the current cell, so a unit standing still is hit once.
var _hit_ids: Dictionary[int, bool] = {}


func _init(tiles: Array[Vector2i], start_index: int = 0, start_direction: int = 1) -> void:
	super([], 0, 0, 1)
	assert(tiles.size() >= 2)
	track = tiles.duplicate()
	restore(start_index, start_direction)


## Cell the blade will occupy after the next advance (shown as a warning).
func next_cell() -> Vector2i:
	return track[index + _next_direction()]


func advance() -> void:
	direction = _next_direction()
	index += direction
	cells[0] = track[index]
	_hit_ids.clear()


## Places the blade on `track[start_index]` moving in `start_direction` (+1 or -1).
func restore(start_index: int, start_direction: int) -> void:
	index = clampi(start_index, 0, track.size() - 1)
	direction = 1 if start_direction >= 0 else -1
	cells.assign([track[index]])
	_hit_ids.clear()


## True the first time `unit` is seen on the blade's current cell; later checks return false
## until the blade moves.
func claim_hit(unit: Object) -> bool:
	if unit == null or not cells.has(unit.cell) or _hit_ids.has(unit.get_instance_id()):
		return false
	_hit_ids[unit.get_instance_id()] = true
	return true


## Treats units already on the blade (for example after loading a save) as already hit.
func remember_occupants(player: PlayerState, enemies: Array[DamageableEntity]) -> void:
	claim_hit(player)
	for enemy in enemies:
		claim_hit(enemy)


func _next_direction() -> int:
	var step := index + direction
	return direction if step >= 0 and step < track.size() else -direction
