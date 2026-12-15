class_name HazardConfig
extends RefCounted
## Placeholder electric-floor counts per floor, for the balancing pass.

## Index = floor number. Floor 1 stays clear; 2-4 get one strip, 5-7 two, 8-10 three.
const STRIPS_PER_FLOOR: Array[int] = [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3]
const STRIP_MIN_LENGTH := 2
const STRIP_MAX_LENGTH := 3


static func hazards_for_floor(floor_index: int) -> int:
	if floor_index < 0 or floor_index >= STRIPS_PER_FLOOR.size():
		return 0
	return STRIPS_PER_FLOOR[floor_index]


## Turns in one electric off -> warn -> on cycle.
static func electric_period() -> int:
	return CombatConfig.HAZARD_OFF_TURNS + CombatConfig.HAZARD_WARN_TURNS + CombatConfig.HAZARD_ON_TURNS
