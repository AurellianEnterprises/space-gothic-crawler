# Blood pile under the caged demon (#179)

Added a dark red blood pile drawn beneath the caged demonstration demon whenever the floor is cleared of ordinary enemies and elites (matching its existing fearful state) to make floor completion immediately visible.

## What changed and why
- Added placeholder art `assets/placeholder/blood_pile_placeholder.svg` (32x32 dark red blood pool spreading around and under the 24x24 cage).
- Updated `DemonstrationDemonView` (`scripts/world/demonstration_demon_view.gd`) to render a child `BloodPile` sprite (`show_behind_parent = true`) visible only while `demon.state == DemonstrationDemon.State.FEARFUL` and hidden while menacing or after dusting. No save format changes were needed because fearful state is already derived from living enemies on reload.
- Added `test_blood_pile_tracks_fearful_state_dusting_and_reload` in `tests/world/test_demonstration_demon.gd`.

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (exit 0)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no output)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (598/598 tests passed, 88,356 asserts)

## Risks and follow-ups
- Placeholder blood pile art should be replaced during the final art pass.
