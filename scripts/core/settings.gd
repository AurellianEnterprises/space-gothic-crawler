class_name Settings
extends RefCounted
## Player preferences stored separately from run saves via ConfigFile.
##
## Missing, unreadable, or malformed files fall back to defaults without crashing.

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "preferences"

var path: String
var sound_on: bool = true
var music_on: bool = true
var vibration_on: bool = FeedbackConfig.HAPTICS_ENABLED_DEFAULT
var shake_on: bool = not FeedbackConfig.REDUCE_MOTION_DEFAULT


func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path


## Resets all preferences to their owner-approved defaults (all on).
func reset_defaults() -> void:
	sound_on = true
	music_on = true
	vibration_on = FeedbackConfig.HAPTICS_ENABLED_DEFAULT
	shake_on = not FeedbackConfig.REDUCE_MOTION_DEFAULT


## Loads preferences from `path`. Missing or broken files keep defaults and never crash.
func load() -> Error:
	reset_defaults()
	if path.is_empty() or DirAccess.dir_exists_absolute(path):
		return ERR_FILE_CANT_OPEN
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		reset_defaults()
		return err
	sound_on = _read_bool(cfg, "sound_on", true)
	music_on = _read_bool(cfg, "music_on", true)
	vibration_on = _read_bool(cfg, "vibration_on", FeedbackConfig.HAPTICS_ENABLED_DEFAULT)
	shake_on = _read_bool(cfg, "shake_on", not FeedbackConfig.REDUCE_MOTION_DEFAULT)
	return OK


## Saves current preferences to `path`, creating parent directories when needed.
func save() -> Error:
	if path.is_empty() or DirAccess.dir_exists_absolute(path):
		return ERR_CANT_CREATE
	var base_dir := path.get_base_dir()
	if not base_dir.is_empty() and not DirAccess.dir_exists_absolute(base_dir):
		var mk_err := DirAccess.make_dir_recursive_absolute(base_dir)
		if mk_err != OK:
			return mk_err
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "sound_on", sound_on)
	cfg.set_value(SECTION, "music_on", music_on)
	cfg.set_value(SECTION, "vibration_on", vibration_on)
	cfg.set_value(SECTION, "shake_on", shake_on)
	return cfg.save(path)


## Applies all preferences immediately to sound, haptics, and screen shake.
func apply_to(
	sound_service: SoundService,
	haptics_service: Haptics,
	camera_shake: ScreenShake
) -> void:
	if sound_service != null:
		sound_service.muted = not sound_on
	if haptics_service != null:
		haptics_service.enabled = vibration_on
	if camera_shake != null:
		camera_shake.reduce_motion = not shake_on


static func _read_bool(cfg: ConfigFile, key: String, fallback: bool) -> bool:
	if not cfg.has_section_key(SECTION, key):
		return fallback
	var value: Variant = cfg.get_value(SECTION, key, fallback)
	return value if typeof(value) == TYPE_BOOL else fallback
