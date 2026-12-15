extends GutTest

var _temp_dir: String


func before_each() -> void:
	_temp_dir = "user://test_settings_%d_%d" % [Time.get_ticks_usec(), get_instance_id()]
	DirAccess.make_dir_recursive_absolute(_temp_dir)


func after_each() -> void:
	_remove_tree(_temp_dir)


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir != null:
		for file_name: String in dir.get_files():
			DirAccess.remove_absolute(path.path_join(file_name))
		for sub_dir: String in dir.get_directories():
			_remove_tree(path.path_join(sub_dir))
	if DirAccess.dir_exists_absolute(path):
		DirAccess.remove_absolute(path)


func _temp_file(name: String = "settings.cfg") -> String:
	return _temp_dir.path_join(name)


func test_defaults_are_all_on_and_separate_from_save_slots() -> void:
	assert_eq(Settings.DEFAULT_PATH, "user://settings.cfg")
	assert_false(Settings.DEFAULT_PATH.begins_with(SaveSlots.DEFAULT_DIR))
	var settings := Settings.new(_temp_file())
	assert_true(settings.sound_on)
	assert_true(settings.vibration_on)
	assert_true(settings.shake_on)


func test_missing_file_resets_to_defaults_without_crashing() -> void:
	var settings := Settings.new(_temp_file("missing.cfg"))
	settings.sound_on = false
	settings.vibration_on = false
	settings.shake_on = false
	assert_eq(settings.load(), ERR_FILE_NOT_FOUND)
	assert_true(settings.sound_on)
	assert_true(settings.vibration_on)
	assert_true(settings.shake_on)


func test_save_and_load_round_trip_every_flag() -> void:
	var path := _temp_dir.path_join("nested/settings.cfg")
	var cases: Array[Array] = [
		[false, false, false],
		[false, true, false],
		[true, false, true],
		[true, true, true],
	]
	for flags in cases:
		var writer := Settings.new(path)
		writer.sound_on = flags[0]
		writer.vibration_on = flags[1]
		writer.shake_on = flags[2]
		assert_eq(writer.save(), OK)
		assert_true(FileAccess.file_exists(path))

		var reader := Settings.new(path)
		assert_eq(reader.load(), OK)
		assert_eq(reader.sound_on, flags[0])
		assert_eq(reader.vibration_on, flags[1])
		assert_eq(reader.shake_on, flags[2])


func test_broken_settings_file_falls_back_to_defaults() -> void:
	# 1. Invalid ConfigFile syntax.
	var broken_path := _temp_file("corrupt.cfg")
	var f := FileAccess.open(broken_path, FileAccess.WRITE)
	f.store_string("[[[not valid ini\n= = =\n")
	f.close()
	var s := Settings.new(broken_path)
	s.sound_on = false
	s.vibration_on = false
	s.shake_on = false
	assert_ne(s.load(), OK)
	assert_engine_error("ConfigFile parse error")
	assert_true(s.sound_on)
	assert_true(s.vibration_on)
	assert_true(s.shake_on)

	# 2. Valid ConfigFile with wrong value types.
	var typed_path := _temp_file("wrong_types.cfg")
	var cfg := ConfigFile.new()
	cfg.set_value(Settings.SECTION, "sound_on", "no")
	cfg.set_value(Settings.SECTION, "vibration_on", 0)
	cfg.set_value(Settings.SECTION, "shake_on", [false])
	assert_eq(cfg.save(typed_path), OK)
	var s2 := Settings.new(typed_path)
	s2.sound_on = false
	s2.vibration_on = false
	s2.shake_on = false
	assert_eq(s2.load(), OK)
	assert_true(s2.sound_on)
	assert_true(s2.vibration_on)
	assert_true(s2.shake_on)

	# 3. Partial valid ConfigFile keeps valid keys and defaults missing ones.
	var partial_path := _temp_file("partial.cfg")
	var partial := ConfigFile.new()
	partial.set_value(Settings.SECTION, "vibration_on", false)
	assert_eq(partial.save(partial_path), OK)
	var s3 := Settings.new(partial_path)
	assert_eq(s3.load(), OK)
	assert_true(s3.sound_on)
	assert_false(s3.vibration_on)
	assert_true(s3.shake_on)

	# 4. Path pointing to a directory fails cleanly without crashing.
	var dir_settings := Settings.new(_temp_dir)
	assert_ne(dir_settings.save(), OK)
	assert_ne(dir_settings.load(), OK)
	assert_true(dir_settings.sound_on)
	assert_true(dir_settings.vibration_on)
	assert_true(dir_settings.shake_on)


func test_apply_to_updates_sound_haptics_and_screen_shake_immediately() -> void:
	var sound := SoundService.new()
	sound.require_gesture_unlock = false
	add_child_autofree(sound)
	var haptics := Haptics.new()
	var shake := ScreenShake.new()
	add_child_autofree(shake)
	assert_true(shake.shake(4.0, 0.3))
	assert_true(shake.is_shaking())

	var settings := Settings.new(_temp_file())
	settings.sound_on = false
	settings.vibration_on = false
	settings.shake_on = false
	settings.apply_to(sound, haptics, shake)

	assert_true(sound.muted)
	assert_false(sound.play(&"melee"))
	assert_false(haptics.enabled)
	assert_false(haptics.pulse(40))
	assert_true(shake.reduce_motion)
	assert_false(shake.is_shaking(), "disabling shake stops an active shake immediately")
	assert_false(shake.shake(4.0, 0.3))

	settings.sound_on = true
	settings.vibration_on = true
	settings.shake_on = true
	settings.apply_to(sound, haptics, shake)

	assert_false(sound.muted)
	assert_true(sound.play(&"melee"))
	assert_true(haptics.enabled)
	assert_true(haptics.pulse(40))
	assert_false(shake.reduce_motion)
	assert_true(shake.shake(4.0, 0.3))
