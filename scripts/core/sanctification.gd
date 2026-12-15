class_name Sanctification
extends RefCounted
## Which floors the knight has sanctified this run, and the rules for planting the cross.
##
## One instance lasts a whole run. Sanctifying a floor can't be undone.

## Used as a set: floor index -> true.
var _sanctified_floors: Dictionary[int, bool] = {}


func is_sanctified(floor_index: int) -> bool:
	return _sanctified_floors.has(floor_index)


func sanctified_count() -> int:
	return _sanctified_floors.size()


## Returns the sanctified floor indices in ascending order.
func sanctified_floors() -> Array[int]:
	var floors: Array[int] = _sanctified_floors.keys()
	floors.sort()
	return floors


## The cross can be planted from the altar's own cell or the cell facing it.
func can_plant(
	player_cell: Vector2i,
	facing: Facing.Dir,
	altar_cell: Vector2i,
	floor_index: int
) -> bool:
	if is_sanctified(floor_index):
		return false
	return player_cell == altar_cell or Facing.cell_front(player_cell, facing) == altar_cell


## Marks the floor sanctified. Returns false if it already was.
func plant(floor_index: int) -> bool:
	if is_sanctified(floor_index):
		return false
	_sanctified_floors[floor_index] = true
	return true


## Half-hearts restored by sanctifying: a share of max health, rounded up to a whole heart.
static func heal_amount_half_hearts(max_half_hearts: int) -> int:
	var hearts := (
		max_half_hearts * CombatConfig.SANCTIFY_HEAL_RATIO / CombatConfig.HALF_HEARTS_PER_HEART
	)
	return ceili(hearts) * CombatConfig.HALF_HEARTS_PER_HEART
