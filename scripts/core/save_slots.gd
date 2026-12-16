class_name SaveSlots
extends RefCounted
## Local file storage for the three save slots.
##
## Each slot stores its active run save (`slot_1.json`..`slot_3.json`, wrapping a `RunSnapshot`
## together with `floor_index` and `saved_at`) separately from persistent per-slot progress
## (`slot_1_progress.json`..`slot_3_progress.json`, holding `win_streak` and the optional
## Shepherd `streak_shield` and discovered upgrade IDs), so clearing or deleting
## a run save never erases the streak. Writes go through a temp file and rename so an interrupted
## write leaves any previous file intact.

const SLOT_COUNT := 3
const FORMAT_VERSION := 1
const PROGRESS_FORMAT_VERSION := 1
const DEFAULT_DIR := "user://saves"
const _MAX_JSON_SAFE_INT := 9007199254740992.0

var base_dir: String
var is_challenge: bool


func _init(directory: String = DEFAULT_DIR, challenge := false) -> void:
	base_dir = directory
	is_challenge = challenge


static func is_valid_index(index: int) -> bool:
	return index >= 1 and index <= SLOT_COUNT


## Returns the path for slot `index` (1..SLOT_COUNT), or "" when invalid.
func slot_path(index: int) -> String:
	if base_dir.is_empty() or not is_valid_index(index):
		return ""
	var pattern := "slot_%d_challenge.json" if is_challenge else "slot_%d.json"
	return base_dir.path_join(pattern % index)


## Start from the normal run's seed, never its current floor or inventory.
func challenge_seed(index: int, fresh: int) -> int:
	if not is_valid_index(index) or base_dir.is_empty():
		return fresh
	var normal := SaveSlots.new(base_dir).read(index)
	if normal.error == OK:
		return normal.snapshot.run_seed
	var path := base_dir.path_join("slot_%d.seed" % index)
	if FileAccess.file_exists(path):
		var value := FileAccess.get_file_as_string(path)
		if value.is_valid_int() and str(value.to_int()) == value:
			return value.to_int()
	remember_seed(index, fresh)
	return fresh


func remember_seed(index: int, run_seed: int) -> void:
	if is_valid_index(index) and not base_dir.is_empty():
		if not _write_atomic(base_dir.path_join("slot_%d.seed" % index), str(run_seed)):
			push_warning("Could not save replay seed for slot %d" % index)


## Returns the persistent progress path for slot `index` (1..SLOT_COUNT), or "" when invalid.
func progress_path(index: int) -> String:
	if base_dir.is_empty() or not is_valid_index(index):
		return ""
	return base_dir.path_join("slot_%d_progress.json" % index)


## Returns the win streak for slot `index` (>= 0), or 0 when missing, invalid, or unreadable.
## Does not create directories or mutate disk.
func win_streak(index: int) -> int:
	var path := progress_path(index)
	if path.is_empty():
		return 0
	return _read_progress(path)["win_streak"]


## True when slot `index` holds a stored Shepherd streak shield. False when missing or unreadable.
func has_shield(index: int) -> bool:
	var path := progress_path(index)
	if path.is_empty():
		return false
	return _read_progress(path)["streak_shield"]


func discovered_upgrades(index: int) -> Array:
	var path := progress_path(index)
	return [] if path.is_empty() else _read_progress(path)["discovered"]


func record_purchase(index: int, basket: Array[StringName]) -> bool:
	if is_challenge:
		return true
	var path := progress_path(index)
	if path.is_empty():
		return false
	var progress := _read_progress(path)
	var known: Array = progress["discovered"]
	for id in basket:
		if not known.has(String(id)):
			known.append(String(id))
	return _write_progress(path, progress)


## Records a Call of Aid or Shepherd victory for slot `index`. Call of Aid adds 1. Shepherd adds 1
## and stores a shield; if a shield is already stored it adds 1 more instead (only one is kept).
func record_win(index: int, ending: EndingRules.Kind = EndingRules.Kind.CALL_OF_AID) -> bool:
	if is_challenge:
		return true
	if ending != EndingRules.Kind.CALL_OF_AID and ending != EndingRules.Kind.SHEPHERD:
		return false
	var path := progress_path(index)
	if path.is_empty():
		return false
	var progress := _read_progress(path)
	var streak: int = progress["win_streak"] + 1
	var shield: bool = progress["streak_shield"]
	if ending == EndingRules.Kind.SHEPHERD:
		if shield:
			streak += 1
		shield = true
	progress["win_streak"] = streak
	progress["streak_shield"] = shield
	return _write_progress(path, progress)


## Records a death for slot `index`. A stored shield is consumed and keeps the streak;
## otherwise the streak breaks to 0.
func record_loss(index: int) -> bool:
	if is_challenge:
		return true
	var path := progress_path(index)
	if path.is_empty():
		return false
	var progress := _read_progress(path)
	if not progress["streak_shield"]:
		progress["win_streak"] = 0
	progress["streak_shield"] = false
	return _write_progress(path, progress)


## Returns one summary dictionary per slot (indices 1..SLOT_COUNT) without mutating disk
## or running full RunSnapshot validation.
func list() -> Array[Dictionary]:
	var summaries: Array[Dictionary] = []
	for index in range(1, SLOT_COUNT + 1):
		summaries.append(summary(index))
	return summaries


## Returns the summary dictionary for a single slot:
## {index, is_empty, floor_index, saved_at, win_streak, error}.
func summary(index: int) -> Dictionary:
	if not is_valid_index(index):
		return _empty_summary(index, ERR_INVALID_PARAMETER)
	var path := slot_path(index)
	if path.is_empty():
		return _empty_summary(index, ERR_INVALID_PARAMETER)
	var streak := win_streak(index)
	var parsed := _parse_wrapper_file(path)
	if parsed["error"] != OK:
		return _empty_summary(index, parsed["error"], streak)
	if parsed["missing"]:
		return _empty_summary(index, OK, streak)
	return {
		"index": index,
		"is_empty": false,
		"floor_index": parsed["floor_index"],
		"saved_at": parsed["saved_at"],
		"win_streak": streak,
		"error": OK,
	}


## Validates `snapshot`, writes a versioned JSON wrapper to a temp file, and atomically
## renames it into place. Returns false without altering the existing slot file on failure.
func write(index: int, snapshot: Variant) -> bool:
	if base_dir.is_empty() or not is_valid_index(index):
		return false
	if RunSnapshot.validate(snapshot) != OK:
		return false
	var target_path := slot_path(index)
	var wrapper := {
		"format_version": FORMAT_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"floor_index": int(snapshot["floor_index"]),
		"snapshot": snapshot,
	}
	return _write_atomic(target_path, JSON.stringify(wrapper))


## Reads and validates the snapshot stored in slot `index`.
## Returns {error, snapshot} (plus floor_index and saved_at when error == OK).
func read(index: int) -> Dictionary:
	if not is_valid_index(index):
		return {"error": ERR_INVALID_PARAMETER, "snapshot": {}}
	var path := slot_path(index)
	if path.is_empty():
		return {"error": ERR_INVALID_PARAMETER, "snapshot": {}}
	var parsed := _parse_wrapper_file(path)
	if parsed["error"] != OK:
		return {"error": parsed["error"], "snapshot": {}}
	if parsed["missing"]:
		return {"error": ERR_FILE_NOT_FOUND, "snapshot": {}}

	var snapshot: Variant = _normalize_json_value(parsed["snapshot"])
	if RunSnapshot.validate(snapshot) != OK:
		return {"error": ERR_INVALID_DATA, "snapshot": {}}
	if int(snapshot["floor_index"]) != parsed["floor_index"]:
		return {"error": ERR_INVALID_DATA, "snapshot": {}}
	return {
		"error": OK,
		"snapshot": snapshot,
		"floor_index": parsed["floor_index"],
		"saved_at": parsed["saved_at"],
	}


## Reads slot `index` and deletes it on success (suspend-save semantics).
## Corrupt or unreadable files are not deleted.
func take(index: int) -> Dictionary:
	var result := read(index)
	if result["error"] != OK:
		return result
	if not delete(index):
		return {"error": ERR_FILE_CANT_WRITE, "snapshot": {}}
	return result


## Deletes the save file for slot `index`. Returns true if the slot is now absent.
func delete(index: int) -> bool:
	if not is_valid_index(index):
		return false
	var path := slot_path(index)
	if path.is_empty() or DirAccess.dir_exists_absolute(path):
		return false
	if not FileAccess.file_exists(path):
		return true
	return DirAccess.remove_absolute(path) == OK


## Missing or unreadable progress counts as no streak and no shield.
static func _read_progress(path: String) -> Dictionary:
	var parsed := _parse_progress_file(path)
	if parsed["error"] != OK or parsed["missing"]:
		return {"win_streak": 0, "streak_shield": false, "discovered": []}
	return parsed


func _write_progress(target_path: String, progress: Dictionary) -> bool:
	var payload := JSON.stringify({
		"format_version": PROGRESS_FORMAT_VERSION,
		"win_streak": maxi(0, progress["win_streak"]),
		"streak_shield": progress["streak_shield"],
		"discovered": progress["discovered"],
	})
	return _write_atomic(target_path, payload)


func _write_atomic(target_path: String, payload: String) -> bool:
	if DirAccess.dir_exists_absolute(target_path):
		return false
	if not _ensure_dir(base_dir):
		return false
	var tmp_path := target_path + ".tmp"
	if DirAccess.dir_exists_absolute(tmp_path):
		return false

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(payload)
	var write_err := file.get_error()
	file.flush()
	file.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp_path)
		return false

	var rename_err := DirAccess.rename_absolute(tmp_path, target_path)
	if rename_err != OK:
		DirAccess.remove_absolute(tmp_path)
		return false
	return true


static func _ensure_dir(path: String) -> bool:
	if DirAccess.dir_exists_absolute(path):
		return true
	if _has_file_ancestor(path):
		return false
	return DirAccess.make_dir_recursive_absolute(path) == OK


static func _has_file_ancestor(path: String) -> bool:
	var current := path.trim_suffix("/").trim_suffix("\\")
	while not current.is_empty():
		if FileAccess.file_exists(current):
			return true
		var parent := current.get_base_dir()
		if parent == current:
			break
		current = parent
	return false


static func _empty_summary(index: int, err: Error, streak: int = 0) -> Dictionary:
	return {
		"index": index,
		"is_empty": true,
		"floor_index": 0,
		"saved_at": 0,
		"win_streak": streak,
		"error": err,
	}


static func _parse_progress_file(path: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(path):
		return {"error": ERR_FILE_CANT_OPEN, "missing": false}
	if not FileAccess.file_exists(path):
		return {"error": OK, "missing": true}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": ERR_FILE_CANT_OPEN, "missing": false}
	var text := file.get_as_text()
	var read_err := file.get_error()
	file.close()
	if read_err != OK and read_err != ERR_FILE_EOF:
		return {"error": read_err, "missing": false}
	if text.strip_edges().is_empty():
		return {"error": ERR_INVALID_DATA, "missing": false}

	var json := JSON.new()
	if json.parse(text) != OK:
		return {"error": ERR_INVALID_DATA, "missing": false}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {"error": ERR_INVALID_DATA, "missing": false}

	var dict: Dictionary = json.data
	if not dict.has("format_version") or not dict.has("win_streak"):
		return {"error": ERR_INVALID_DATA, "missing": false}
	if not _is_int(dict["format_version"]) or int(dict["format_version"]) != PROGRESS_FORMAT_VERSION:
		return {"error": ERR_INVALID_DATA, "missing": false}
	if not _is_int(dict["win_streak"]):
		return {"error": ERR_INVALID_DATA, "missing": false}
	var streak := int(dict["win_streak"])
	if streak < 0:
		return {"error": ERR_INVALID_DATA, "missing": false}
	# `streak_shield` is optional so progress files written before shields existed stay valid.
	var shield: Variant = dict.get("streak_shield", false)
	if typeof(shield) != TYPE_BOOL:
		return {"error": ERR_INVALID_DATA, "missing": false}
	var discovered: Variant = dict.get("discovered", [])
	if discovered is not Array:
		return {"error": ERR_INVALID_DATA, "missing": false}
	for id in discovered:
		if id is not String:
			return {"error": ERR_INVALID_DATA, "missing": false}
	return {
		"error": OK,
		"missing": false,
		"win_streak": streak,
		"streak_shield": shield,
		"discovered": discovered,
	}


static func _parse_wrapper_file(path: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(path):
		return {"error": ERR_FILE_CANT_OPEN, "missing": false}
	if not FileAccess.file_exists(path):
		return {"error": OK, "missing": true}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": ERR_FILE_CANT_OPEN, "missing": false}
	var text := file.get_as_text()
	var read_err := file.get_error()
	file.close()
	if read_err != OK and read_err != ERR_FILE_EOF:
		return {"error": read_err, "missing": false}
	if text.strip_edges().is_empty():
		return {"error": ERR_INVALID_DATA, "missing": false}

	var json := JSON.new()
	if json.parse(text) != OK:
		return {"error": ERR_INVALID_DATA, "missing": false}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {"error": ERR_INVALID_DATA, "missing": false}

	var dict: Dictionary = json.data
	for key: String in ["format_version", "saved_at", "floor_index", "snapshot"]:
		if not dict.has(key):
			return {"error": ERR_INVALID_DATA, "missing": false}
	if not _is_int(dict["format_version"]) or int(dict["format_version"]) != FORMAT_VERSION:
		return {"error": ERR_INVALID_DATA, "missing": false}
	if not _is_int(dict["saved_at"]):
		return {"error": ERR_INVALID_DATA, "missing": false}
	var saved_at := int(dict["saved_at"])
	if saved_at < 0:
		return {"error": ERR_INVALID_DATA, "missing": false}
	if not _is_int(dict["floor_index"]):
		return {"error": ERR_INVALID_DATA, "missing": false}
	var floor_index := int(dict["floor_index"])
	if floor_index < 1 or floor_index > CombatConfig.BOSS_FLOOR:
		return {"error": ERR_INVALID_DATA, "missing": false}
	if typeof(dict["snapshot"]) != TYPE_DICTIONARY:
		return {"error": ERR_INVALID_DATA, "missing": false}

	return {
		"error": OK,
		"missing": false,
		"floor_index": floor_index,
		"saved_at": saved_at,
		"snapshot": dict["snapshot"],
	}


static func _is_int(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		var number: float = value
		return is_finite(number) and floor(number) == number and absf(number) <= _MAX_JSON_SAFE_INT
	return false


static func _normalize_json_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			var number: float = value
			if is_finite(number) and floor(number) == number and absf(number) <= _MAX_JSON_SAFE_INT:
				return int(number)
			return value
		TYPE_ARRAY:
			var out: Array = []
			for item: Variant in value:
				out.append(_normalize_json_value(item))
			return out
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			for key: Variant in value:
				out[key] = _normalize_json_value(value[key])
			return out
		_:
			return value
