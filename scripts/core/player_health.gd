class_name PlayerHealth
extends RefCounted
## The knight's health, counted in half-hearts.

signal health_changed(current: int, maximum: int)

## Emitted when a hit actually removes health, before `died`.
signal damaged(amount: int)

## Emitted once, when health reaches 0.
signal died

var max_half_hearts: int = CombatConfig.PLAYER_STARTING_MAX_HALF_HEARTS
var half_hearts: int = max_half_hearts

## Upgrade that weakens frontal hits. Off until the run buys Steadfast.
var directional_defense: bool = false


## Restores saved health values without triggering healing or death side effects.
func restore(current: int, maximum: int, has_directional_defense: bool) -> void:
	max_half_hearts = maximum
	half_hearts = clampi(current, 0, maximum)
	directional_defense = has_directional_defense
	health_changed.emit(half_hearts, max_half_hearts)


func increase_max(amount_half_hearts: int) -> void:
	if amount_half_hearts <= 0 or amount_half_hearts % 2 != 0 or not is_alive():
		return
	max_half_hearts += amount_half_hearts
	half_hearts += amount_half_hearts
	health_changed.emit(half_hearts, max_half_hearts)


func is_alive() -> bool:
	return half_hearts > 0


## Applies a hit coming from from_cell and returns the half-hearts actually lost.
## Non-positive amounts, and hits on a dead knight, do nothing.
func take_hit(amount_half_hearts: int, from_cell: Vector2i, player: PlayerState) -> int:
	if amount_half_hearts <= 0 or not is_alive():
		return 0
	var lost := amount_half_hearts
	if directional_defense and is_frontal(from_cell, player):
		lost = mini(lost, CombatConfig.DIRECTIONAL_DEFENSE_FRONTAL_DAMAGE_HALF_HEARTS)
	lost = mini(lost, half_hearts)
	half_hearts -= lost
	health_changed.emit(half_hearts, max_half_hearts)
	if lost > 0:
		damaged.emit(lost)
	if not is_alive():
		died.emit()
	return lost


## Restores up to amount_half_hearts and returns the half-hearts actually gained.
## Never goes above the maximum, and can't revive a dead knight.
func heal(amount_half_hearts: int) -> int:
	if amount_half_hearts <= 0 or not is_alive():
		return 0
	var gained := mini(amount_half_hearts, max_half_hearts - half_hearts)
	if gained > 0:
		half_hearts += gained
		health_changed.emit(half_hearts, max_half_hearts)
	return gained


## A hit is frontal when it comes from the front, front-left or front-right cell.
static func is_frontal(from_cell: Vector2i, player: PlayerState) -> bool:
	return from_cell in [
		Facing.cell_front_left(player.cell, player.facing),
		Facing.cell_front(player.cell, player.facing),
		Facing.cell_front_right(player.cell, player.facing),
	]
