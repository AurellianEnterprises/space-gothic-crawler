# Spawn higher-rank elites on deeper floors and earlier at higher streak difficulty (#257)

## What changed
- Added elite rank balance config and helpers in `scripts/combat/combat_config.gd` (`ELITE_RANK2_FIRST_FLOOR = 6`, `ELITE_RANK3_FIRST_FLOOR = 8`, `ELITE_HP_PER_RANK = 2`, `elite_hp_for_rank`, `elite_rank_first_floor`) and registered the new fields in `scripts/combat/tunables.gd`.
- Added `EnemySpawner.choose_elite_rank(run_seed, floor_index, difficulty)` in `scripts/enemies/enemy_spawner.gd` using a dedicated `&"elite_rank"` RNG stream so existing enemy positions and seed fingerprints stay unchanged. Floors 1–2 always roll rank 1 even at max streak difficulty; rank 2/3 unlock from floors 6/8 at difficulty 0 and shift 1 floor earlier per +1 difficulty (clamped to floor 3+); lower ranks keep appearing through floor 10.
- Updated `Elite._init` and `Elite.restore_state` in `scripts/enemies/elite.gd` and `EnemySpawner.from_dict` so elites initialize and restore `max_hp` from `CombatConfig.elite_hp_for_rank(rank)` (+2 HP per rank above 1) while keeping damage (`ELITE_OR_MINIBOSS_DAMAGE_HALF_HEARTS`) and elite-tier currency (`RewardConfig.Tier.ELITE`) unchanged.
- Updated `RunSnapshot._valid_roster` in `scripts/core/run_snapshot.gd` to validate elite `hp` against `CombatConfig.elite_hp_for_rank(rank)` so full-HP rank 2/3 elites round-trip cleanly while rejecting out-of-range HP for each rank.
- Expanded `tests/enemies/test_elite_rank.gd` to cover difficulty-0 progression, streak-difficulty shifting, floor 1–2 safety, determinism, HP/damage/currency behavior, and rank-aware snapshot validation, and updated `_expected_hp` in `tests/enemies/test_streak_difficulty.gd` to check elites against `CombatConfig.elite_hp_for_rank(elite.rank)`.

## Why
Connects the elite rank visuals and persistence from #251 to actual run spawning so deeper floors and higher win streaks introduce tougher rank 2 and rank 3 elites without altering enemy placement or inflating enemy damage.

## Affected systems
- Combat configuration & tunables (`scripts/combat/combat_config.gd`, `scripts/combat/tunables.gd`)
- Enemy spawning & elite entity (`scripts/enemies/enemy_spawner.gd`, `scripts/enemies/elite.gd`)
- Run snapshot validation (`scripts/core/run_snapshot.gd`)

## Tests run
- `godot_console --headless --path . --import` + script error scan on `import.log` (0 errors)
- Full GUT test suite (`godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`)

## Risks / follow-ups
- Headless verification only; rank 2/3 elites do not yet have distinct abilities or kits (tracked separately as out of scope for #257).
