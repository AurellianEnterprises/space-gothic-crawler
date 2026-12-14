class_name PlayerAttacks
extends RefCounted
## Resolves the player's melee and ranged combat slots through TurnManager.
##
## - MELEE hits front-left, front and front-right (never flanks or rear), is
##   silent, and consumes one turn.
## - RANGED fires straight along facing until the first live entity, a blocking
##   cell (wall or closed door), or the grid edge, deals ranged damage,
##   emits a noise event, and consumes one turn.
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

## Emitted when a ranged shot resolves, before TurnManager actor turns run.
signal ranged_resolved(
	path: Array[Vector2i],
	stop_cell: Vector2i,
	stop_reason: RangedStop,
	hit_target: DamageableEntity,
	damage: int
)

var _upgrades: RunUpgrades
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
	_upgrades = upgrades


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


## The three cells struck by melee from `origin` facing `facing`:
## front-left, front, and front-right.
static func melee_cells_for(origin: Vector2i, facing: Facing.Dir) -> Array[Vector2i]:
	return [
		Facing.cell_front_left(origin, facing),
		Facing.cell_front(origin, facing),
		Facing.cell_front_right(origin, facing),
	]


func get_melee_cells() -> Array[Vector2i]:
	return melee_cells_for(_player.cell, _player.facing)


## Executes a silent melee swing across the 3-tile front arc and consumes 1 turn.
## Returns false if called mid-turn.
func try_melee() -> bool:
	if not _turns.is_waiting_for_player():
		return false
	var damage := _upgrades.melee_damage() if _upgrades != null else CombatConfig.MELEE_DAMAGE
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


## Fires a ranged shot straight along facing, emits noise, and consumes 1 turn.
## Stops at the first live entity, blocking cell (wall / closed door), or grid edge.
## Returns false if called mid-turn.
func try_ranged() -> bool:
	if not _turns.is_waiting_for_player():
		return false
	var damage := _upgrades.ranged_damage() if _upgrades != null else CombatConfig.RANGED_DAMAGE
	var step := Facing.offset(_player.facing)
	var path: Array[Vector2i] = []
	var stop_cell := _player.cell
	var stop_reason := RangedStop.NONE
	var hit_target: DamageableEntity = null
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
			hit_target = target
			stop_reason = RangedStop.ENTITY
			break
		probe += step

	var hit_targets: Array[DamageableEntity] = []
	if hit_target != null:
		hit_target.take_damage(damage)
		hit_targets.append(hit_target)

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
