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
## Emitted when the knight commits a delayed Charged Shot line before enemy turns run.
signal charged_shot_committed(line: Array[Vector2i])
## Emitted when a delayed Charged Shot actually resolves after enemy turns.
signal charged_shot_released

## Emitted when a ranged shot resolves (before actors for normal shots; after actors for charged shots).
signal ranged_resolved(
	path: Array[Vector2i],
	stop_cell: Vector2i,
	stop_reason: RangedStop,
	hit_target: DamageableEntity,
	damage: int
)

## Optional predicate checked before resolving a delayed Charged Shot (e.g. player still alive).
var can_resolve_charged: Callable
## Origin cell and facing used by the most recent resolved ranged/charged shot.
var last_ranged_origin := Vector2i.ZERO
var last_ranged_facing := Facing.Dir.NORTH

var _grid: GridMapData
var _player: PlayerState
var _turns: TurnManager
var _targets: Array[DamageableEntity] = []
var _pending_charged_shot: Dictionary = {}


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
	return _cone_cells(
		CombatConfig.RANGED_CONE_RANGE, float(CombatConfig.RANGED_CONE_HALF_ANGLE_DEG)
	)


## Returns every in-bounds, unblocked cell inside the knight's longer, narrower Charged Shot cone
## in deterministic row-major order.
func get_charged_cone_cells() -> Array[Vector2i]:
	return _cone_cells(CombatConfig.CHARGED_CONE_RANGE, CombatConfig.CHARGED_CONE_HALF_ANGLE_DEG)


func _cone_cells(max_range: int, half_angle_deg: float) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy in range(-max_range, max_range + 1):
		for dx in range(-max_range, max_range + 1):
			var candidate := _player.cell + Vector2i(dx, dy)
			if not _grid.is_in_bounds(candidate):
				continue
			if not is_cell_in_cone(_player.cell, _player.facing, candidate, max_range, half_angle_deg):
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

	last_ranged_origin = origin
	last_ranged_facing = _player.facing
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


## True while a committed Charged Shot is waiting for enemies to finish acting.
func has_pending_charged_shot() -> bool:
	return not _pending_charged_shot.is_empty()


## The committed blue line cells for the currently pending Charged Shot, or empty.
func get_pending_charged_line_cells() -> Array[Vector2i]:
	if _pending_charged_shot.is_empty():
		return []
	var cells: Array[Vector2i] = _pending_charged_shot["cells"]
	return cells.duplicate()


## Computes the open cells along the ray from the knight through target, extended to
## CHARGED_CONE_RANGE or the first blocking cell (ignoring enemies, since they move first).
func get_charged_line_toward(target: Vector2i) -> Array[Vector2i]:
	var delta := target - _player.cell
	if delta == Vector2i.ZERO:
		return []
	var traced := _trace_charged_line(_player.cell, delta)
	return traced["cells"]


## Commits a delayed Charged Shot straight along the knight's facing.
func try_charged_shot() -> bool:
	if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
		return false
	return _commit_charged_along_delta(Facing.offset(_player.facing))


## Commits a delayed Charged Shot along the ray through target inside the charged cone.
## Ends the turn immediately, lets enemies act, and then resolves the shot along the committed line.
## Hits the first live enemy still on the line for CHARGED_SHOT_DAMAGE (no piercing), or misses
## without enemy damage if none is there.
func try_charged_shot_at(target: Vector2i) -> bool:
	if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
		return false
	if (
		not _grid.is_in_bounds(target)
		or not is_cell_in_cone(
			_player.cell,
			_player.facing,
			target,
			CombatConfig.CHARGED_CONE_RANGE,
			CombatConfig.CHARGED_CONE_HALF_ANGLE_DEG
		)
	):
		return false
	return _commit_charged_along_delta(target - _player.cell)


func _commit_charged_along_delta(delta: Vector2i) -> bool:
	var origin := _player.cell
	var facing := _player.facing
	var traced := _trace_charged_line(origin, delta)
	var line_cells: Array[Vector2i] = traced["cells"]
	var damage := CombatConfig.CHARGED_SHOT_DAMAGE
	_pending_charged_shot = {
		"origin": origin,
		"facing": facing,
		"cells": line_cells,
		"stop_cell": traced["stop_cell"],
		"stop_reason": traced["stop_reason"],
		"crate_cell": traced["crate_cell"],
		"damage": damage,
	}
	charged_shot_committed.emit(line_cells.duplicate())
	_turns.actors_finished.connect(_on_actors_finished, Object.CONNECT_ONE_SHOT)
	var submitted := _turns.submit_action(
		TurnAction.ranged(
			{
				CELLS: line_cells.duplicate(),
				DAMAGE: damage,
				TurnAction.ENDS_TURN: true,
			}
		)
	)
	if not submitted:
		if _turns.actors_finished.is_connected(_on_actors_finished):
			_turns.actors_finished.disconnect(_on_actors_finished)
		_pending_charged_shot.clear()
		return false
	return true


func _trace_charged_line(origin: Vector2i, delta: Vector2i) -> Dictionary:
	var max_range := CombatConfig.CHARGED_CONE_RANGE
	var max_dist_sq := max_range * max_range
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
			crate_cell = probe
			break
		path.append(probe)
		stop_cell = probe

	return {
		"cells": path,
		"stop_cell": stop_cell,
		"stop_reason": stop_reason,
		"crate_cell": crate_cell,
	}


func _on_actors_finished(_turn: int) -> void:
	if _pending_charged_shot.is_empty():
		return
	var pending := _pending_charged_shot
	_pending_charged_shot = {}
	if can_resolve_charged.is_valid() and not bool(can_resolve_charged.call()):
		return
	var origin: Vector2i = pending["origin"]
	var facing: Facing.Dir = pending["facing"]
	var line_cells: Array[Vector2i] = pending["cells"]
	var damage: int = pending["damage"]
	var resolved_path: Array[Vector2i] = []
	var hit_target: DamageableEntity = null
	var stop_cell: Vector2i = pending["stop_cell"]
	var stop_reason: RangedStop = pending["stop_reason"]
	for cell in line_cells:
		resolved_path.append(cell)
		var target := _first_alive_target_at(cell)
		if target != null:
			hit_target = target
			stop_cell = cell
			stop_reason = RangedStop.ENTITY
			break
	if hit_target != null:
		hit_target.take_damage(damage)
		ranged_hit.emit(hit_target)
	elif pending["crate_cell"] != _NO_CELL:
		_damage_crate_at(pending["crate_cell"], damage)
	last_ranged_origin = origin
	last_ranged_facing = facing
	charged_shot_released.emit()
	noise_emitted.emit(origin, CombatConfig.RANGED_NOISE_LOUDNESS)
	ranged_resolved.emit(resolved_path, stop_cell, stop_reason, hit_target, damage)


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
