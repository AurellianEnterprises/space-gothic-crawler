class_name SkillTree
extends RefCounted
## The prerequisite rules for the picks in UpgradeConfig. Holds no state: callers pass in
## the owned levels, keyed by pick id, and the basket of picks not yet paid for.


## Picks that can be bought right now, in UpgradeConfig order.
static func reachable(owned: Dictionary[StringName, int]) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in UpgradeConfig.definitions:
		if is_buyable(id, owned):
			result.append(id)
	return result


## Whether one more level of id can join the basket. Picks already in the basket count
## toward both prerequisites and the level cap.
static func is_buyable(
	id: StringName, owned: Dictionary[StringName, int], basket: Array[StringName] = []
) -> bool:
	var def: UpgradeDef = UpgradeConfig.definitions.get(id)
	if def == null or not def.implemented or _level(id, owned, basket) >= def.max_level:
		return false
	for required in def.requires:
		if _level(required, owned, basket) < 1:
			return false
	return true


## Picks that list id as a direct prerequisite, including unimplemented ones.
static func children(id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		if def.requires.has(id):
			result.append(def.id)
	return result


static func _level(
	id: StringName, owned: Dictionary[StringName, int], basket: Array[StringName]
) -> int:
	return owned.get(id, 0) + basket.count(id)
