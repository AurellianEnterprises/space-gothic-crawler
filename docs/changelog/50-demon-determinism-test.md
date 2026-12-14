# Strengthen demon determinism test (#50)

## What changed & why
Updated `test_same_seed_and_actions_produce_identical_demon_positions` and `_simulate_floor` in `tests/enemies/test_basic_demon.gd` so the determinism check also tracks demon `awake` state and spawn positions across the trace, asserting that at least one demon wakes up and moves during the scripted run.

The previous scripted action sequence on seed 42, floor 3 never brought any demon into line of sight, so the determinism check was comparing two runs where all demons stayed asleep. Replaced the action sequence on the same seed (42) and floor (3) with `[W, S, S, S, S, E, E, E, S, S, W, W, N, E, S, S]`, which wakes a demon on turn 1 and drives multi-turn chasing.

## Affected systems
- Tests only (`tests/enemies/test_basic_demon.gd`). No game code changed.

## Tests run
- `godot_console --headless --path . --import` + script error scan: no errors.
- Full GUT suite (`addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`): 195/195 passed.
- Sanity check: confirmed both new assertions fail both on the original action list and when waking is temporarily disabled in `BasicDemon.take_turn` (reverted immediately afterward).

## Risks & follow-ups
- None. If floor generation or enemy spawning changes for seed 42 floor 3, the scripted actions may need updating.
