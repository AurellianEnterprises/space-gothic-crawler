# #82 Wait/interact button highlight

## What changed and why
- Added `InputConfig.INTERACT_ACTIVE_TINT` (`Color(1.0, 0.9, 0.55)`) as the single active highlight color for all available interactions.
- Added `ActionButtons.set_interact_available(available: bool)` to apply the highlight via `self_modulate` on the wait/interact `TextureButton`, so `BUTTON_PRESSED_TINT` on `modulate` continues to compose on top without clobbering the highlight.
- Refactored `Main`'s three interaction paths (`_try_plant_cross`, `_try_open_upgrade_table`, `_try_light_beacon`) to share side-effect-free predicates (`_can_plant_cross`, `_can_open_upgrade_table`, `_can_light_beacon`) exposed via `Main.can_interact() -> bool`.
- Refreshed `ActionButtons.set_interact_available(can_interact())` event-driven on floor entry, after player actions and turn end, when the upgrade screen closes, when the Warden or final boss dies, on beacon victory, and on restart/resume (no `_process` polling).
- Added scene and unit tests in `tests/world/test_interact_highlight.gd` covering altar, upgrade table, floor-10 beacon, pressed-tint composition, and predicate-vs-execution agreement across all setups.
- Updated `docs/ARCHITECTURE.md`.

## Affected systems
- `scripts/input/input_config.gd`
- `scripts/ui/action_buttons.gd`
- `scripts/world/main.gd`
- `tests/world/test_interact_highlight.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (exit 0)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no matches)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/world/test_interact_highlight.gd -gexit` (all tests passed, exit 0)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (all tests passed, exit 0)

## Risks and follow-ups
- Tested headlessly only; visual brightness of `InputConfig.INTERACT_ACTIVE_TINT` can be tuned in `InputConfig` when testing on device.
- Door interactions will plug into `Main.can_interact()` in #92.
