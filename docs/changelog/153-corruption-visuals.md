# Station corruption visuals follow streak difficulty (#153)

## What changed
- Added a 3-stage placeholder biomechanical wall-corruption tile sheet (`assets/placeholder/tile_corruption_placeholder.svg`) using the approved space-gothic palette (no reserved colors, crisp pixel edges).
- Registered `WorldConfig.CORRUPTION_TEXTURE` in `scripts/world/world_config.gd`.
- Added `CorruptionView` (`scripts/world/corruption_view.gd`), a `TileMapLayer` child of `World` placed immediately above `FloorView` and beneath all landmarks, hazards, telegraphs, enemies and the knight in `scenes/main.tscn`.
- Wired `scripts/world/main.gd` (`_enter_floor`) to update `_corruption_view.show_corruption(floor_data.grid, streak_difficulty)` so corruption scales strictly with the active run's `streak_difficulty` (0 = intact, 7 = heavy biomechanical overgrowth across walls), stays consistent across all 10 floors, and respects challenge runs and resumed snapshots without altering enemy composition, stats, save format or RNG streams.
- Added `tests/world/test_corruption_visuals.gd` covering difficulty 0 vs 7 progression, wall-only placement and Z-order readability, floor-depth independence across floors 1–10, challenge run difficulty retention across resume and descent, and deterministic replay.

## Why
Implements Design Doc "Corruption and Difficulty" for issue #153: station-wide visual corruption grows with streak difficulty (0..7) rather than floor depth while keeping portrait gameplay readability intact.

## Affected systems
World rendering (`FloorView` / `CorruptionView`, `scenes/main.tscn`, `WorldConfig`, `scripts/world/main.gd`). No changes to combat, enemy composition, save format, or RNG streams.

## Tests run
- `godot_console --headless --path . --import` — clean, zero script errors in `import.log`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` — 548/548 passing across 71 scripts (including 6 new tests in `tests/world/test_corruption_visuals.gd`)

## Risks / follow-ups
- Placeholder wall-growth SVG art is intentionally simple and ready to be replaced during the final art pass without changing layout or logic.
- Tested headlessly; portrait readability on a physical device should be visually verified during playtesting.
- Share card corruption and streak-break station explosion remain out of scope (tracked in separate issues).
