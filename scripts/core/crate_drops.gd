class_name CrateDrops
extends RefCounted
## Decides what a broken crate leaves behind.
##
## The roll is a fixed value per crate (run seed, floor and cell hashed with SHA-256),
## not a live RNG stream, so breaking crates never shifts other seeded rolls and a
## reload can't reroll a crate. Placeholder odds: 50% nothing, 25% potion, 25% currency.

enum Drop { NONE, POTION, CURRENCY }

## Percent chances, out of 100. Whatever is left over drops nothing.
const POTION_PERCENT := 25
const CURRENCY_PERCENT := 25


static func roll(run_seed: int, floor_index: int, cell: Vector2i) -> Drop:
	var key := "%d:%d:%d:%d:crate" % [run_seed, floor_index, cell.x, cell.y]
	var value := key.sha256_buffer().decode_u32(0) % 100
	if value < POTION_PERCENT:
		return Drop.POTION
	if value < POTION_PERCENT + CURRENCY_PERCENT:
		return Drop.CURRENCY
	return Drop.NONE
