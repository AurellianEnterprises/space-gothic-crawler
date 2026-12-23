class_name RewardConfig
extends RefCounted
## The one place for kill-currency values by enemy tier (v0, tune later).
##
## NORMAL is owner-approved (1). Higher tiers are recorded here as placeholders
## until elite, miniboss and boss enemies exist.

enum Tier {
	NORMAL,
	ELITE,
	MINIBOSS,
	BOSS,
}

## Owner-approved kill currency for normal enemies.
static var NORMAL_KILL_CURRENCY: int = 1
## Owner-approved kill currency for opening a treasure chest.
static var CHEST_KILL_CURRENCY: int = 2
## Placeholder currency a broken crate can drop (see CrateDrops).
static var CRATE_KILL_CURRENCY: int = 1

## Higher-tier kill currency values (ranks 1..3 for elites).
static var ELITE_KILL_CURRENCY: int = 3
static var ELITE_RANK2_KILL_CURRENCY: int = 4
static var ELITE_RANK3_KILL_CURRENCY: int = 5
static var CURRENCY_MINIBOSS_BONUS: int = 5
static var MINIBOSS_KILL_CURRENCY: int = 5
static var BOSS_KILL_CURRENCY: int = 10

## Adaptive currency miniboss director chances and severe-deficit threshold.
static var CURRENCY_MINIBOSS_BASE_CHANCE: float = 0.5
static var CURRENCY_MINIBOSS_MILD_CHANCE: float = 0.75
static var CURRENCY_MINIBOSS_SEVERE_CHANCE: float = 1.0
## Deficit strictly above this share of the cheapest upgrade's price guarantees the room.
static var CURRENCY_MINIBOSS_SEVERE_DEFICIT_RATIO: float = 0.5


## Returns the kill-currency value awarded when an enemy of `tier` dies.
static func value_for(tier: Tier) -> int:
	match tier:
		Tier.NORMAL:
			return NORMAL_KILL_CURRENCY
		Tier.ELITE:
			return ELITE_KILL_CURRENCY
		Tier.MINIBOSS:
			return MINIBOSS_KILL_CURRENCY
		Tier.BOSS:
			return BOSS_KILL_CURRENCY
	return 0


## Returns the kill-currency value for an Elite of `rank` (1..3, clamped to ends).
static func elite_value_for_rank(rank: int) -> int:
	if rank <= 1:
		return ELITE_KILL_CURRENCY
	if rank == 2:
		return ELITE_RANK2_KILL_CURRENCY
	return ELITE_RANK3_KILL_CURRENCY
