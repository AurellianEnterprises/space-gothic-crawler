# #279 Boss hazards that hit allied enemies: final boss lane strip and Warden vent

## What changed
- Added `BossHazard` (`scripts/hazards/boss_hazard.gd`), a short-lived floor hazard (`BOSS_LANE` for 2 turns, `WARDEN_VENT` for 1 turn) with `affects_enemies = true` and owner immunity (`is_immune`) so the Final Boss is immune to its own lane strip and the Warden is immune to its own vent while allied enemies take `HAZARD_ENEMY_DAMAGE`.
- Added `CombatConfig` timing constants (`MINIBOSS_VENT_EVERY_N_TURNS = 5`, `WARDEN_VENT_HAZARD_TURNS = 1`, `BOSS_LANE_HAZARD_TURNS = 2`) and registered them in `Tunables`.
- Updated `FinalBoss` (`scripts/enemies/final_boss.gd`) so resolving a red-telegraphed lane shot emits `lane_hazard_spawned` and leaves a 2-turn burning/corrupted strip on the lane cells without double-hitting the knight on the resolve turn.
- Updated `Miniboss` (`scripts/enemies/miniboss.gd`) so the upgrade-table Warden telegraphs a surrounding vent in red every `MINIBOSS_VENT_EVERY_N_TURNS` turns and resolves it into a 1-turn hazard; currency-room guards (`guards_currency = true`) never vent.
- Added `HazardField.hard_blocks_enemy` and `GridMapData.is_hard_hazard_blocked_for_enemy` and updated allied enemy pathfinding (`BasicDemon`, `Elite`, `SwarmUnit`, `RushCrawler`, `RangedUnit`, `DiagonalShooter`, `Grenadier`) so allies detour around boss hazards when another safe route exists, cross boss hazards when it is the only route toward their goal, and continue to wait before ordinary floor hazards.
- Added placeholder visuals (`assets/placeholder/tile_boss_lane_placeholder.svg`, `assets/placeholder/tile_warden_vent_placeholder.svg`), wired `HazardView`, `Main`, `SimulatedFloor`, and optional `RunSnapshot` serialization/validation (`boss_hazards`, plus optional `next_vent_turn` and `vent_warning` on `miniboss`).
- Added comprehensive unit, scene, routing, determinism, and save/restore tests in `tests/hazards/test_boss_hazards.gd`.

## Why
Implements the design doc's "Hazard Faction Rules" exceptions for the Warden and final boss, and El Cid's enemy routing rule for boss hazards vs ordinary floor hazards.

## Affected systems
- `scripts/hazards/boss_hazard.gd`
- `scripts/hazards/hazard_field.gd`
- `scripts/core/grid_map_data.gd`
- `scripts/core/run_snapshot.gd`
- `scripts/combat/combat_config.gd`
- `scripts/combat/tunables.gd`
- `scripts/enemies/telegraphed_attack.gd`
- `scripts/enemies/final_boss.gd`
- `scripts/enemies/miniboss.gd`
- `scripts/enemies/basic_demon.gd`
- `scripts/enemies/elite.gd`
- `scripts/enemies/swarm_unit.gd`
- `scripts/enemies/rush_crawler.gd`
- `scripts/enemies/ranged_unit.gd`
- `scripts/enemies/diagonal_shooter.gd`
- `scripts/enemies/grenadier.gd`
- `scripts/world/main.gd`
- `scripts/world/hazard_view.gd`
- `scripts/tools/simulated_floor.gd`
- `assets/placeholder/tile_boss_lane_placeholder.svg`
- `assets/placeholder/tile_warden_vent_placeholder.svg`
- `tests/hazards/test_boss_hazards.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no output)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (869/869 passing)

## Risks
- Visuals use placeholder SVG art (`tile_boss_lane_placeholder.svg` and `tile_warden_vent_placeholder.svg`); final-candidate art remains future work.
- Warden vent cadence (`MINIBOSS_VENT_EVERY_N_TURNS = 5`) is exposed in `CombatConfig`/`Tunables` for balance tuning.

## Follow-ups
- None.
