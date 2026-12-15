# #92 Doors v1: open and close doors with wait/interact

## What changed and why
- **Door interaction (`scripts/world/main.gd`, `scripts/world/floor_view.gd`):** Facing a `DOOR_OPEN` or `DOOR_CLOSED` cell with no actor standing in it makes `Main.can_interact()` return `true` (lighting the wait/interact button) and lets `_try_interact()` toggle the door for free via `TurnAction.interact` (no turn passes, enemies do not act). Altar, upgrade table, and beacon interactions keep priority. `FloorView.update_cell()` redraws the single toggled tile and `Main.autosave()` persists free door changes when a save slot is active.
- **Deterministic closed doors (`scripts/gen/floor_generator.gd`):** `FloorGenerator.generate()` now closes `FloorGenerator.DOOR_CLOSED_CHANCE` (`1.0 / 3.0`) of eligible doorways using a separate `&"doors"` RNG stream so rooms, landmarks, and all enemy placements remain unchanged for a seed. Doorways touching the start room, altar room, upgrade-table room, or (on floor 10) beacon room always start open.
- **Clear open/closed placeholder tiles (`assets/placeholder/tiles_placeholder.svg`):** Updated the `DOOR_CLOSED` tile (solid bronze double bulkhead with crossbars and brass handles) and `DOOR_OPEN` tile (open slate floor passage with corner doorposts) using the approved palette so open and closed doors read clearly at a glance.
- **Mid-floor snapshot support (`scripts/core/run_snapshot.gd`):** Added `doors` (`[{"cell": [x, y], "open": bool}, ...]`) to v2 `RunSnapshot` capture and restore, validating every doorway and applying saved door states before validating player/enemy walkability so standing in an opened doorway round-trips cleanly.
- **Balance sim compatibility (`scripts/tools/simulated_floor.gd`):** Let the scripted bot path through closed doors and open them for free before stepping through, matching player rules.
- **Tests:** Added `tests/world/test_doors_scene.gd` covering free toggling, button highlight, occupied-door blocking, interaction priority, movement/sight/shot blocking, enemy non-breaking behavior, snapshot round-trip/validation, and determinism. Updated `tests/gen/test_floor_generator.gd` to check reachability through doors and verify special-room doors stay open while ~1/3 of eligible doors start closed; updated legacy v1 fixture erasure in `tests/core/test_run_snapshot.gd`.

## Affected systems
- `scripts/gen/floor_generator.gd`
- `scripts/world/main.gd`, `scripts/world/floor_view.gd`
- `scripts/core/run_snapshot.gd`
- `scripts/tools/simulated_floor.gd`
- `assets/placeholder/tiles_placeholder.svg`
- `tests/world/test_doors_scene.gd`, `tests/gen/test_floor_generator.gd`, `tests/core/test_run_snapshot.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` -> exit 0
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` -> no matches
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` -> all passing

## Risks and follow-ups
- Door noise and awake enemies breaking closed doors are deferred to the next doors issue (#95).
- Door placeholder art has not been visually inspected on a physical phone.
- Saving door states in v2 snapshots requires the `doors` key on v2 payloads (matching how #86 extended v2 snapshots without bumping `FORMAT_VERSION`).
