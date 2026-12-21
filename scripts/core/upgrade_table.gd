class_name UpgradeTable
extends RefCounted

enum State { LOCKED, OPEN, USED }

signal respecced

var state := State.LOCKED
var respec_used := false
var _confirming := false
var _upgrades: RunUpgrades
var _basket: Array[StringName] = []


func _init(upgrades: RunUpgrades) -> void:
	_upgrades = upgrades


func unlock() -> bool:
	if state != State.LOCKED:
		return false
	state = State.OPEN
	return true


func offers_respec() -> bool:
	return state == State.USED and not respec_used and not _confirming


func respec_cost() -> int:
	return UpgradeConfig.RESPEC_COST


func respec(currency: RunCurrency) -> bool:
	if not offers_respec():
		return false
	# Reserve this floor's use before spend emits total_changed.
	respec_used = true
	if not currency.spend(respec_cost()):
		respec_used = false
		return false
	_upgrades.clear_purchases()
	state = State.OPEN
	respecced.emit()
	return true


func can_open(player_cell: Vector2i, facing: Facing.Dir, table_cell: Vector2i) -> bool:
	if state != State.OPEN and not offers_respec():
		return false
	return player_cell == table_cell or Facing.cell_front(player_cell, facing) == table_cell


func pending_count(id: StringName) -> int:
	return _basket.count(id)


func owned_levels() -> Dictionary[StringName, int]:
	return _upgrades.owned_levels()


func basket() -> Array[StringName]:
	return _basket.duplicate()


func cost_of_next(id: StringName) -> int:
	return _upgrades.cost_of_next(id, _basket.count(id))


## Snapshot for the UI, without exposing UpgradeConfig directly: every pick that can be added
## now, plus those already in the basket. Changing the basket can add or remove rows.
func rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var levels := _upgrades.owned_levels()
	for id in SkillLayout.ordered_ids():
		var def: UpgradeDef = UpgradeConfig.definitions[id]
		var pending := _basket.count(def.id)
		var buyable := SkillTree.is_buyable(def.id, levels, _basket)
		if not buyable and pending == 0:
			continue
		var owned := _upgrades.level(def.id)
		result.append({
			"id": def.id,
			"icon_path": def.icon_path,
			"owned": owned,
			"pending": pending,
			"max_level": def.max_level,
			"next_cost": _upgrades.cost_of_next(def.id, pending),
			"can_add": state == State.OPEN and buyable,
			"can_remove": state == State.OPEN and pending > 0,
		})
	return result


func add(id: StringName) -> bool:
	if state != State.OPEN or not SkillTree.is_buyable(id, _upgrades.owned_levels(), _basket):
		return false
	_basket.append(id)
	return true


## Takes back the newest copy of id, plus any picks that no longer have their prerequisites.
func remove(id: StringName) -> bool:
	if state != State.OPEN or not _basket.has(id):
		return false
	_basket.remove_at(_basket.rfind(id))
	var levels := _upgrades.owned_levels()
	var kept: Array[StringName] = []
	for pick in _basket:
		if SkillTree.is_buyable(pick, levels, kept):
			kept.append(pick)
	_basket = kept
	return true


func cancel() -> void:
	if state == State.OPEN:
		_basket.clear()


func total_cost() -> int:
	var total := 0
	var pending: Dictionary[StringName, int] = {}
	for id in _basket:
		var count: int = pending.get(id, 0)
		var price := _upgrades.cost_of_next(id, count)
		if price < 0:
			return -1
		total += price
		pending[id] = count + 1
	return total


func can_confirm(available: int) -> bool:
	var price := total_cost()
	return state == State.OPEN and price > 0 and available >= price


func confirm(currency: RunCurrency) -> bool:
	var price := total_cost()
	if state != State.OPEN or price <= 0:
		return false
	# Close before spend emits total_changed so listeners cannot confirm twice.
	_confirming = true
	state = State.USED
	if not currency.spend(price):
		_confirming = false
		state = State.OPEN
		return false
	_upgrades.apply_purchase(_basket)
	_basket.clear()
	_confirming = false
	return true
