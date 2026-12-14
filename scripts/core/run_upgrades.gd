class_name RunUpgrades
extends RefCounted

var _levels: Dictionary[StringName, int] = {}
var _health: PlayerHealth


func _init(health: PlayerHealth) -> void:
	_health = health


func level(id: StringName) -> int:
	return _levels.get(id, 0)


func has_requirements(id: StringName) -> bool:
	var def: UpgradeDef = UpgradeConfig.definitions.get(id)
	if def == null or not def.implemented:
		return false
	for req in def.requires:
		if level(req) <= 0:
			return false
	return true


func buyable_defs() -> Array[UpgradeDef]:
	var result: Array[UpgradeDef] = []
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		if has_requirements(def.id):
			result.append(def)
	return result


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
	_health.increase_max(bonus_half_hearts() - before)
