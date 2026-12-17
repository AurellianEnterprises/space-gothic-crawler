# Tile movement, grid highlights, and step-through hazards (#185)

## What changed
- Added tunable `CombatConfig.PLAYER_SHORT_MOVE_RANGE := 2` and `CombatConfig.PLAYER_DASH_RANGE := 3` and registered both in `Tunables`.
- Extended `PlayerMovement` with deterministic N/E/S/W BFS reachability and shortest paths (`reachable_cells`, `find_path`, `can_move_to`, `try_move_to`) that never pass through walls, closed doors, cover, or living enemies, face the knight along the last step, and support a per-step callback.
- Added `TurnAction.ENDS_TURN` so free 3-step dashes spend all remaining AP (2 AP) and end the turn while 1-tile moves and 1–2 step short moves spend 1 AP.
- Added `HazardField.resolve_player_step`, `HazardField.was_step_hit` / `mark_step_hit`, `SpikeTrap.update_player_step`, and `VacuumBreach.pull_player` so active (`Phase.ON`) hazards, spike traps, and acid pools resolve immediately on every tile crossed during a move or dash (stopping movement early on death, elevator entry, or a vacuum breach pull) without double-damaging the stopping tile, advancing hazard phase timers more than once per full turn, consuming pending enemy spike-trap entries when the knight steps elsewhere, or re-applying acid damage after a mid-turn autosave/resume (`RunSnapshot` preserves optional `step_hit` on `acid_pools`).
- Added `MovementRangeView` (`World/MovementRangeView`) drawing reachable short-move tiles (emerald green) and dash tiles (amber gold) — distinct from each other and avoiding red and blue — refreshed on AP/position/door/enemy changes and cleared during enemy turns, death, or victory.
- Updated `InputConfig`, `GestureClassifier`, `TouchGestures`, and `PlayerInput` so swipes still move 1 tile (1 AP, unchanged dead zone), tapping a side of the knight's own tile turns in place (1 AP; `InputConfig.TAP_DEAD_ZONE` reduced from `48.0` to `12.0` viewport units so the 60-unit half-tile knight cell still leaves a usable 48-unit directional tap band around center), and tapping a highlighted grid tile dispatches a tile-move action.

## Why
Implements Part 2 of #183 so navigating larger floors uses XCOM-style reachable tile moves and dashes while preserving tactical hazard awareness and clean input abstraction.

## Affected systems
- Combat config & tunables (`combat_config.gd`, `tunables.gd`)
- Core turn/movement & save (`turn_action.gd`, `player_movement.gd`, `run_snapshot.gd`)
- Hazards (`hazard_field.gd`, `spike_trap.gd`, `vacuum_breach.gd`)
- Input (`input_config.gd`, `gesture_classifier.gd`, `touch_gestures.gd`, `player_input.gd`)
- World/scene (`movement_range_view.gd`, `scenes/main.tscn`, `main.gd`)

## Tests run
- Headless Godot import and script error scan (`import.log`).
- Full GUT test suite including updated gesture/hint/snapshot tests, expanded `test_player_movement.gd`, and new `test_tile_movement_scene.gd`.

## Risks and follow-ups
- Visual readability of highlight colors and tap-to-turn comfort on physical iOS screens should be checked on device.
- Discounted Dash upgrade rework, Run and Gun, and ranged cone aiming follow in #186 and #187.
