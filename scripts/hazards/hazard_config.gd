class_name HazardConfig
extends RefCounted
## Placeholder floor-hazard counts per floor, for the balancing pass.

## Index = floor number. Floor 1 stays clear; 2-4 get one strip, 5-7 two, 8-10 three.
const STRIPS_PER_FLOOR: Array[int] = [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3]
const STRIP_MIN_LENGTH := 2
const STRIP_MAX_LENGTH := 3

## Index = floor number. Floors 1-2 stay clear; 3-6 get one vent, 7-10 two.
const VENTS_PER_FLOOR: Array[int] = [0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2]


const BREACHES_PER_FLOOR: Array[int] = [0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 2]


const SPIKES_PER_FLOOR: Array[int] = [0, 0, 1, 1, 1, 1, 1, 2, 2, 2, 2]

## First floor that may place one console-activated switch hazard.
const SWITCH_MIN_FLOOR := 4

## First floor that may place one moving sawblade, and its track length range.
const SAWBLADE_MIN_FLOOR := 5
const SAWBLADE_MIN_TRACK := 2
const SAWBLADE_MAX_TRACK := 4
## Rooms smaller than this (in cells) are too cramped for a sawblade; corridors always qualify.
const SAWBLADE_MIN_ROOM_AREA := 36


static func spikes_for_floor(floor_index: int) -> int:
	if floor_index < 0 or floor_index >= SPIKES_PER_FLOOR.size():
		return 0
	return SPIKES_PER_FLOOR[floor_index]


static func breaches_for_floor(floor_index: int) -> int:
	if floor_index < 0 or floor_index >= BREACHES_PER_FLOOR.size():
		return 0
	return BREACHES_PER_FLOOR[floor_index]


static func hazards_for_floor(floor_index: int) -> int:
	if floor_index < 0 or floor_index >= STRIPS_PER_FLOOR.size():
		return 0
	return STRIPS_PER_FLOOR[floor_index]


static func fire_vents_for_floor(floor_index: int) -> int:
	if floor_index < 0 or floor_index >= VENTS_PER_FLOOR.size():
		return 0
	return VENTS_PER_FLOOR[floor_index]


## Turns in one electric off -> warn -> on cycle.
static func electric_period() -> int:
	return CombatConfig.HAZARD_OFF_TURNS + CombatConfig.HAZARD_WARN_TURNS + CombatConfig.HAZARD_ON_TURNS


## Turns in one fire-vent off -> warn -> on cycle.
static func fire_vent_period() -> int:
	return electric_period()
