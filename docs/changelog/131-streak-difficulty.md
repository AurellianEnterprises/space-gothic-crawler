# Streak difficulty changes enemy composition (#131)

## What changed
- Added capped streak difficulty (`MAX_STREAK_DIFFICULTY = 7`) and early-spawn composition helpers to `CombatConfig`, and listed all new constants in `Tunables`.
- Added deterministic `EnemySpawner.composition_plan(run_seed, floor_index, difficulty)` using a dedicated `"difficulty"` RNG stream so difficulty 0 keeps existing spawns untouched and higher difficulties increase the chance of ranged units, rush crawlers, carriers, and elites appearing earlier (plus extra ranged units and rush packs on later floors) without changing enemy health or damage.
- Enforced early-floor safety on floors 1 and 2 so at most one dangerous archetype (`RangedUnit`, `RushCrawler`, `Carrier`, `Elite`) can spawn per floor even at difficulty 7.
- Updated `RangedUnitSpawner`, `RushCrawlerSpawner`, and `EnemySpawner` to accept planned counts/flags and fall back to the elevator room (keeping `elevator_cell` free) on 4-room early floors (floors 1–3) when no non-special rooms exist, while keeping floor 4+ placements unchanged.
- Wired `Main.streak_difficulty` from `SaveSlots.win_streak(active_slot)` (capped at 7 while `SlotScreen` still displays the full streak) and stored optional `"difficulty"` in `RunSnapshot` (defaulting to 0 for legacy saves), updating snapshot validation so early carriers, acid pools, and elites validate and restore cleanly.
- Added `tests/enemies/test_streak_difficulty.gd` and updated `tests/core/test_run_snapshot.gd`.

## Why
Implements the "Streak Difficulty" and "Early-Floor Safety" design rules so win streaks raise tactical pressure through enemy composition rather than health or damage inflation, while keeping early floors fair and runs deterministic across suspend/resume.

## Affected systems
- `scripts/combat/combat_config.gd`, `scripts/combat/tunables.gd`
- `scripts/enemies/enemy_spawner.gd`, `scripts/enemies/ranged_unit_spawner.gd`, `scripts/enemies/rush_crawler_spawner.gd`
- `scripts/world/main.gd`, `scripts/core/run_snapshot.gd`
- `tests/enemies/test_streak_difficulty.gd`, `tests/core/test_run_snapshot.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (clean)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no matches)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (510/510 passing, exit 0)

## Risks / follow-ups
- Headless tests only; early-floor pacing and difficulty curve tuning should be playtested on device during the balance pass.
- Visual corruption tied to difficulty, elite ranks, and challenge runs remain out of scope.
