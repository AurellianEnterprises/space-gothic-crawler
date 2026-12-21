class_name DamageableEntity
extends RefCounted
## Minimal damageable target (such as a training dummy) occupying a grid cell.

## Emitted when the entity loses HP. `amount` is actual HP lost.
signal damaged(amount: int, remaining_hp: int)

## Emitted once when HP reaches 0.
signal died
signal frozen_turn_skipped

var cell: Vector2i
var frozen_turns := 0
var shove_immune := false
var max_hp: int
var hp: int


func _init(start_cell: Vector2i, starting_hp: int = CombatConfig.DUMMY_HP) -> void:
	cell = start_cell
	max_hp = maxi(starting_hp, 0)
	hp = max_hp


func on_shoved() -> void:
	pass


func is_alive() -> bool:
	return hp > 0


## Applies up to `amount` damage and returns the actual HP lost.
## Non-positive amounts or hits on an already-dead entity do nothing.
func take_damage(amount: int) -> int:
	if amount <= 0 or not is_alive():
		return 0
	var applied := mini(amount, hp)
	hp -= applied
	damaged.emit(applied, hp)
	if hp == 0:
		died.emit()
	return applied
