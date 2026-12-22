class_name LungeAbility
extends UtilityAbility
## Utility ability: steps up to 2 tiles forward, stopping before blockers,
## and hits the first live enemy directly ahead for melee damage.

signal lunged(
	origin: Vector2i,
	destination: Vector2i,
	hit_target: DamageableEntity,
	hit_cell: Vector2i,
	damage: int
)

const RANGE := 2
const COOLDOWN := 3
const ICON := "res://assets/placeholder/button_utility_lunge_placeholder.svg"

var _upgrades: RunUpgrades
var _turns: TurnManager
var _step_handler: Callable


func _init(
	upgrades: RunUpgrades = null,
	turns: TurnManager = null,
	step_handler: Callable = Callable()
) -> void:
	_upgrades = upgrades
	_turns = turns
	_step_handler = step_handler
	id = &"lunge"
	icon_path = ICON
	cooldown_turns = COOLDOWN


func use(grid: GridMapData, player: PlayerState, targets: Array[DamageableEntity]) -> bool:
	var origin := player.cell
	var step := Facing.offset(player.facing)
	var walked: Array[Vector2i] = []
	var stopped_by_step := false

	for _i in RANGE:
		var next := player.cell + step
		if not _can_enter(grid, next, targets):
			break
		player.cell = next
		walked.append(next)
		if _step_handler.is_valid() and not bool(_step_handler.call(next)):
			stopped_by_step = true
			break

	var hit_cell := Facing.cell_front(player.cell, player.facing)
	var hit_target: DamageableEntity = null
	if not stopped_by_step:
		hit_target = _first_alive_target_at(hit_cell, targets)

	if walked.is_empty() and hit_target == null:
		return false

	var damage := _upgrades.melee_damage() if _upgrades != null else CombatConfig.MELEE_DAMAGE
	if hit_target != null:
		hit_target.take_damage(damage)

	lunged.emit(origin, player.cell, hit_target, hit_cell, damage)
	return true


func _can_enter(grid: GridMapData, cell: Vector2i, targets: Array[DamageableEntity]) -> bool:
	if not grid.is_walkable(cell) or grid.cover.has(cell):
		return false
	if _first_alive_target_at(cell, targets) != null:
		return false
	if _turns != null:
		for actor in _turns.get_actors():
			if actor.has_method(&"blocks_cell") and actor.call(&"blocks_cell", cell):
				return false
	return true


func _first_alive_target_at(cell: Vector2i, targets: Array[DamageableEntity]) -> DamageableEntity:
	for target in targets:
		if target.is_alive() and target.cell == cell:
			return target
	return null
