extends GutTest


func test_defaults_are_on() -> void:
	var haptics := Haptics.new()
	assert_true(haptics.enabled)
	assert_eq(haptics.last_pulse_ms, 0)
	assert_eq(haptics.pulse_count, 0)


func test_pulse_records_length_and_is_safe_on_desktop() -> void:
	var haptics := Haptics.new()
	assert_true(haptics.pulse(40))
	assert_eq(haptics.last_pulse_ms, 40)
	assert_eq(haptics.pulse_count, 1)


func test_disabled_or_non_positive_pulse_does_nothing() -> void:
	var haptics := Haptics.new()
	assert_false(haptics.pulse(0))
	haptics.enabled = false
	assert_false(haptics.pulse(40))
	assert_eq(haptics.pulse_count, 0)
	assert_eq(haptics.last_pulse_ms, 0)
