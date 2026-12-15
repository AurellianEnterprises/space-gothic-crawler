class_name Haptics
extends RefCounted
## Short phone vibrations. Input.vibrate_handheld does nothing on desktop, and on web it only
## works where the browser supports vibration (Android Chrome), so pulse() is safe everywhere.

## When false, pulse() does nothing.
var enabled := FeedbackConfig.HAPTICS_ENABLED_DEFAULT
## Length of the last pulse sent, in milliseconds (0 before the first). For tests.
var last_pulse_ms := 0
## How many pulses were sent. For tests.
var pulse_count := 0


## Vibrates for `ms` milliseconds. Returns false (and does nothing) when disabled or ms <= 0.
func pulse(ms: int) -> bool:
	if not enabled or ms <= 0:
		return false
	last_pulse_ms = ms
	pulse_count += 1
	Input.vibrate_handheld(ms)
	return true
