# Wire combat into the playable scene (#25)

## What changed
- Extended `PlayerInput.setup()` with an optional `attacks: PlayerAttacks = null` argument so `melee` and `ranged` actions call `try_melee()` and `try_ranged()` while keeping the plain `TurnAction` fallback when unset.
- Updated `Main` to create a per-floor `PlayerAttacks` registered with every spawned enemy, pass it to `PlayerInput`, remove dead enemies from `PlayerAttacks` on `died`, and clear/rebuild combat bindings on floor transitions and restarts.
- Added `AttackEffects` (`scripts/world/attack_effects.gd`) under `World` in `scenes/main.tscn` to show brief placeholder melee arc flashes (three front cells) and ranged shot lines (including misses into adjacent walls or open edges), and added `DemonView.flash_hit()` for surviving hit enemies.
- Iterated a snapshot of `_targets` in `PlayerAttacks.try_melee()` so `died` listeners can safely remove targets during multi-enemy melee swings.
- Added scene combat tests in `tests/world/test_combat_scene.gd` and a `PlayerInput` delegation test in `tests/input/test_player_input.gd`, and updated `docs/ARCHITECTURE.md`.

## Why
Melee and ranged keys/buttons previously submitted empty `TurnAction`s that cost a turn without damaging enemies or showing feedback.

## Affected systems
- `scripts/input/player_input.gd`
- `scripts/combat/player_attacks.gd`
- `scripts/world/main.gd`, `scripts/world/demon_view.gd`, `scripts/world/attack_effects.gd`
- `scenes/main.tscn`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (exit 0)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no matches)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (exit 0, 135/135 tests passing, 5128 assertions)

## Risks / follow-ups
- Headless verification only; visual timing and readability of the placeholder melee flash, ranged shot line, and demon hit flash should be sanity-checked on a physical device or interactive editor run.
- Ranged noise bubble visualization is represented by the ranged shot line for now until enemy hearing and dedicated noise bubble visuals are implemented.
