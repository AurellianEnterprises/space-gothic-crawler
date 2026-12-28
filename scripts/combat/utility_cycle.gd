class_name UtilityCycle
extends RefCounted
## The knight's owned utilities in purchase order, plus which one is equipped.
##
## Shove is always owned and always first, since the knight starts with it. The back button
## in the utility slot shows the entry after the equipped one, wrapping around.

const SHOVE := &"shove"
## Utilities the knight can buy, in the order older saves rebuild them.
const PURCHASABLE: Array[StringName] = [&"freeze", &"lunge"]

var order: Array[StringName] = [SHOVE]
var _index := 0


func reset() -> void:
	order = [SHOVE]
	_index = 0


func size() -> int:
	return order.size()


func equipped() -> StringName:
	return order[_index]


## The utility the back button cycles to next.
func next() -> StringName:
	return order[(_index + 1) % order.size()]


## Equips the next utility in purchase order and returns it.
func cycle() -> StringName:
	_index = (_index + 1) % order.size()
	return equipped()


## Appends a newly bought utility and equips it. Already-owned ids are only equipped.
func add(id: StringName) -> void:
	if not order.has(id):
		order.append(id)
	_index = order.find(id)


## Equips `id` if owned. Returns false (and leaves the cycle unchanged) otherwise.
func select(id: StringName) -> bool:
	var at := order.find(id)
	if at < 0:
		return false
	_index = at
	return true


## Restores a saved purchase order with `equipped_id` in front.
func restore(saved_order: Array[StringName], equipped_id: StringName) -> void:
	order = saved_order.duplicate()
	_index = maxi(0, order.find(equipped_id))


## The slot button icon for a utility id.
static func icon_path(id: StringName) -> String:
	match id:
		&"freeze":
			return FreezeAbility.ICON
		&"lunge":
			return LungeAbility.ICON
	return ShoveAbility.ICON


## The purchase order older saves imply: Shove, then each owned utility in PURCHASABLE order.
static func legacy_order(owned_levels: Dictionary) -> Array[StringName]:
	var result: Array[StringName] = [SHOVE]
	for id: StringName in PURCHASABLE:
		if owned_levels.has(id) or owned_levels.has(String(id)):
			result.append(id)
	return result
