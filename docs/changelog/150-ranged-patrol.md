# Ranged unit patrol after investigating noise (#150)

## What changed
- Extracted `Elite.choose_patrol_cell()` in `scripts/enemies/elite.gd` so both elites and ranged units share one deterministic Manhattan-radius-2 patrol step selector.
- Updated `RangedUnit` (`scripts/enemies/ranged_unit.gd`) to stay awake and patrol near the investigated noise cell when an investigation ends without seeing the knight.
- Seeing the knight clears `patrolling` and resumes normal ranged combat; hearing a new noise exits patrol and starts a new investigation toward the new source.
- Saved and restored `patrolling` alongside `investigate` in `RangedUnit.to_dict()` / `restore_state()`, and updated `RunSnapshot._valid_investigation()` so older saves without `patrolling` (or `investigate`) remain loadable while malformed patrol states are rejected.

## Why
Matches the approved design ("Enemy Noise Reactions", Ranged Area-Denial Enemies) and avoids duplicating elite patrol logic after #149 merged.

## Affected systems
- Ranged enemy AI (`scripts/enemies/ranged_unit.gd`)
- Shared patrol selection helper on `Elite` (`scripts/enemies/elite.gd`)
- Mid-floor save validation (`scripts/core/run_snapshot.gd`)

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- Same as elites (#149): if an unreachable noise leaves a ranged unit farther than Manhattan distance 2 from the noise cell, no adjacent cell is in range so it waits awake until it sees the knight or hears a new noise.
