class_name RunUpgrades
extends RefCounted

## Emitted once after a confirmed non-empty basket is applied.
signal purchased(basket: Array[StringName])

var _levels: Dictionary[StringName, int] = {}
var _health: PlayerHealth


func _init(health: PlayerHealth) -> void:
	_health = health


func level(id: StringName) -> int:
	return _levels.get(id, 0)


## Copy of the levels owned this run, for the SkillTree rules.
func owned_levels() -> Dictionary[StringName, int]:
	return _levels.duplicate()


## Replaces owned upgrade levels when restoring a saved run.
## Derived stats read _levels dynamically; PlayerHealth is restored from the snapshot directly.
func restore_levels(levels: Dictionary[StringName, int]) -> void:
	_levels.clear()
	for id: StringName in levels:
		if levels[id] > 0:
			_levels[id] = levels[id]


func clear_purchases() -> void:
	var base_max := _health.max_half_hearts - bonus_half_hearts()
	_levels.clear()
	_health.restore(_health.half_hearts, base_max, false)


func is_maxed(id: StringName, pending := 0) -> bool:
	var def: UpgradeDef = UpgradeConfig.definitions.get(id)
	return def == null or level(id) + pending >= def.max_level


## Returns -1 when there is no next level.
func cost_of_next(id: StringName, pending := 0) -> int:
	if is_maxed(id, pending):
		return -1
	return UpgradeConfig.definitions[id].base_cost + UpgradeConfig.COST_STEP_PER_PURCHASE * (level(id) + pending)


func bonus_half_hearts() -> int:
	return _bonus(UpgradeDef.Effect.HALF_HEARTS)


func melee_damage() -> int:
	return CombatConfig.MELEE_DAMAGE + _bonus(UpgradeDef.Effect.MELEE)


func ranged_damage() -> int:
	return CombatConfig.RANGED_DAMAGE + _bonus(UpgradeDef.Effect.RANGED)


## Player turns shove needs to recharge, never below 1.
func shove_cooldown_turns() -> int:
	return maxi(1, CombatConfig.SHOVE_COOLDOWN_TURNS - _bonus(UpgradeDef.Effect.SHOVE_COOLDOWN))


func _bonus(effect: UpgradeDef.Effect) -> int:
	var result := 0
	for id in _levels:
		var def := UpgradeConfig.definitions[id]
		if def.effect == effect:
			result += def.amount * level(id)
	return result


## Called by UpgradeTable only after payment.
func apply_purchase(basket: Array[StringName]) -> void:
	var before := bonus_half_hearts()
	for id in basket:
		_levels[id] = level(id) + 1
	if _bonus(UpgradeDef.Effect.DIRECTIONAL_DEFENSE) > 0:
		_health.directional_defense = true
	_health.increase_max(bonus_half_hearts() - before)
	if not basket.is_empty():
		purchased.emit(basket.duplicate())
