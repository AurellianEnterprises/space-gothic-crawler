# Phone tuning screen on the play link (#209)

## What changed
- Converted balance constants in `CombatConfig`, `RewardConfig`, and `UpgradeConfig` to session-mutable `static var`s (keeping structural constants `BOSS_FLOOR`, `MAX_STREAK_DIFFICULTY`, and `HALF_HEARTS_PER_HEART` read-only).
- Extended `Tunables` (`scripts/combat/tunables.gd`) with `?tune=1` query detection (`requested`, `is_url_requested`), lazy default capture, bounded live editing (`set_value`, `step_value`), `reset_all()`, and `is_tuned()` detection against defaults.
- Added touch-sized controls (`-`, `+`, `Flip`, `Reset`, `Close`) and a header status bar to `TunablesPanel` (`scripts/ui/tunables_panel.gd`), updating derived rows (floor counts, upgrade price curves) live and returning cleanly to the pause menu on `Close` or `Escape`.
- Added a hidden **Tune** button to `PauseMenu` (`scripts/ui/pause_menu.gd`) that only appears when `?tune=1` is active.
- Added a small HUD `TUNED` badge (`scripts/ui/tuned_badge.gd`, wired in `scenes/main.tscn` and `scripts/world/main.gd`) and a `TUNED` debrief badge on `ShareCard` (`scripts/ui/share_card.gd`) that appear only while any tunable differs from its compiled default.
- Added unit and scene tests in `tests/combat/test_tunables.gd` and `tests/ui/test_tunables_panel.gd`.

## Why
Allows playtesting balance adjustments directly on a phone using the GitHub Pages release web build via `?tune=1`, without exposing tuning controls to normal players or persisting temporary tweaks to disk.

## Affected systems
- Balance configuration (`scripts/combat/combat_config.gd`, `scripts/combat/reward_config.gd`, `scripts/core/upgrade_config.gd`, `scripts/combat/tunables.gd`)
- Pause menu, tunables panel, HUD badge, and share card (`scripts/ui/pause_menu.gd`, `scripts/ui/tunables_panel.gd`, `scripts/ui/tuned_badge.gd`, `scripts/ui/share_card.gd`, `scenes/main.tscn`, `scripts/world/main.gd`)

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- Tuning is session-only and never written to save slots or `settings.cfg`; if a playtester raises a structural cap (such as starting max hearts or enemy HP) mid-run, autosaves a slot, and reloads the browser, strict snapshot validation on the default config may reject that slot save as out of bounds.
- No save schema changes or planned follow-ups.
