class_name PlayerAttacks
extends RefCounted
## Resolves the player's melee and ranged combat slots through TurnManager.
##
## Damage and combat signals resolve before the action is submitted to
## TurnManager, so every TurnManager listener and actor sees the post-attack
## state (matching PlayerMovement).

## Why a ranged shot stopped traveling.
enum RangedStop {
	NONE,
	BLOCKING_CELL,
	ENTITY,
}

## TurnAction payload keys.
const CELLS := &"cells"
const TARGETS := &"targets"
const DAMAGE := &"damage"
const STOP_CELL := &"stop_cell"
const STOP_REASON := &"stop_reason"

const _NO_CELL := Vector2i(-1, -1)

## Emitted when an attack makes noise (ranged shots only; melee is silent).
signal noise_emitted(cell: Vector2i, loudness: int)

## Emitted when a melee swing resolves, before TurnManager actor turns run.
signal melee_resolved(cells: Array[Vector2i], hit_targets: Array[DamageableEntity], damage: int)

signal ranged_hit(target: DamageableEntity)
signal charged_shot_released

## Emitted when a ranged shot resolves, before TurnManager actor turns run.
signal ranged_resolved(
	path: Array[Vector2i],
	stop_cell: Vector2i,
	stop_reason: RangedStop,
	hit_target: DamageableEntity,
	damage: int
)

var _grid: GridMapData
var _player: PlayerState
var _turns: TurnManager
var _targets: Array[DamageableEntity] = []


func _init(
	grid: GridMapData,
	player: PlayerState,
	turns: TurnManager,
	targets: Array[DamageableEntity] = []
) -> void:
	_grid = grid
	_player = player
	_turns = turns
	for target in targets:
		add_target(target)


func set_upgrades(upgrades: RunUpgrades) -> void:
	_turns.upgrades = upgrades


func add_target(target: DamageableEntity) -> bool:
	if target == null or _targets.has(target):
		return false
	_targets.append(target)
	return true


func remove_target(target: DamageableEntity) -> bool:
	var idx := _targets.find(target)
	if idx == -1:
		return false
	_targets.remove_at(idx)
	return true


func get_targets() -> Array[DamageableEntity]:
	return _targets.duplicate()


static func melee_cells_for(
	origin: Vector2i, facing: Facing.Dir, wide := false
) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [
		Facing.cell_front_left(origin, facing),
		Facing.cell_front(origin, facing),
		Facing.cell_front_right(origin, facing),
	]
	if wide:
		cells.append(Facing.cell_left(origin, facing))
		cells.append(Facing.cell_right(origin, facing))
	return cells


func get_melee_cells() -> Array[Vector2i]:
	var wide := _turns.upgrades != null and _turns.upgrades.level(&"wide_sweep") > 0
	return melee_cells_for(_player.cell, _player.facing, wide)


## Executes a silent melee swing.
## Returns false if called mid-turn.
func try_melee() -> bool:
	if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
		return false
	var damage := _turns.upgrades.melee_damage() if _turns.upgrades != null else CombatConfig.MELEE_DAMAGE
	var cells := get_melee_cells()
	var hit_targets: Array[DamageableEntity] = []
	for cell in cells:
		for target in _targets.duplicate():
			if target.is_alive() and target.cell == cell and not hit_targets.has(target):
				target.take_damage(damage)
				hit_targets.append(target)
	for cell in cells:
		_damage_crate_at(cell, damage)
	melee_resolved.emit(cells, hit_targets, damage)
	return _turns.submit_action(
		TurnAction.melee(
			{
				CELLS: cells,
				TARGETS: hit_targets,
				DAMAGE: damage,
			}
		)
	)


## Returns true when cell lies inside the ranged aiming cone from origin along facing.
static func is_cell_in_cone(
	origin: Vector2i,
	facing: Facing.Dir,
	cell: Vector2i,
	max_range: int = CombatConfig.RANGED_CONE_RANGE,
	half_angle_deg: float = float(CombatConfig.RANGED_CONE_HALF_ANGLE_DEG)
) -> bool:
	var delta := cell - origin
	if delta == Vector2i.ZERO:
		return false
	if delta.x * delta.x + delta.y * delta.y > max_range * max_range:
		return false
	var fwd := Facing.offset(facing)
	var along := delta.x * fwd.x + delta.y * fwd.y
	if along <= 0:
		return false
	var side := absi(delta.x * fwd.y - delta.y * fwd.x)
	return rad_to_deg(atan2(float(side), float(along))) <= half_angle_deg + 0.001


## Returns every in-bounds, unblocked cell inside the knight's ranged aiming cone
## in deterministic row-major order.
func get_ranged_cone_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var max_range := CombatConfig.RANGED_CONE_RANGE
	for dy in range(-max_range, max_range + 1):
		for dx in range(-max_range, max_range + 1):
			var candidate := _player.cell + Vector2i(dx, dy)
			if not _grid.is_in_bounds(candidate):
				continue
			if not is_cell_in_cone(_player.cell, _player.facing, candidate):
				continue
			if _is_blocking_cell(candidate):
				continue
			if _has_clear_shot(_player.cell, candidate):
				cells.append(candidate)
	return cells


## Fires a ranged shot straight along facing up to cone range and emits noise.
## Stops at the first live entity (second with Piercing Shot), blocking cell (wall / closed door / cover),
## cone range limit, or grid edge. Returns false if called mid-turn or after attacking this turn.
func try_ranged() -> bool:
	if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
		return false
	var step := Facing.offset(_player.facing)
	return _fire_ranged_along_delta(step)


## Fires one bullet toward a target cell inside the knight's facing cone and emits noise.
## Returns false if target is outside the cone, out of bounds, mid-turn, or after attacking this turn.
func try_ranged_at(target: Vector2i) -> bool:
	if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
		return false
	if not _grid.is_in_bounds(target) or not is_cell_in_cone(_player.cell, _player.facing, target):
		return false
	return _fire_ranged_along_delta(target - _player.cell)


func _fire_ranged_along_delta(delta: Vector2i) -> bool:
	var damage := _turns.upgrades.ranged_damage() if _turns.upgrades != null else CombatConfig.RANGED_DAMAGE
	var max_range := CombatConfig.RANGED_CONE_RANGE
	var max_dist_sq := max_range * max_range
	var origin := _player.cell
	var scale := maxi(1, ceili(float(max_range + 1) / maxf(1.0, Vector2(delta).length())))
	var x0 := origin.x
	var y0 := origin.y
	var x1 := origin.x + delta.x * scale
	var y1 := origin.y + delta.y * scale
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy

	var path: Array[Vector2i] = []
	var stop_cell := origin
	var stop_reason := RangedStop.NONE
	var hit_targets: Array[DamageableEntity] = []
	var piercing := _turns.upgrades != null and _turns.upgrades.level(&"piercing_shot") > 0
	var crate_cell := _NO_CELL

	while x0 != x1 or y0 != y1:
		var prev_x := x0
		var prev_y := y0
		var e2 := 2 * err
		var stepped_x := false
		var stepped_y := false
		if e2 > -dy:
			err -= dy
			x0 += sx
			stepped_x = true
		if e2 < dx:
			err += dx
			y0 += sy
			stepped_y = true

		var probe := Vector2i(x0, y0)
		var offset := probe - origin
		if offset.x * offset.x + offset.y * offset.y > max_dist_sq:
			break
		if not _grid.is_in_bounds(probe):
			break
		if stepped_x and stepped_y:
			var side_a := Vector2i(prev_x + sx, prev_y)
			var side_b := Vector2i(prev_x, prev_y + sy)
			if _is_blocking_cell(side_a) and _is_blocking_cell(side_b):
				stop_cell = side_a
				stop_reason = RangedStop.BLOCKING_CELL
				break
		if _is_blocking_cell(probe):
			stop_cell = probe
			stop_reason = RangedStop.BLOCKING_CELL
			# Only a shot that actually reaches the crate damages it, never a corner squeeze.
			crate_cell = probe
			break
		path.append(probe)
		stop_cell = probe
		var target := _first_alive_target_at(probe)
		if target != null:
			hit_targets.append(target)
			if not piercing or hit_targets.size() == 2:
				stop_reason = RangedStop.ENTITY
				break

	for hit in hit_targets:
		hit.take_damage(damage)
		ranged_hit.emit(hit)
	if crate_cell != _NO_CELL:
		_damage_crate_at(crate_cell, damage)
	# Keep the first target in the existing signal. The action carries every hit.
	var hit_target: DamageableEntity = hit_targets.front() if not hit_targets.is_empty() else null

	noise_emitted.emit(_player.cell, CombatConfig.RANGED_NOISE_LOUDNESS)
	ranged_resolved.emit(path, stop_cell, stop_reason, hit_target, damage)
	return _turns.submit_action(
		TurnAction.ranged(
			{
				CELLS: path,
				STOP_CELL: stop_cell,
				STOP_REASON: stop_reason,
				TARGETS: hit_targets,
				DAMAGE: damage,
			}
		)
	)


## Cells a held Charged Shot travels through along the knight's facing: every open cell up to
## and including the first live enemy, stopping before the first blocking cell or the grid edge.
func get_charged_line_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var step := Facing.offset(_player.facing)
	var probe := _player.cell + step
	while _grid.is_in_bounds(probe) and not _is_blocking_cell(probe):
		cells.append(probe)
		if _first_alive_target_at(probe) != null:
			break
		probe += step
	return cells


## Releases a held Charged Shot straight along facing with no range limit. Hits only the first
## live enemy for CHARGED_SHOT_DAMAGE, makes the normal shot noise and spends all remaining AP.
## Returns false if called mid-turn or after attacking this turn.
func try_charged_release() -> bool:
	if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
		return false
	var damage := CombatConfig.CHARGED_SHOT_DAMAGE
	charged_shot_released.emit()
	var path := get_charged_line_cells()
	var hit_targets: Array[DamageableEntity] = []
	var stop_cell := _player.cell
	var stop_reason := RangedStop.NONE
	if not path.is_empty():
		stop_cell = path.back()
		var target := _first_alive_target_at(stop_cell)
		if target != null:
			hit_targets.append(target)
			stop_reason = RangedStop.ENTITY
	var beyond := stop_cell + Facing.offset(_player.facing)
	if stop_reason == RangedStop.NONE and _grid.is_in_bounds(beyond) and _is_blocking_cell(beyond):
		stop_cell = beyond
		stop_reason = RangedStop.BLOCKING_CELL
	for hit in hit_targets:
		hit.take_damage(damage)
		ranged_hit.emit(hit)
	if stop_reason == RangedStop.BLOCKING_CELL:
		_damage_crate_at(stop_cell, damage)
	var hit_target: DamageableEntity = hit_targets.front() if not hit_targets.is_empty() else null
	noise_emitted.emit(_player.cell, CombatConfig.RANGED_NOISE_LOUDNESS)
	ranged_resolved.emit(path, stop_cell, stop_reason, hit_target, damage)
	return _turns.submit_action(
		TurnAction.ranged(
			{
				CELLS: path,
				STOP_CELL: stop_cell,
				STOP_REASON: stop_reason,
				TARGETS: hit_targets,
				DAMAGE: damage,
				TurnAction.ENDS_TURN: true,
			}
		)
	)


func _has_clear_shot(from: Vector2i, to: Vector2i) -> bool:
	var x0 := from.x
	var y0 := from.y
	var x1 := to.x
	var y1 := to.y
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy
	while x0 != x1 or y0 != y1:
		var prev_x := x0
		var prev_y := y0
		var e2 := 2 * err
		var stepped_x := false
		var stepped_y := false
		if e2 > -dy:
			err -= dy
			x0 += sx
			stepped_x = true
		if e2 < dx:
			err += dx
			y0 += sy
			stepped_y = true
		if stepped_x and stepped_y:
			var side_a := Vector2i(prev_x + sx, prev_y)
			var side_b := Vector2i(prev_x, prev_y + sy)
			if _is_blocking_cell(side_a) and _is_blocking_cell(side_b):
				return false
		var current := Vector2i(x0, y0)
		if _is_blocking_cell(current):
			return false
	return true


## Knight damage is in enemy-HP points; crate HP is in half-points, so a hit deals damage * 2.
## Pillars and non-cover cells are ignored by GridMapData.damage_crate.
func _damage_crate_at(cell: Vector2i, damage: int) -> void:
	_grid.damage_crate(cell, damage * 2)


func _is_blocking_cell(cell: Vector2i) -> bool:
	if _grid.cover.has(cell):
		return true
	var cell_type := _grid.get_cell(cell)
	return cell_type == GridMapData.Cell.WALL or cell_type == GridMapData.Cell.DOOR_CLOSED


func _first_alive_target_at(cell: Vector2i) -> DamageableEntity:
	for target in _targets:
		if target.is_alive() and target.cell == cell:
			return target
	return null
