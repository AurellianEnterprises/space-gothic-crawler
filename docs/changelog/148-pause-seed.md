# Show the run seed in the pause menu (#148)

## What changed
- Added a plain-text `SeedLabel` (`Label`, `MOUSE_FILTER_IGNORE`) to `PauseMenu` (`scripts/ui/pause_menu.gd`) inside the centered pause button column, displaying `"Seed <run_seed>"` whenever the menu opens and hiding automatically while the skill tree view is shown.
- Updated `PauseMenu.open(upgrades, discovered, run_seed)` (with default `run_seed = 0` for backwards compatibility) and passed `run_seed` from `Main._open_pause()` (`scripts/world/main.gd`), which reflects the active run's seed for normal, resumed, restarted, and challenge runs.
- Added tests in `tests/ui/test_pause_menu.gd` covering the normal run seed readout, viewport containment, skill-tree toggle visibility, seed update after restart, and challenge-run replayed seed (including after challenge restart).

## Why
The design doc ("Procedural Generation and Seeds") specifies that the run seed should be visible from the pause menu rather than only in the F3 debug overlay.

## Affected systems
- `scripts/ui/pause_menu.gd`
- `scripts/world/main.gd`
- `tests/ui/test_pause_menu.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (clean)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no matches)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (all passing, including new tests in `tests/ui/test_pause_menu.gd`)

## Risks / follow-ups
- Checked headlessly only; visual spacing and contrast on a phone portrait screen should be confirmed during a device check.
- `DebugOverlay` is unchanged.
