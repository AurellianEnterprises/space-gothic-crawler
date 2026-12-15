# #65 Local save slots

## What changed and why
- Added `SaveSlots` (`scripts/core/save_slots.gd`), a plain `RefCounted` storage service for three independent local save slots (`slot_1.json`..`slot_3.json`, defaulting to `user://saves` with a configurable base directory for tests).
- Each slot file stores a versioned JSON wrapper (`{format_version, saved_at, floor_index, snapshot}`) so `list()` can read floor numbers and timestamps without running full `RunSnapshot` floor validation.
- Implemented atomic temp-file-and-rename writes (`write`), full snapshot validation and JSON-integer normalization on `read`, consume-on-load suspend semantics on `take`, idempotent `delete`, and non-destructive error reporting for empty, truncated, corrupt, wrong-type, or unknown-version files.
- Added unit tests in `tests/core/test_save_slots.gd` using an isolated temp directory under `user://` with cleanup.
- Updated `docs/ARCHITECTURE.md`.

## Affected systems
- `scripts/core/save_slots.gd`
- `tests/core/test_save_slots.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (exit 0)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no matches)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (all tests passed, exit 0)

## Risks and follow-ups
- Tested headlessly on Windows only; `user://` browser IndexedDB persistence will be verified in #66.
- Slot selection UI, autosave triggers, win streak and shield data remain follow-ups (#66 and later).
