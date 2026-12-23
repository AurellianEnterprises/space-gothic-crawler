class_name FeedbackConfig
extends RefCounted
## Tuning for camera shake and phone vibration. Pure numbers, no state.

## Shake strengths are camera offset amplitudes in world pixels (before WorldConfig.PIXEL_SCALE).
## Any hit that removes health.
const HIT_SHAKE_STRENGTH := 2.0
const HIT_SHAKE_SECONDS := 0.2
## A hit that removes a whole heart (2 half-hearts) or more.
const HEAVY_HIT_SHAKE_STRENGTH := 4.0
const HEAVY_HIT_SHAKE_SECONDS := 0.3
const HEAVY_HIT_HALF_HEARTS := 2
## The Warden or the final boss dies.
const BIG_KILL_SHAKE_STRENGTH := 6.0
const BIG_KILL_SHAKE_SECONDS := 0.45

## Vibration length in milliseconds when the knight loses health.
const HIT_PULSE_MS := 40
const HEAVY_HIT_PULSE_MS := 80

const CHARGED_RELEASE_PULSE_MS := HEAVY_HIT_PULSE_MS
const BOSS_SEAL_PULSE_MS := 80

## Owner defaults: shake and vibration both on.
const REDUCE_MOTION_DEFAULT := false
const HAPTICS_ENABLED_DEFAULT := true
