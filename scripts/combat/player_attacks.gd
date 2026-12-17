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

## Emitted when an attack makes noise (ranged shots only; melee is silent).
signal noise_emitted(cell: Vector2i, loudness: int)

## Emitted when a melee swing resolves, before TurnManager actor turns run.
signal melee_resolved(cells: Array[Vector2i], hit_targets: Array[DamageableEntity], damage: int)

signal ranged_hit(target: DamageableEntity)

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


## Fires a ranged shot straight along facing and emits noise.
## Stops at the first live entity (second with Piercing Shot), blocking cell (wall / closed door), or grid edge.
## Returns false if called mid-turn.
func try_ranged() -> bool:
	if _turns.attacked_this_turn or not _turns.is_waiting_for_player():
		return false
	var damage := _turns.upgrades.ranged_damage() if _turns.upgrades != null else CombatConfig.RANGED_DAMAGE
	var step := Facing.offset(_player.facing)
	var path: Array[Vector2i] = []
	var stop_cell := _player.cell
	var stop_reason := RangedStop.NONE
	var hit_targets: Array[DamageableEntity] = []
	var piercing := _turns.upgrades != null and _turns.upgrades.level(&"piercing_shot") > 0
	var probe := _player.cell + step
	while _grid.is_in_bounds(probe):
		if _is_blocking_cell(probe):
			stop_cell = probe
			stop_reason = RangedStop.BLOCKING_CELL
			break
		path.append(probe)
		stop_cell = probe
		var target := _first_alive_target_at(probe)
		if target != null:
			hit_targets.append(target)
			if not piercing or hit_targets.size() == 2:
				stop_reason = RangedStop.ENTITY
				break
		probe += step

	for hit in hit_targets:
		hit.take_damage(damage)
		ranged_hit.emit(hit)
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


func _is_blocking_cell(cell: Vector2i) -> bool:
	var cell_type := _grid.get_cell(cell)
	return cell_type == GridMapData.Cell.WALL or cell_type == GridMapData.Cell.DOOR_CLOSED


func _first_alive_target_at(cell: Vector2i) -> DamageableEntity:
	for target in _targets:
		if target.is_alive() and target.cell == cell:
			return target
	return null
