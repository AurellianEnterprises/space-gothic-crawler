class_name CombatConfig
extends RefCounted
## The one place for starting combat and health balance values (v0, tune later).
##
## Owner-approved starting balance from issue #13.

# --- Streak difficulty ---

const MAX_STREAK_DIFFICULTY := 7
const EARLY_SAFE_MAX_FLOOR := 2
const STREAK_EARLY_CHANCE_STEP := 0.12
const STREAK_EARLY_CHANCE_MAX := 0.72
const STREAK_EXTRA_RANGED_CHANCE_STEP := 0.10
const STREAK_EXTRA_RUSH_CHANCE_STEP := 0.08


static func difficulty_for_streak(streak: int) -> int:
	return clampi(streak, 0, MAX_STREAK_DIFFICULTY)


static func early_spawn_chance(first_floor: int, floor_index: int, difficulty: int) -> float:
	var capped := difficulty_for_streak(difficulty)
	var gap := first_floor - floor_index
	if capped <= 0 or gap <= 0 or capped < gap:
		return 0.0
	return minf(float(capped - gap + 1) * STREAK_EARLY_CHANCE_STEP, STREAK_EARLY_CHANCE_MAX)


static func can_spawn_carrier(floor_index: int, difficulty: int = 0) -> bool:
	return (
		floor_index >= CARRIER_FIRST_FLOOR
		or early_spawn_chance(CARRIER_FIRST_FLOOR, floor_index, difficulty) > 0.0
	)


static func can_spawn_elite(floor_index: int, difficulty: int = 0) -> bool:
	return (
		floor_index >= ELITE_FIRST_FLOOR
		or early_spawn_chance(ELITE_FIRST_FLOOR, floor_index, difficulty) > 0.0
	)


# --- Elite ---

const ELITE_FIRST_FLOOR := 4
const ELITE_HP := 8

const SLOW_SWIPE_FIRST_FLOOR := 6
const SLOW_SWIPE_HP := 8
const SLOW_SWIPE_RESISTANCE := 1
const SLOW_SWIPE_DAMAGE_HALF_HEARTS := 1
const SLOW_SWIPE_MOVE_EVERY_N_TURNS := 2

# --- Carrier ---

const CARRIER_FIRST_FLOOR := 5
const CARRIER_HP := 4
const CARRIER_BURST_HALF_HEARTS := 2
const ACID_TURNS := 3

# --- Electric floor ---

const HAZARD_OFF_TURNS := 2
const HAZARD_WARN_TURNS := 1
const HAZARD_ON_TURNS := 1
const HAZARD_DAMAGE_HALF_HEARTS := 1
const HAZARD_ENEMY_DAMAGE := 1

# --- Player attacks ---

const DASH_COOLDOWN_TURNS := 4

const SHOVE_DISTANCE := 1
const SHOVE_COOLDOWN_TURNS := 3
const SHOVE_CANCELS_WARNING := true

## Base melee arc damage.
const MELEE_DAMAGE: int = 4

## Base ranged shot deals 25% of melee damage (MELEE_DAMAGE / 4 = 1).
const RANGED_DAMAGE_DIVISOR: int = 4
@warning_ignore("integer_division")
const RANGED_DAMAGE: int = MELEE_DAMAGE / RANGED_DAMAGE_DIVISOR

## Maximum range (in grid cells) and half-angle (degrees) of the ranged aiming cone.
const RANGED_CONE_RANGE := 5
const RANGED_CONE_HALF_ANGLE_DEG := 45

## Loudness (in grid cells) of the noise event emitted when firing a ranged shot.
## Melee attacks are silent and emit no noise event.
const DOOR_BREAK_NOISE := 8
const CLOSED_DOOR_NOISE_REDUCTION := 2
## Extra cells of noise hearing range for ranged units, applied before door reduction.
const RANGED_UNIT_NOISE_HEARING_BONUS := 2
const DOOR_TOGGLE_NOISE := ceili(DOOR_BREAK_NOISE * 0.25)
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

## Maximum extra steps a herding basic demon may take over its direct route to the knight.
## -1 means no cap (always herd when a route exists).
const HERD_MAX_EXTRA_STEPS: int = -1

# --- Ranged unit ---
const RANGED_UNIT_HP := 2
const RANGED_UNIT_DAMAGE_HALF_HEARTS := 1
const RANGED_UNIT_RANGE := 5
const RANGED_UNIT_MIN_DISTANCE := 3
const RANGED_FIRST_FLOOR := 3
const RANGED_FLOORS_PER_EXTRA := 3

# --- Diagonal shooter ---
const DIAGONAL_SHOOTER_HP := 2
const DIAGONAL_SHOOTER_DAMAGE_HALF_HEARTS := 1
## Maximum diagonal steps a shot travels.
const DIAGONAL_SHOOTER_RANGE := 5
const DIAGONAL_SHOOTER_FIRST_FLOOR := 6


@warning_ignore("integer_division")
static func ranged_count_for_floor(floor_index: int) -> int:
	if floor_index < RANGED_FIRST_FLOOR:
		return 0
	return 1 + (floor_index - RANGED_FIRST_FLOOR) / RANGED_FLOORS_PER_EXTRA


# --- Grenadier ---
const GRENADIER_HP := 2
const GRENADIER_DAMAGE_HALF_HEARTS := 1
const GRENADIER_RANGE := 5
const GRENADIER_MIN_DISTANCE := 3
const GRENADIER_COOLDOWN_TURNS := 5
const GRENADIER_FIRST_FLOOR := 5
const GRENADIER_FLOORS_PER_EXTRA := 3
const GRENADIER_VACUUM_PULL_RANGE := 2
const GRENADIER_ACID_RADIUS := 2
const GRENADIER_ACID_TILES := 5


@warning_ignore("integer_division")
static func grenadier_count_for_floor(floor_index: int) -> int:
	if floor_index < GRENADIER_FIRST_FLOOR:
		return 0
	return 1 + (floor_index - GRENADIER_FIRST_FLOOR) / GRENADIER_FLOORS_PER_EXTRA


# --- Swarm unit ---

## Swarm unit HP target (1 melee hit or 1 ranged shot).
const SWARM_UNIT_HP: int = 1

## Swarm unit attack damage, in half-heart units.
const SWARM_UNIT_DAMAGE_HALF_HEARTS: int = 1

## Number of swarm units spawned together in one group.
const SWARM_GROUP_SIZE: int = 3

## First floor that spawns swarm groups (floor 1 introduces the basic demon alone).
const SWARM_FIRST_FLOOR: int = 2

## Swarm group count ramp from floor 2: 1 + (floor_index - 2) / 3 -> 1..3 across floors 2..10.
const SWARM_BASE_GROUP_COUNT: int = 1
const SWARM_FLOORS_PER_EXTRA_GROUP: int = 3

# --- Rush crawler ---

## Rush crawler HP target (1 hit of any kind kills it).
const RUSH_CRAWLER_HP: int = 1

## Rush crawler attack damage (adjacent or jump hit), in half-heart units.
const RUSH_CRAWLER_DAMAGE_HALF_HEARTS: int = 1

## Empty walkable tiles between crawler and knight required to pause and jump.
const RUSH_JUMP_GAP: int = 2

## Number of rush crawlers spawned together in one pack.
const RUSH_PACK_SIZE: int = 4

## First floor that spawns a rush crawler pack.
const RUSH_FIRST_FLOOR: int = 4

# --- Miniboss (the Warden) ---

## 3 melee hits or 12 ranged shots.
const MINIBOSS_HP := 12
const MINIBOSS_MOVE_EVERY_N_TURNS := 2
const MINIBOSS_FIRST_FLOOR := 1

## Damage the player takes from elites and minibosses, in half-heart units.
const ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS: int = 2

# --- Final boss ---

## 6 melee hits or 24 ranged shots.
const BOSS_HP := 24
const BOSS_FLOOR := 10
## Its lane reaches from BOSS_LANE_MIN_RANGE to BOSS_LANE_RANGE cells. A knight one cell
## away is never lane-targeted, so flanking it earns a turn while it turns to face you.
const BOSS_LANE_RANGE := 5
const BOSS_LANE_MIN_RANGE := 2
const BOSS_ARC_DAMAGE_HALF_HEARTS := 2
const BOSS_LANE_DAMAGE_HALF_HEARTS := 1

# --- Player health ---

## Player health is stored in half-heart units (1 heart = 2 half-hearts).
const HALF_HEARTS_PER_HEART: int = 2

const PLAYER_ACTION_POINTS := 2
const PLAYER_SHORT_MOVE_RANGE := 2
const PLAYER_DASH_RANGE := 3

## The knight starts with 3 max hearts (= 6 half-hearts).
const PLAYER_STARTING_MAX_HEARTS: int = 3
const PLAYER_STARTING_MAX_HALF_HEARTS: int = PLAYER_STARTING_MAX_HEARTS * HALF_HEARTS_PER_HEART

## Damage the player takes, in half-heart units.
const NORMAL_DEMON_DAMAGE_HALF_HEARTS: int = 1

## Directional defense upgrade reduces frontal hits to 1 half-heart.
const DIRECTIONAL_DEFENSE_FRONTAL_DAMAGE_HALF_HEARTS: int = 1

## Sanctify heals 50% of max hearts, rounded up to whole hearts (3 max -> 2).
const SANCTIFY_HEAL_RATIO: float = 0.5

## Drinking a held healing potion restores 1 whole heart (2 half-hearts).
const POTION_HEAL_HALF_HEARTS: int = HALF_HEARTS_PER_HEART


## Number of basic demons to spawn on a floor (floors 1..10 -> 2, 2, 3, 3, 4, 4, 5, 5, 6, 6).
@warning_ignore("integer_division")
static func basic_demon_count_for_floor(floor_index: int) -> int:
	return BASIC_DEMON_BASE_COUNT + maxi(floor_index - 1, 0) / BASIC_DEMON_FLOORS_PER_EXTRA


## Number of swarm groups to spawn on a floor (floor 1 -> 0; floors 2..10 -> 1, 1, 1, 2, 2, 2, 3, 3, 3).
@warning_ignore("integer_division")
static func swarm_group_count_for_floor(floor_index: int) -> int:
	if floor_index < SWARM_FIRST_FLOOR:
		return 0
	return SWARM_BASE_GROUP_COUNT + (floor_index - SWARM_FIRST_FLOOR) / SWARM_FLOORS_PER_EXTRA_GROUP


## Number of rush crawler packs to spawn on a floor (floors 1..3 -> 0; floors 4..10 -> 1).
static func rush_pack_count_for_floor(floor_index: int) -> int:
	return 1 if floor_index >= RUSH_FIRST_FLOOR else 0
