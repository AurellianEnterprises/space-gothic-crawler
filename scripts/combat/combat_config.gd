class_name CombatConfig
extends RefCounted
## The one place for starting combat and health balance values (v0, tune later).
##
## Owner-approved starting balance from issue #13.

# --- Streak difficulty ---

const MAX_STREAK_DIFFICULTY := 7
static var EARLY_SAFE_MAX_FLOOR: int = 2
static var STREAK_EARLY_CHANCE_STEP: float = 0.12
static var STREAK_EARLY_CHANCE_MAX: float = 0.72
static var STREAK_EXTRA_RANGED_CHANCE_STEP: float = 0.10
static var STREAK_EXTRA_RUSH_CHANCE_STEP: float = 0.08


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

static var ELITE_FIRST_FLOOR: int = 4
static var ELITE_RANK2_FIRST_FLOOR: int = 6
static var ELITE_RANK3_FIRST_FLOOR: int = 8
static var ELITE_HP: int = 8
static var ELITE_HP_PER_RANK: int = 2


static func elite_hp_for_rank(rank: int) -> int:
	return ELITE_HP + maxi(rank - 1, 0) * ELITE_HP_PER_RANK


static func elite_rank_first_floor(rank: int, difficulty: int = 0) -> int:
	if rank <= 1:
		return ELITE_FIRST_FLOOR
	var base := ELITE_RANK2_FIRST_FLOOR if rank == 2 else ELITE_RANK3_FIRST_FLOOR
	var capped := difficulty_for_streak(difficulty)
	return maxi(EARLY_SAFE_MAX_FLOOR + 1, base - capped)

static var SLOW_SWIPE_FIRST_FLOOR: int = 6
static var SLOW_SWIPE_HP: int = 8
static var SLOW_SWIPE_RESISTANCE: int = 1
static var SLOW_SWIPE_DAMAGE_HALF_HEARTS: int = 1
static var SLOW_SWIPE_MOVE_EVERY_N_TURNS: int = 2

# --- Carrier ---

static var CARRIER_FIRST_FLOOR: int = 5
static var CARRIER_HP: int = 4
static var CARRIER_BURST_HALF_HEARTS: int = 2
static var ACID_TURNS: int = 3

# --- Electric floor ---

static var HAZARD_OFF_TURNS: int = 2
static var HAZARD_WARN_TURNS: int = 1
static var HAZARD_ON_TURNS: int = 1
static var HAZARD_DAMAGE_HALF_HEARTS: int = 1
static var HAZARD_ENEMY_DAMAGE: int = 1

# --- Destructible crates ---

## Base melee hits needed to break a crate. Crate HP is kept in half-points
## (2 half-points per knight-damage point) so 1.5x enemy damage stays exact.
const CRATE_HP_IN_MELEE_HITS: int = 2
## Enemy attacks deal damage_half_hearts * ENEMY_CRATE_DAMAGE_NUMERATOR half-points (3/2 = 1.5x).
static var ENEMY_CRATE_DAMAGE_NUMERATOR: int = 3


## Maximum crate HP in half-points (base: 2 * 4 * 2 = 16).
static func crate_max_half_points() -> int:
	return CRATE_HP_IN_MELEE_HITS * MELEE_DAMAGE * 2


## Crate damage in half-points for an enemy attack dealing `damage_half_hearts` to the knight.
static func enemy_crate_damage_half_points(damage_half_hearts: int) -> int:
	return damage_half_hearts * ENEMY_CRATE_DAMAGE_NUMERATOR

# --- Player attacks ---

static var DASH_COOLDOWN_TURNS: int = 4

static var SHOVE_DISTANCE: int = 1
static var SHOVE_COOLDOWN_TURNS: int = 3
static var SHOVE_CANCELS_WARNING: bool = true

## Base melee arc damage.
static var MELEE_DAMAGE: int = 4

## Base ranged shot deals 25% of melee damage (MELEE_DAMAGE / 4 = 1).
static var RANGED_DAMAGE_DIVISOR: int = 4
@warning_ignore("integer_division")
static var RANGED_DAMAGE: int = MELEE_DAMAGE / RANGED_DAMAGE_DIVISOR

## A released Charged Shot (Gun-branch upgrade) hits as hard as a melee swing.
static var CHARGED_SHOT_DAMAGE: int = MELEE_DAMAGE

## Maximum range (in grid cells) and half-angle (degrees) of the ranged aiming cone.
static var RANGED_CONE_RANGE: int = 5
static var RANGED_CONE_HALF_ANGLE_DEG: int = 45

## Maximum range (in grid cells) and half-angle (degrees) of the Charged Shot aiming cone.
## Longer than the normal cone and 25% narrower than 45 degrees (33.75 degrees).
static var CHARGED_CONE_RANGE: int = 8
static var CHARGED_CONE_HALF_ANGLE_DEG: float = 33.75

## Loudness (in grid cells) of the noise event emitted when firing a ranged shot.
## Melee attacks are silent and emit no noise event.
static var DOOR_BREAK_NOISE: int = 8
static var CLOSED_DOOR_NOISE_REDUCTION: int = 2
## Extra cells of noise hearing range for ranged units, applied before door reduction.
static var RANGED_UNIT_NOISE_HEARING_BONUS: int = 2
static var DOOR_TOGGLE_NOISE: int = ceili(DOOR_BREAK_NOISE * 0.25)
static var RANGED_NOISE_LOUDNESS: int = 8

# --- Training dummy ---

## Starting HP of a training dummy (2 melee hits or 8 ranged shots).
const DUMMY_HP: int = 8

## Player turns available to dodge a telegraphed attack.
static var DEFAULT_WARNING_TURNS: int = 1

# --- Basic demon ---

## Mixed packs per floor before streak bonuses.
static var DEMON_PACK_BASE_COUNT: int = 2
static var DEMON_PACK_FLOORS_PER_EXTRA: int = 2


@warning_ignore("integer_division")
static func demon_pack_count_for_floor(floor_index: int) -> int:
	return DEMON_PACK_BASE_COUNT + maxi(floor_index - 1, 0) / DEMON_PACK_FLOORS_PER_EXTRA


static var BASIC_DEMON_HP: int = 4

## Legacy individual spawn count ramp: 2 + (floor_index - 1) / 2 -> 2..6 across floors 1..10.
static var BASIC_DEMON_BASE_COUNT: int = 2
static var BASIC_DEMON_FLOORS_PER_EXTRA: int = 2

## Maximum extra steps a herding basic demon may take over its direct route to the knight.
## -1 means no cap (always herd when a route exists).
static var HERD_MAX_EXTRA_STEPS: int = -1

# --- Ranged unit ---
static var RANGED_UNIT_HP: int = 2
static var RANGED_UNIT_DAMAGE_HALF_HEARTS: int = 1
static var RANGED_UNIT_RANGE: int = 5
static var RANGED_UNIT_MIN_DISTANCE: int = 3
static var RANGED_FIRST_FLOOR: int = 2
static var RANGED_FLOORS_PER_EXTRA: int = 3

# --- Diagonal shooter ---
static var DIAGONAL_SHOOTER_HP: int = 2
static var DIAGONAL_SHOOTER_DAMAGE_HALF_HEARTS: int = 1
## Maximum diagonal steps a shot travels.
static var DIAGONAL_SHOOTER_RANGE: int = 5
static var DIAGONAL_SHOOTER_FIRST_FLOOR: int = 6


@warning_ignore("integer_division")
static func ranged_count_for_floor(floor_index: int) -> int:
	if floor_index < RANGED_FIRST_FLOOR:
		return 0
	return 1 + (floor_index - RANGED_FIRST_FLOOR) / RANGED_FLOORS_PER_EXTRA


# --- Grenadier ---
static var GRENADIER_HP: int = 2
static var GRENADIER_DAMAGE_HALF_HEARTS: int = 1
static var GRENADIER_RANGE: int = 5
static var GRENADIER_MIN_DISTANCE: int = 3
static var GRENADIER_COOLDOWN_TURNS: int = 5
static var GRENADIER_FIRST_FLOOR: int = 4
static var GRENADIER_FLOORS_PER_EXTRA: int = 3
static var GRENADIER_VACUUM_PULL_RANGE: int = 2
static var GRENADIER_ACID_RADIUS: int = 2
static var GRENADIER_ACID_TILES: int = 5


@warning_ignore("integer_division")
static func grenadier_count_for_floor(floor_index: int) -> int:
	if floor_index < GRENADIER_FIRST_FLOOR:
		return 0
	return 1 + (floor_index - GRENADIER_FIRST_FLOOR) / GRENADIER_FLOORS_PER_EXTRA


# --- Swarm unit ---

## Swarm unit HP target (1 melee hit or 1 ranged shot).
static var SWARM_UNIT_HP: int = 1

## Swarm unit attack damage, in half-heart units.
static var SWARM_UNIT_DAMAGE_HALF_HEARTS: int = 1

## Maximum steps before ending a swarm turn.
static var SWARM_MOVE_TILES: int = 2

## Number of swarm units spawned together in one group.
static var SWARM_GROUP_SIZE: int = 3

## First floor that spawns swarm groups (floor 1 introduces the basic demon alone).
static var SWARM_FIRST_FLOOR: int = 2

## Swarm group count ramp from floor 2: 1 + (floor_index - 2) / 3 -> 1..3 across floors 2..10.
static var SWARM_BASE_GROUP_COUNT: int = 1
static var SWARM_FLOORS_PER_EXTRA_GROUP: int = 3

# --- Rush crawler ---

## Rush crawler HP target (1 hit of any kind kills it).
static var RUSH_CRAWLER_HP: int = 1

## Rush crawler attack damage (adjacent or jump hit), in half-heart units.
static var RUSH_CRAWLER_DAMAGE_HALF_HEARTS: int = 1

## Empty walkable tiles between crawler and knight required to pause and jump.
static var RUSH_JUMP_GAP: int = 2

## Number of rush crawlers spawned together in one pack.
static var RUSH_PACK_SIZE: int = 4

## First floor that spawns a rush crawler pack.
static var RUSH_FIRST_FLOOR: int = 3

# --- Miniboss (the Warden) ---

## 3 melee hits or 12 ranged shots.
static var MINIBOSS_HP: int = 12
static var MINIBOSS_MOVE_EVERY_N_TURNS: int = 2
static var MINIBOSS_FIRST_FLOOR: int = 1
static var MINIBOSS_VENT_EVERY_N_TURNS: int = 5
static var WARDEN_VENT_HAZARD_TURNS: int = 1

## Damage the player takes from elites and minibosses, in half-heart units.
static var ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS: int = 2

# --- Final boss ---

## 6 melee hits or 24 ranged shots.
static var BOSS_HP: int = 24
const BOSS_FLOOR := 10
## Its lane reaches from BOSS_LANE_MIN_RANGE to BOSS_LANE_RANGE cells. A knight one cell
## away is never lane-targeted, so flanking it earns a turn while it turns to face you.
static var BOSS_LANE_RANGE: int = 5
static var BOSS_LANE_MIN_RANGE: int = 2
static var BOSS_ARC_DAMAGE_HALF_HEARTS: int = 2
static var BOSS_LANE_DAMAGE_HALF_HEARTS: int = 1
static var BOSS_LANE_HAZARD_TURNS: int = 2

# --- Player health ---

## Player health is stored in half-heart units (1 heart = 2 half-hearts).
const HALF_HEARTS_PER_HEART: int = 2

static var PLAYER_ACTION_POINTS: int = 2
static var PLAYER_SHORT_MOVE_RANGE: int = 2
static var PLAYER_DASH_RANGE: int = 5

## The knight starts with 3 max hearts (= 6 half-hearts).
static var PLAYER_STARTING_MAX_HEARTS: int = 3
static var PLAYER_STARTING_MAX_HALF_HEARTS: int = PLAYER_STARTING_MAX_HEARTS * HALF_HEARTS_PER_HEART

## Damage the player takes, in half-heart units.
static var NORMAL_DEMON_DAMAGE_HALF_HEARTS: int = 1

## Directional defense upgrade reduces frontal hits to 1 half-heart.
static var DIRECTIONAL_DEFENSE_FRONTAL_DAMAGE_HALF_HEARTS: int = 1

## Sanctify heals 50% of max hearts, rounded up to whole hearts (3 max -> 2).
static var SANCTIFY_HEAL_RATIO: float = 0.5

## Drinking a held healing potion restores 1 whole heart (2 half-hearts).
static var POTION_HEAL_HALF_HEARTS: int = HALF_HEARTS_PER_HEART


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


## Number of rush crawler packs to spawn on a floor (floors 1..2 -> 0; floors 3..10 -> 1).
static func rush_pack_count_for_floor(floor_index: int) -> int:
	return 1 if floor_index >= RUSH_FIRST_FLOOR else 0
