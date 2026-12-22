# #269 Destructible crates, part 1 of 4: grid state and snapshots

## What changed
- Added crate durability constants and helper to `scripts/combat/combat_config.gd` (`CRATE_HP_IN_MELEE_HITS := 2`, `ENEMY_CRATE_DAMAGE_NUMERATOR := 3`, and `crate_max_half_points()` returning 16 half-points) and registered the new entries in `scripts/combat/tunables.gd`.
- Added crate damage and breakage state to `scripts/core/grid_map_data.gd`: `crate_hp`, `broken_crates`, `get_crate_hp()`, `damage_crate()`, and signals `crate_hit(cell, remaining_half_points)` and `crate_broken(cell)`. Breaking a crate erases it from `cover` and `crate_hp`, records it in `broken_crates`, and turns the cell into walkable `Cell.FLOOR`. Pillars and non-cover cells are ignored.
- Added optional mid-floor save/load support in `scripts/core/run_snapshot.gd` for `crate_hp` and `broken_crates` (omitted when empty so untouched saves keep their existing shape), kept `with_cover` true when all generated crates on a floor are broken, applied crate state after floor-start hazard reconstruction and before occupancy validation, and rejected malformed crate entries or actors occupying unbroken crates.
- Added unit and snapshot tests in `tests/core/test_crate_state.gd`.

## Why
Provides the half-point crate HP model, breakage rule, and save/load persistence as the foundation for parts 2-4 of destructible crates without changing combat, visuals, or floor generation yet.

## Affected systems
- `scripts/combat/combat_config.gd`
- `scripts/combat/tunables.gd`
- `scripts/core/grid_map_data.gd`
- `scripts/core/run_snapshot.gd`
- `tests/core/test_crate_state.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no output)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (824/824 passing)

## Risks
- `crate_hit(cell, 0)` fires just before `crate_broken(cell)` on the breaking hit (matching `DamageableEntity.damaged` / `died`); part 2 sound/crack listeners should check `remaining_half_points > 0` if they want a separate non-breaking hit sound.

## Follow-ups
- #270 (part 2): knight attacks damaging crates, cracked/broken visual and audio feedback, and deterministic drops.
- #271 (part 3): enemy telegraphs and grenades damaging crates.
- #272 (part 4): enemy chase bashing of crates.
