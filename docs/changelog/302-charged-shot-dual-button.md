# 302 — Charged Shot: dual-button mode toggle, aim/cancel flow and delayed charged line shot

## What changed
- **Dual-button ranged slot & cancel X (`scripts/ui/action_buttons.gd`, `scripts/input/input_config.gd`, `scripts/input/game_actions.gd`, `project.godot`, `assets/placeholder/`)**:
  - Added placeholder icons `button_ranged_charged_placeholder.svg` (charged mode) and `button_ranged_cancel_placeholder.svg` (white X on red background).
  - Replaced `InputConfig.RANGED_AIM_TINT` with the white-X-on-red cancel icon in both normal and charged aim modes.
  - Once `charged_shot` is owned, `ActionButtons` shows a smaller back button (`GameActions.RANGED_MODE`, 132×132 peeking 92 units above the right side of the 220×220 front button) partially behind the front button, with `_has_point` yielding the shared strip to the front button and staying clear of all neighboring buttons. Before `charged_shot` is owned, the ranged slot stays a single button.
  - Tapping the back button swaps between normal and charged mode without spending AP, starting a charge, or entering aim mode.
- **Charged aim cone & muzzle effect (`scripts/combat/combat_config.gd`, `scripts/combat/tunables.gd`, `scripts/combat/player_attacks.gd`, `scripts/world/knight_view.gd`, `scripts/world/movement_range_view.gd`)**:
  - Added tunables `CombatConfig.CHARGED_CONE_RANGE = 8` (longer than normal `RANGED_CONE_RANGE = 5`) and `CombatConfig.CHARGED_CONE_HALF_ANGLE_DEG = 33.75` (25% narrower than `RANGED_CONE_HALF_ANGLE_DEG = 45`), registered in `Tunables`.
  - Added `PlayerAttacks.get_charged_cone_cells()`, drawn in blue (`CHARGE_FILL`/`CHARGE_BORDER`) in `MovementRangeView`, excluding walls, closed doors, cover, and tiles without a clear shot.
  - Added a steady-intensity placeholder muzzle glow (`KnightView.charge_muzzle` at `MUZZLE_OFFSET = Vector2(-8, -7)`) visible during charged aim and until a committed shot resolves.
- **Delayed charged line shot (`scripts/core/turn_manager.gd`, `scripts/combat/player_attacks.gd`, `scripts/input/player_input.gd`, `scripts/world/main.gd`)**:
  - Added `TurnManager.actors_finished(turn)` (emitted after `_run_actor_turns` and before `turn_ended`) plus optional `defer_turn_end` / `turn_end_deferred` / `finish_turn()` so `Main` can hold the blue committed line on screen across rendered frames (`CHARGED_LINE_HOLD_SECONDS = 0.14`) after enemies move while keeping input locked (`is_waiting_for_player() == false`, including mode toggle and pause) before resolving and drawing the shot.
  - Replaced hold-and-release (`charging`, `try_charged_release`, held-charge refusals) with `PlayerAttacks.try_charged_shot_at(target)` (and `try_charged_shot()`): committing stores the extended ray through `target` up to `CHARGED_CONE_RANGE` or first blocker, draws it in blue, and ends the turn (`TurnAction.ENDS_TURN`).
  - Enemies act first; then `_on_actors_finished` resolves the shot once along the committed line against the first live enemy for `CHARGED_SHOT_DAMAGE` (single-target, no piercing; misses deal no enemy damage; a crate at the line's stop cell takes damage if no live enemy was hit). Nothing cancels a committed shot, including a lethal enemy turn.
  - Emits `charged_shot_released`, `noise_emitted`, and `ranged_resolved` at resolution so the #281 haptic and #295 `charge_release` sound fire when the shot resolves (in charged mode, `aim_toggle` is skipped on both entering and canceling aim).
- **Saves (`scripts/core/run_snapshot.gd`, `scripts/world/main.gd`)**:
  - New saves no longer write `"charging"`. Legacy saves with `"charging": true` still validate and load cleanly with no held charge or stuck aim.
  - `_on_player_acted` never autosaves when `action_points == 0`, and if `autosave()` runs while a charged line hold is active (e.g. app pause or focus loss), it flushes `turns.finish_turn()` first so saves always capture the consistent post-resolution turn state.
- **Docs (`docs/ARCHITECTURE.md`)**: updated Turn System, Input/ActionButtons, and PlayerAttacks notes for the dual-button ranged slot, cancel X, and delayed charged line shot.

## Why
Replaces the hold-across-turns Charged Shot control scheme with a clearer dual-button ranged slot, explicit cancel X, and predictive delayed charged line shot.

## Affected systems
Input (`GameActions`, `InputConfig`, `PlayerInput`), HUD (`ActionButtons`), Turn loop (`TurnManager`), Combat (`CombatConfig`, `Tunables`, `PlayerAttacks`), World visuals & wiring (`Main`, `KnightView`, `MovementRangeView`), Save loading (`RunSnapshot`).

## Tests run
- Headless Godot import + `Select-String` script error check (clean).
- Full GUT suite (updated `test_charged_shot_scene.gd`, `test_ranged_cone_scene.gd`, `test_sound_scene.gd`, `test_knight_crate_attacks.gd`, `test_boss_door_sealing.gd`).

## Risks / follow-ups
- **Mobile Charge (#274):** Because charged shots are no longer held across turns, `mobile_charge` remains in the skill tree as an inert upgrade pending a later owner decision.
- **Tunables defaults:** `CHARGED_CONE_RANGE = 8` and `CHARGED_CONE_HALF_ANGLE_DEG = 33.75` can be tuned live via `Tunables` or adjusted in `CombatConfig`.
- **Icons & muzzle effect:** Both new button icons and the muzzle glow are placeholders.
