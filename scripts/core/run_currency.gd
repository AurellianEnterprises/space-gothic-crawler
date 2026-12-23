class_name RunCurrency
extends RefCounted
## Tracks kill currency earned during one run.
##
## Watches live DamageableEntity instances and awards kill currency for their tier
## (scaled by rank for Elites) only when their `died` signal fires. Removing or freeing
## an enemy without `died` (such as sanctification or leaving a floor) awards nothing.

## Emitted whenever the run's kill currency total changes.
signal total_changed(total: int)

var total: int = 0

## Maps entity instance ID -> { "ref": WeakRef, "callback": Callable }.
var _watched: Dictionary[int, Dictionary] = {}


## Starts watching a live entity so its death awards its tier's currency once.
## Returns false if the entity is null, already dead, or already watched.
func watch(
	entity: DamageableEntity,
	tier: RewardConfig.Tier = RewardConfig.Tier.NORMAL
) -> bool:
	if entity == null or not entity.is_alive():
		return false
	var id := entity.get_instance_id()
	if _watched.has(id):
		return false
	var amount := RewardConfig.value_for(tier)
	if tier == RewardConfig.Tier.ELITE and entity is Elite:
		amount = RewardConfig.elite_value_for_rank(entity.rank)
	elif entity is Miniboss and entity.guards_currency:
		amount += RewardConfig.CURRENCY_MINIBOSS_BONUS
	var callback := _on_entity_died.bind(id, amount)
	_watched[id] = {
		"ref": weakref(entity),
		"callback": callback,
	}
	entity.died.connect(callback, Object.CONNECT_ONE_SHOT)
	return true


## Stops watching an entity so later death or removal awards nothing.
func unwatch(entity: DamageableEntity) -> void:
	if entity == null:
		return
	var id := entity.get_instance_id()
	if not _watched.has(id):
		return
	var entry: Dictionary = _watched[id]
	_watched.erase(id)
	var callback: Callable = entry["callback"]
	if entity.died.is_connected(callback):
		entity.died.disconnect(callback)


## Disconnects all watched entities and resets the run total to zero.
func reset() -> void:
	for entry: Dictionary in _watched.values():
		var entity := (entry["ref"] as WeakRef).get_ref() as DamageableEntity
		var callback: Callable = entry["callback"]
		if entity != null and entity.died.is_connected(callback):
			entity.died.disconnect(callback)
	_watched.clear()
	if total != 0:
		total = 0
		total_changed.emit(total)


func spend(amount: int) -> bool:
	if amount < 0 or amount > total:
		return false
	total -= amount
	total_changed.emit(total)
	return true


## Adds non-kill currency rewards (such as treasure chests) and notifies listeners.
func add(amount: int) -> bool:
	if amount <= 0:
		return false
	total += amount
	total_changed.emit(total)
	return true


## Replaces the run total when restoring a saved run and notifies listeners if it changed.
func set_total(amount: int) -> bool:
	if amount < 0:
		return false
	if total != amount:
		total = amount
		total_changed.emit(total)
	return true


func _on_entity_died(entity_id: int, amount: int) -> void:
	if not _watched.has(entity_id):
		return
	_watched.erase(entity_id)
	if amount <= 0:
		return
	total += amount
	total_changed.emit(total)
