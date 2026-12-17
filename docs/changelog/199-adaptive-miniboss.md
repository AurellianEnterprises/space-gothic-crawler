# Adaptive currency miniboss director (#199)

## What changed
- Added tunable adaptive director constants to `RewardConfig` (`scripts/combat/reward_config.gd`) and registered them in `Tunables` (`scripts/combat/tunables.gd`):
  - `CURRENCY_MINIBOSS_BASE_CHANCE` (`0.5`), `CURRENCY_MINIBOSS_MILD_CHANCE` (`0.75`), `CURRENCY_MINIBOSS_SEVERE_CHANCE` (`1.0`), and `CURRENCY_MINIBOSS_SEVERE_DEFICIT_RATIO` (`0.5`).
- Added adaptive deficit calculation helpers on `MinibossSpawner` (`scripts/enemies/miniboss_spawner.gd`):
  - `cheapest_upgrade_cost(upgrades)` finds the lowest price among currently reachable upgrades (`-1` if none remain).
  - `estimated_floor_currency(floor_index, run_seed, difficulty)` estimates kill currency obtainable from the floor's planned enemy roster (excluding the optional currency miniboss and chests).
  - `currency_room_chance(cheapest_cost, saved_currency, floor_currency)` returns 50% when there is no deficit, 75% for a mild deficit, and 100% when the deficit is strictly more than half the cheapest upgrade price.
- Updated `FloorGenerator.generate` and `_choose_currency_room` (`scripts/gen/floor_generator.gd`) to accept `currency_chance` (default `0.5`) and roll with one RNG draw on `&"currency_miniboss"` whose bit 0 reproduces the exact legacy `randi_range(0, 1)` coin flip at `0.5` while scaling monotonically to `0.75` and `1.0`. Added `eligible_currency_rooms` helper.
- Updated `Main` (`scripts/world/main.gd`) to compute `floor_currency_chance` before generating each floor (applying identically to standard and challenge runs) and updated `RunSnapshot` (`scripts/core/run_snapshot.gd`) to persist and validate optional `currency_chance` so mid-floor saves on deficit floors restore identically while keeping old saves compatible.
- Added tests in `tests/enemies/test_adaptive_miniboss.gd` and updated `tests/core/test_run_snapshot.gd`.

## Why
The optional currency miniboss previously used a flat 50% coin flip regardless of how short on kill currency the knight was. The adaptive director raises spawn odds during mild deficits and guarantees an eligible room during severe deficits while keeping fixed-seed layouts unchanged when there is no deficit.

## Affected systems
- `scripts/combat/reward_config.gd`
- `scripts/combat/tunables.gd`
- `scripts/enemies/miniboss_spawner.gd`
- `scripts/gen/floor_generator.gd`
- `scripts/world/main.gd`
- `scripts/core/run_snapshot.gd`
- `tests/enemies/test_adaptive_miniboss.gd`
- `tests/core/test_run_snapshot.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- `estimated_floor_currency` uses the pre-generation planned roster (excluding optional chests and the optional currency miniboss itself); if future optional currency sources are added, the estimate can be tuned in `MinibossSpawner.estimated_floor_currency`.
- `SimulatedFloor` (`scripts/tools/simulated_floor.gd`) currently generates floors with default `currency_chance = 0.5`; wiring the adaptive director into the balance sim can be a small follow-up if needed.
