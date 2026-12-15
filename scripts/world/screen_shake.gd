class_name ScreenShake
extends Camera2D
## Shakes the camera with a fixed, decaying wobble. Purely visual: it never touches the
## gameplay RNG, and the camera always ends at the exact offset it had before shaking.

## When true, shake() does nothing (and stops any shake in progress).
var reduce_motion := FeedbackConfig.REDUCE_MOTION_DEFAULT:
	set(value):
		reduce_motion = value
		if reduce_motion:
			stop()

## How many shakes have started, and the strength of the last one. For tests.
var shake_count := 0
var last_strength := 0.0

var _rest_offset := Vector2.ZERO
var _strength := 0.0
var _duration := 0.0
var _elapsed := 0.0


func _ready() -> void:
	set_process(false)


## True while a shake is running.
func is_shaking() -> bool:
	return _duration > 0.0


## Starts a shake of `strength` world pixels lasting `seconds`. A shake that starts during
## another keeps the stronger of the two and restarts the clock.
func shake(strength: float, seconds: float) -> bool:
	if reduce_motion or strength <= 0.0 or seconds <= 0.0:
		return false
	if not is_shaking():
		_rest_offset = offset
		_strength = strength
	else:
		_strength = maxf(strength, _current_amplitude())
	_duration = seconds
	_elapsed = 0.0
	shake_count += 1
	last_strength = strength
	set_process(true)
	return true


## Ends any shake and puts the camera back at its resting offset.
func stop() -> void:
	if is_shaking():
		offset = _rest_offset
	_duration = 0.0
	_elapsed = 0.0
	_strength = 0.0
	set_process(false)


## Moves the shake forward by `delta` seconds. Called from _process; tests call it directly.
func advance(delta: float) -> void:
	if not is_shaking():
		return
	_elapsed += delta
	if _elapsed >= _duration:
		stop()
		return
	# Two sines at unrelated speeds give a wobble that looks random but is always the same.
	var t := _elapsed
	offset = _rest_offset + Vector2(sin(t * 83.0), cos(t * 61.0)) * _current_amplitude()


func _process(delta: float) -> void:
	advance(delta)


func _current_amplitude() -> float:
	if _duration <= 0.0:
		return 0.0
	return _strength * (1.0 - _elapsed / _duration)
