# Issue #228: Extend the dash by 2 tiles

## What changed
- Raised `CombatConfig.PLAYER_DASH_RANGE` from `3` to `5` while keeping `PLAYER_SHORT_MOVE_RANGE` at `2`, dash cost at 2 AP (ending the turn), and the passive Dash upgrade discount at 1 AP on its 4-turn cooldown.
- Updated `SimulatedFloor` so the balance simulator dashes 3–5 walkable steps (up to `PLAYER_DASH_RANGE`) when closing on enemies instead of requiring a target strictly farther than `PLAYER_DASH_RANGE`.
- Updated `Main._on_tuned_changed` to refresh `MovementRangeView` immediately when playtest tunables (such as `PLAYER_DASH_RANGE`) change.
- Updated `docs/PROJECT_STATE.md` and `docs/ARCHITECTURE.md` to reflect the 3–5 tile dash range.
- Expanded movement, skill-effect, tile-movement scene, balance-sim, and `?tune=1` phone-tuning tests to cover 4- and 5-step dashes, 6-step rejection, 2-tile short moves, dash highlights, discounted 5-step dashes, and save-slot protection when tuning `PLAYER_DASH_RANGE`.

## Why
El Cid requested extending the dash action by 2 tiles (from 3 to 5 walkable steps) without changing dash AP cost, Dash upgrade cooldown, or 2-tile short-move range.

## Affected systems
- `scripts/combat/combat_config.gd`
- `scripts/tools/simulated_floor.gd`
- `scripts/world/main.gd`
- `docs/PROJECT_STATE.md`
- `docs/ARCHITECTURE.md`
- `tests/core/test_player_movement.gd`
- `tests/combat/test_skill_effects.gd`
- `tests/world/test_tile_movement_scene.gd`
- `tests/tools/test_balance_sim.gd`
- `tests/ui/test_tunables_panel.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no output)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks
- Extending free dashes from 3 to 5 tiles increases knight mobility across open rooms and corridors; balance-sim numbers will shift accordingly on open floors, though deterministic replays remain identical for a given seed.

## Follow-ups
- None.
