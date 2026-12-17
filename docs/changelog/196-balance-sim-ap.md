# Balance sim: action points, streak difficulty and noise (#196)

## What changed
- Updated `SimulatedFloor` (`scripts/tools/simulated_floor.gd`) to mirror `Main` across action points, difficulty, noise, hazards, and pickups:
  - Uses 2-AP turns via `TurnManager` and `PlayerMovement.try_move_to` (1-AP 1–2 tile short moves, 2-AP 3-tile free dashes, and 1-AP discounted dashes when the Dash upgrade is ready), with step-through hazard and potion pickup resolution via `_on_move_step`.
  - Accepts `difficulty` (`0..7`, clamped via `CombatConfig.difficulty_for_streak`) and passes it to `EnemySpawner.initial_roster` so enemy composition matches `Main`.
  - Wires `NoiseBus` with `grid` for closed-door damping on ranged shots, door toggles, and broken doors, registers/unregisters enemy listeners, and runs `AggroSpread.spread` at the end of each full turn.
  - Places and activates all floor hazards (electric floors, fire vents, vacuum breaches, spike traps) plus chests and potions in the same order as `Main`, lets the bot open chests it stands on/faces and drink held potions when hurt, and attributes actual half-hearts lost per enemy kind and per hazard kind.
- Added `HazardField.active_hazard` (`scripts/hazards/hazard_field.gd`) so hit callbacks can identify the exact hazard dealing damage without changing any existing callback signature.
- Fixed `Grenadier._strip_along` (`scripts/enemies/grenadier.gd`, #214) to return explicitly typed `Array[Vector2i]` values instead of ternary array literals (which evaluated as untyped `Array` and caused a runtime script error when electric grenadiers targeted tiles against walls), and replaced the direct `RngService` autoload identifier fallback in `Grenadier._choose_acid_cells` with a `SceneTree.root` lookup so standalone `SceneTree` scripts like `balance_sim.gd` compile cleanly without autoloads while keeping identical runtime behavior.
- Updated `scripts/tools/balance_sim.gd` to accept `--difficulty=0..7` (default `0`), carry held potions between cleared floors, track potions drunk, chests opened, damage by enemy kind, and damage by hazard kind, and output per-floor summary, enemy-damage, and hazard-damage tables to stdout and `build/balance_report.txt`.
- Updated and expanded `tests/tools/test_balance_sim.gd` covering 2-AP short moves and dashes, `--difficulty=N` validation and composition parity with `Main`, noise and closed-door damping, per-enemy/per-hazard damage reporting and totals accounting, and deterministic repeats; added `test_electric_strip_near_walls_covers_one_sided_strips_in_both_orientations` in `tests/enemies/test_grenadier.gd`.

## Why
The balance simulator still moved one tile at a time without 2-AP short moves/dashes, always ran at difficulty 0, lacked noise/closed-door damping and active floor hazards, and reported only total hearts lost without enemy/hazard breakdown or chest/potion counts.

## Affected systems
- `scripts/tools/balance_sim.gd`
- `scripts/tools/simulated_floor.gd`
- `scripts/hazards/hazard_field.gd`
- `scripts/enemies/grenadier.gd`
- `tests/tools/test_balance_sim.gd`
- `tests/enemies/test_grenadier.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- `godot_console --headless --path . -s scripts/tools/balance_sim.gd -- --seeds=3 --difficulty=0`
- `godot_console --headless --path . -s scripts/tools/balance_sim.gd -- --seeds=3 --difficulty=7` (verified zero script errors)

## Risks / follow-ups
- The scripted bot remains intentionally simple (moves toward the nearest enemy, does not dodge hazards or telegraphs, and only opens chests it passes or faces). Reports remain comparative baselines rather than absolute difficulty verdicts.
