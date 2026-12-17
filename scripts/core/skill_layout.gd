class_name SkillLayout
extends RefCounted
## The skill tree layout for the current run. Each run shuffles picks between the tree slots
## of their own branch and tier. The slots keep their connections (owner decision on #198,
## option A), so a pick needs whichever picks sit in the slots above its own slot.
##
## An empty layout is the default one from UpgradeConfig. Main sets the layout at the start
## of a run and when a save is restored.

const STREAM := &"skill_shuffle"

## Pick id -> tree position for this run. Empty means the default layout.
static var _positions: Dictionary[StringName, Vector2i] = {}


## A new shuffled layout drawn from rng. Same rng state, same layout.
static func shuffled(rng: RandomNumberGenerator) -> Dictionary[StringName, Vector2i]:
	var result: Dictionary[StringName, Vector2i] = {}
	for group: Array[StringName] in _groups():
		var slots: Array[Vector2i] = []
		for id in group:
			slots.append(UpgradeConfig.definitions[id].tree_position)
		# Fisher-Yates with the seeded generator.
		for i in range(slots.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var swap := slots[i]
			slots[i] = slots[j]
			slots[j] = swap
		for i in group.size():
			result[group[i]] = slots[i]
	return result


## Uses positions for this run. An empty dictionary restores the default layout.
static func apply(positions: Dictionary[StringName, Vector2i]) -> void:
	_positions = positions.duplicate()


static func reset() -> void:
	_positions = {}


## The positions in use, one per pick (the defaults when nothing is applied).
static func current() -> Dictionary[StringName, Vector2i]:
	var result: Dictionary[StringName, Vector2i] = {}
	for id in UpgradeConfig.definitions:
		result[id] = position_of(id)
	return result


static func position_of(id: StringName) -> Vector2i:
	if _positions.has(id):
		return _positions[id]
	return UpgradeConfig.definitions[id].tree_position


## The picks id needs this run: the picks now in the slots that id's slot hangs from.
static func requires_of(id: StringName) -> Array[StringName]:
	var slot := position_of(id)
	var occupant := _default_occupant(slot)
	var result: Array[StringName] = []
	if occupant == &"":
		return result
	for required in UpgradeConfig.definitions[occupant].requires:
		var at := _current_occupant(UpgradeConfig.definitions[required].tree_position)
		if at != &"":
			result.append(at)
	return result


## Pick ids in tree order: each slot in UpgradeConfig order, holding its pick for this run.
## Every pick still comes after its prerequisites.
static func ordered_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id in UpgradeConfig.definitions:
		var at := _current_occupant(UpgradeConfig.definitions[id].tree_position)
		result.append(at if at != &"" else id)
	return result


## Whether positions is a full layout that only moves picks within their branch and tier.
static func is_valid(positions: Dictionary[StringName, Vector2i]) -> bool:
	if positions.size() != UpgradeConfig.definitions.size():
		return false
	for group: Array[StringName] in _groups():
		var expected: Array[Vector2i] = []
		var actual: Array[Vector2i] = []
		for id in group:
			if not positions.has(id):
				return false
			expected.append(UpgradeConfig.definitions[id].tree_position)
			actual.append(positions[id])
		expected.sort()
		actual.sort()
		if expected != actual:
			return false
	return true


## Picks grouped by branch and tier (tree row), in UpgradeConfig order.
static func _groups() -> Array[Array]:
	var by_key: Dictionary[Vector2i, Array] = {}
	var keys: Array[Vector2i] = []
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		var key := Vector2i(int(def.branch), def.tree_position.y)
		if not by_key.has(key):
			var group: Array[StringName] = []
			by_key[key] = group
			keys.append(key)
		by_key[key].append(def.id)
	var result: Array[Array] = []
	for key in keys:
		result.append(by_key[key])
	return result


static func _default_occupant(slot: Vector2i) -> StringName:
	for def: UpgradeDef in UpgradeConfig.definitions.values():
		if def.tree_position == slot:
			return def.id
	return &""


static func _current_occupant(slot: Vector2i) -> StringName:
	for id in UpgradeConfig.definitions:
		if position_of(id) == slot:
			return id
	return &""
