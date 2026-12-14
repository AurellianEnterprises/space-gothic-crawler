class_name UpgradeTable
extends RefCounted

enum State { LOCKED, OPEN, USED }

var state := State.LOCKED
var _upgrades: RunUpgrades
var _basket: Array[StringName] = []


func _init(upgrades: RunUpgrades) -> void:
	_upgrades = upgrades


func unlock() -> bool:
	if state != State.LOCKED:
		return false
	state = State.OPEN
	return true


func add(id: StringName) -> bool:
	if state != State.OPEN or _upgrades.is_maxed(id, _basket.count(id)):
		return false
	_basket.append(id)
	return true


func remove(id: StringName) -> bool:
	if state != State.OPEN or not _basket.has(id):
		return false
	_basket.erase(id)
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
	state = State.USED
	if not currency.spend(price):
		state = State.OPEN
		return false
	_upgrades.apply_purchase(_basket)
	_basket.clear()
	return true
