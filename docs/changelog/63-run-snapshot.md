# Run snapshot, part 1 (#63)

## What changed
- Added `RunSnapshot` (`scripts/core/run_snapshot.gd`) with `capture(main)`, `validate(data)` and `restore(main, data)` for JSON-safe, versioned (`format_version = 1`) run snapshots storing seed, floor, turn counter, health (`current`, `max`, `directional_defense`), currency, sanctified floors, upgrade levels, equipped utility (`id`, `cooldown`), `boss_defeated` and `run_won`.
- Added `Main.resume_from(data)`, `Main.apply_run_snapshot(state)` and `Main.is_run_won` in `scripts/world/main.gd`. Resuming rebuilds the run to the start of the saved floor deterministically from `(run_seed, floor_index)`, keeps already-sanctified floors sanctified (including dusting the demonstration demon), and skips `_start_run()`'s defaults when called before `_ready()`.
- Added small state-restore helpers on `TurnManager` (`set_turn`), `PlayerHealth` (`restore`), `RunCurrency` (`set_total`), `Sanctification` (`sanctified_floors`), `RunUpgrades` (`restore_levels`) and `PlayerUtility` (`set_cooldown`).
- Added unit and scene tests in `tests/core/test_run_snapshot.gd` and documented the snapshot flow in `docs/ARCHITECTURE.md`.

## Why
Provides the validated, JSON-safe base for run saving while keeping snapshots small by rebuilding floor terrain and spawns from the deterministic seed.

## Affected systems
- `scripts/core/run_snapshot.gd`
- `scripts/world/main.gd`
- `scripts/core/turn_manager.gd`, `scripts/core/player_health.gd`, `scripts/core/run_currency.gd`, `scripts/core/sanctification.gd`, `scripts/core/run_upgrades.gd`, `scripts/combat/player_utility.gd`
- `tests/core/test_run_snapshot.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import` + script error scan
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- Part 1 restores to the start of the saved floor (fresh enemies, miniboss, upgrade table and floor-10 boss/beacon). Mid-floor enemy/position/warning state is deferred to #64.
- File I/O, save slots and autosave UI are deferred to #65 and #66.
