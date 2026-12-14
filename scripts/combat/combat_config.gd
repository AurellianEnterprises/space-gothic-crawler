class_name CombatConfig
extends RefCounted
## The one place for starting combat and health balance values (v0, tune later).
##
## Owner-approved starting balance from issue #13. Constants in the "For later
## issues" section are recorded here so upcoming systems share one config file,
## and are not yet wired to gameplay logic.

# --- Player attacks ---

## Base melee arc damage.
const MELEE_DAMAGE: int = 4

## Base ranged shot deals 25% of melee damage (MELEE_DAMAGE / 4 = 1).
const RANGED_DAMAGE_DIVISOR: int = 4
@warning_ignore("integer_division")
const RANGED_DAMAGE: int = MELEE_DAMAGE / RANGED_DAMAGE_DIVISOR

## Loudness (in grid cells) of the noise event emitted when firing a ranged shot.
## Melee attacks are silent and emit no noise event.
const RANGED_NOISE_LOUDNESS: int = 8

# --- Training dummy ---

## Starting HP of a training dummy (2 melee hits or 8 ranged shots).
const DUMMY_HP: int = 8

## Player turns available to dodge a telegraphed attack.
const DEFAULT_WARNING_TURNS := 1

# --- Basic demon ---

## Basic demon HP target (1 melee hit or 4 ranged shots).
const BASIC_DEMON_HP: int = 4

## Basic demon spawn count ramp: 2 + (floor_index - 1) / 2 -> 2..6 across floors 1..10.
const BASIC_DEMON_BASE_COUNT: int = 2
const BASIC_DEMON_FLOORS_PER_EXTRA: int = 2

# --- Player health ---

## Player health is stored in half-heart units (1 heart = 2 half-hearts).
const HALF_HEARTS_PER_HEART: int = 2

## The knight starts with 3 max hearts (= 6 half-hearts).
const PLAYER_STARTING_MAX_HEARTS: int = 3
const PLAYER_STARTING_MAX_HALF_HEARTS: int = PLAYER_STARTING_MAX_HEARTS * HALF_HEARTS_PER_HEART

## Damage the player takes, in half-heart units.
const NORMAL_DEMON_DAMAGE_HALF_HEARTS: int = 1

## Directional defense upgrade reduces frontal hits to 1 half-heart.
const DIRECTIONAL_DEFENSE_FRONTAL_DAMAGE_HALF_HEARTS: int = 1

# --- For later issues (recorded now, not implemented yet) ---

## Damage the player takes from elites and minibosses, in half-heart units.
const ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS: int = 2

## Sanctify heals 50% of max hearts, rounded up to whole hearts (3 max -> 2).
const SANCTIFY_HEAL_RATIO: float = 0.5


## Number of basic demons to spawn on a floor (floors 1..10 -> 2, 2, 3, 3, 4, 4, 5, 5, 6, 6).
@warning_ignore("integer_division")
static func basic_demon_count_for_floor(floor_index: int) -> int:
	return BASIC_DEMON_BASE_COUNT + maxi(floor_index - 1, 0) / BASIC_DEMON_FLOORS_PER_EXTRA
