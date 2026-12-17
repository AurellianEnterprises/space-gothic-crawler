# #187 Ranged cone aiming

Replaced straight-line ranged firing with an aim-mode cone pointed along the knight's
facing direction (default tunable range 5 tiles, half-angle 45 degrees in `CombatConfig`
and `Tunables`).

## What changed
- Added `CombatConfig.RANGED_CONE_RANGE` (5) and `CombatConfig.RANGED_CONE_HALF_ANGLE_DEG` (45)
  and registered both in `Tunables`.
- Added cone geometry (`is_cell_in_cone`, `get_ranged_cone_cells`) and targeted cone shots
  (`try_ranged_at`) in `PlayerAttacks`, using integer-scaled Bresenham line-of-fire blocked
  by walls, closed doors, pillars, and crates (`GridMapData.cover`), hitting the first living
  enemy (or first two with `piercing_shot`).
- Wired aim-mode toggling on `GameActions.RANGED` in `PlayerInput` (ranged button or ranged
  key toggles aim mode without spending AP; pressing again cancels; tapping or left-clicking a
  highlighted cone tile fires and exits aim mode; integrates with Run and Gun's 1-AP move/turn
  restriction).
- Added desktop left-click support alongside touch in `TouchGestures` while filtering emulated
  duplicate pointer events.
- Added active ranged-button tinting (`InputConfig.RANGED_AIM_TINT`) in `ActionButtons`, a
  third non-red, non-blue aiming highlight (`MovementRangeView.show_aim_cone`) replacing
  move/dash highlights while aiming, angled shot tracers in `AttackEffects`, cone targeting
  in `SimulatedFloor`, and updated `docs/ARCHITECTURE.md`.

## Affected systems
- Combat (`combat_config.gd`, `tunables.gd`, `player_attacks.gd`)
- Input and UI (`input_config.gd`, `touch_gestures.gd`, `player_input.gd`, `action_buttons.gd`)
- World and tools (`movement_range_view.gd`, `attack_effects.gd`, `main.gd`, `simulated_floor.gd`)

## Tests run
- Headless Godot import and script error scan (`import.log`: 0 errors)
- Full GUT test suite including new cone unit tests (`tests/combat/test_player_attacks.gd`)
  and scene tests (`tests/world/test_ranged_cone_scene.gd`)

## Risks and follow-ups
- Headless tests only; physical iOS/iPad touch ergonomics and visual feel of cone colors
  and range remain subject to manual playtest tuning.
