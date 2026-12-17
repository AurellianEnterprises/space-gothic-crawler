# Tunable cap on the herding detour (#207)

## What changed
- Added `CombatConfig.HERD_MAX_EXTRA_STEPS` with default `-1` (no cap) and registered it in `Tunables` under `ENEMIES`.
- Updated `BasicDemon` (`herd_max_extra_steps`, defaulting to `CombatConfig.HERD_MAX_EXTRA_STEPS`): when `herd_max_extra_steps >= 0` and the herd route is longer than the direct route plus `herd_max_extra_steps`, the demon falls back to chasing directly (reusing the computed direct path).
- When `herd_max_extra_steps < 0` (the default `-1`), herding behavior and pathfinding work are unchanged.

## Why
Playtesting can now shorten herding detours via a tunable cap without code changes, while keeping default behavior unchanged.

## Affected systems
- Balance config and tunables: `scripts/combat/combat_config.gd`, `scripts/combat/tunables.gd`
- Basic demon AI: `scripts/enemies/basic_demon.gd`
- Tests: `tests/enemies/test_basic_demon_herding.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` + `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no output)
- Full GUT suite: 722/722 passing across 88 scripts (including 12/12 in `tests/enemies/test_basic_demon_herding.gd` and 6/6 in `test_tunables` / `test_tunables_panel`)

## Risks / follow-ups
- None. Default `-1` preserves existing behavior; actual cap tuning belongs to playtesting and #209.
