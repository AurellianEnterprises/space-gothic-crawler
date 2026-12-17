# Phone tuning screen on the play link (#209)

## What changed
- Converted balance constants in `CombatConfig`, `RewardConfig`, and `UpgradeConfig` to session-mutable `static var`s (keeping structural constants `BOSS_FLOOR`, `MAX_STREAK_DIFFICULTY`, and `HALF_HEARTS_PER_HEART` read-only).
- Extended `Tunables` (`scripts/combat/tunables.gd`) with `?tune=1` query detection (`requested`, `is_url_requested`), lazy default capture, bounded live editing (`set_value`, `step_value`), `reset_all()`, `with_defaults()`, and `is_tuned()` detection against defaults.
- Added touch-sized controls (`-`, `+`, `Flip`, `Reset`, `Close`) and a header status bar to `TunablesPanel` (`scripts/ui/tunables_panel.gd`), updating derived rows (floor counts, upgrade price curves) live and returning cleanly to the pause menu on `Close` or `Escape`.
- Added a hidden **Tune** button to `PauseMenu` (`scripts/ui/pause_menu.gd`) that only appears when `?tune=1` is active.
- Added a small HUD `TUNED` badge (`scripts/ui/tuned_badge.gd`, wired in `scenes/main.tscn` and `scripts/world/main.gd`) and a `TUNED` debrief badge on `ShareCard` (`scripts/ui/share_card.gd`) that appear only while any tunable differs from its compiled default.
- Updated `scripts/world/main.gd` so the action-point HUD dynamically adds and hides action-point pips when `PLAYER_ACTION_POINTS` or active `turns.action_points` changes, and protected save slots and persistent slot progress from runs touched by tuning (including after mid-run reset).
- Updated `RunSnapshot` (`scripts/core/run_snapshot.gd`) and `Main.apply_run_snapshot()` (`scripts/world/main.gd`) to validate and restore snapshots against compiled defaults via `Tunables.with_defaults()`, ensuring incompatible tuned state is never accepted into saves and existing clean saves stay readable even when tunables are lowered.
- Added unit and scene tests in `tests/combat/test_tunables.gd` and `tests/ui/test_tunables_panel.gd`.

## Why
Allows playtesting balance adjustments directly on a phone using the GitHub Pages release web build via `?tune=1`, without exposing tuning controls to normal players, persisting temporary tweaks to disk, or corrupting resumable save slots.

## Affected systems
- Balance configuration (`scripts/combat/combat_config.gd`, `scripts/combat/reward_config.gd`, `scripts/core/upgrade_config.gd`, `scripts/combat/tunables.gd`)
- Save snapshot validation and slot persistence (`scripts/core/run_snapshot.gd`, `scripts/world/main.gd`)
- Pause menu, tunables panel, HUD badge, action-point pips, and share card (`scripts/ui/pause_menu.gd`, `scripts/ui/tunables_panel.gd`, `scripts/ui/tuned_badge.gd`, `scripts/ui/share_card.gd`, `scenes/main.tscn`, `scripts/world/main.gd`)

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- `JavaScriptBridge.eval('window.location.search')` is exercised via `Tunables.requested()` and `Tunables.url_search_override` in headless tests rather than a live browser; the web call mirrors `PlaceholderGallery` in `slot_screen.gd`.
- No save schema changes or planned follow-ups.
