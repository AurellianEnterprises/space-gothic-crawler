class_name CrateBashing
extends RefCounted
## Chase only (#272). A chasing melee enemy cardinally next to a crate that lies on
## its straight line to the knight bashes the crate instead of stepping around it.
## Like DoorBreaking.try_break, callers check this before moving; path costs don't change.
## Pillars are never bashed. Callers check wake, patrol and investigate state first.


## The crate `from` would bash on its way to `target`, or `from` when there is none.
## The centre-to-centre line leaves `from` through the side on its longer axis, so that
## neighbour is the one the line passes through (and it is always closer to `target`).
## On an exact diagonal the line only touches a corner: bash only when neither side
## is open, checking the two sides in N, E, S, W order.
static func crate_toward(grid: GridMapData, from: Vector2i, target: Vector2i) -> Vector2i:
	var delta := target - from
	if delta == Vector2i.ZERO:
		return from
	var step_x := from + Vector2i(signi(delta.x), 0)
	var step_y := from + Vector2i(0, signi(delta.y))
	if absi(delta.x) > absi(delta.y):
		return step_x if _is_crate(grid, step_x) else from
	if absi(delta.y) > absi(delta.x):
		return step_y if _is_crate(grid, step_y) else from
	if DoorBreaking.can_enter(grid, step_x) or DoorBreaking.can_enter(grid, step_y):
		return from
	var sides: Array[Vector2i] = [step_y, step_x]
	if delta.x > 0 and delta.y > 0:
		sides = [step_x, step_y]
	for side in sides:
		if _is_crate(grid, side):
			return side
	return from


## Deals an enemy hit of `damage_half_hearts` x 1.5 to the crate. True when it breaks.
## GridMapData emits crate_hit / crate_broken, so feedback and drops match knight hits.
static func bash(grid: GridMapData, crate: Vector2i, damage_half_hearts: int) -> bool:
	return grid.damage_crate(crate, CombatConfig.enemy_crate_damage_half_points(damage_half_hearts))


static func _is_crate(grid: GridMapData, cell: Vector2i) -> bool:
	return grid.cover.get(cell, -1) == GridMapData.Cover.CRATE
