class_name HintConfig
extends RefCounted
## Tunables for the wordless first-floor control hints (ControlHints).

## Default for ControlHints.enabled. Tests and a later settings toggle can turn hints off.
const ENABLED := true
## Hints only appear on this floor.
const FLOOR := 1

const HAND_ICON := "res://assets/placeholder/hint_hand_placeholder.svg"
const HAND_SIZE := 160.0
## The hand sits this far above the screen center, clear of the bottom action buttons.
const HAND_RAISE := 120.0
const HAND_ALPHA := 0.8

## The swipe loop: slide this many pixels, then fade back to the start.
const SWIPE_DISTANCE := 240.0
const SWIPE_SECONDS := 0.7
const SWIPE_PAUSE_SECONDS := 0.4

## The tap loop: press down to this scale and lift.
const TAP_SCALE := 0.8
const TAP_SECONDS := 0.25
const TAP_PAUSE_SECONDS := 0.5

## The melee button pulses between white and this tint.
const PULSE_TINT := Color(1.6, 1.4, 0.8, 1.0)
const PULSE_SECONDS := 0.45

## The tap-move hand sits this much higher again, over a tile beside the knight.
const TAP_MOVE_EXTRA_RAISE := 120.0
## How many times the action point row pulses the first time action points run out.
const AP_PULSE_COUNT := 2
