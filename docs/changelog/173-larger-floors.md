# Larger rooms and floors in random generation (#173)

## What changed
- Updated `FloorGenerator` (`scripts/gen/floor_generator.gd`) to increase room-center spacing (`PITCH`) from `9` to `12`, room radii from `1..3` (3–7 tiles per side) to `2..4` (5–9 tiles per side), and floor row count from `2 + floori((floor_index - 1) / 3.0)` to `3 + floori((floor_index - 1) / 3.0)`.
- Floor room counts are now 6 on floors 1–3, 8 on floors 4–6, 10 on floors 7–9, and 12 on floor 10 while keeping floors 2 rooms wide (`COLUMNS = 2`).
- Added generator, placement, and snapshot compatibility tests in `tests/gen/test_floor_generator.gd`, and updated scene/unit tests whose assertions assumed floors 1–3 had only 4 rooms (no optional currency room) or shorter walk distances.

## Why
Larger rooms and an extra row of rooms give combat, cover, hazards, and exploration more breathing room without widening the portrait layout.

## Affected systems
- Floor generation (`scripts/gen/floor_generator.gd`)
- Mid-floor save validation (unchanged logic in `scripts/core/run_snapshot.gd`; verified to reload new-layout saves and reject incompatible older-layout saves)
- Generator and scene tests (`tests/gen/test_floor_generator.gd`, `tests/enemies/test_basic_demon.gd`, `tests/enemies/test_swarm_unit.gd`, `tests/ui/test_slot_screen.gd`, `tests/world/test_*.gd`)

## Tests run
- `godot_console --headless --path . --import`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks and follow-ups
- Existing seeds generate different layouts than before, and pre-change mid-floor saves whose doors or coordinates no longer fit the new 12-pitch grid are rejected on load.
- Floors 1–3 now have non-special side rooms, so optional currency rooms and cover (from floor 3) can appear more consistently; playtest pacing and enemy density on device.
