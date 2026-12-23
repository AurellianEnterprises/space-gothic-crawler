# 294 — Higher-rank elite kill currency

## What changed
- Added tunable kill-currency values `ELITE_RANK2_KILL_CURRENCY` (4) and
  `ELITE_RANK3_KILL_CURRENCY` (5) alongside `ELITE_KILL_CURRENCY` (3) in
  `RewardConfig`, with helper `RewardConfig.elite_value_for_rank(rank)`.
- Registered the two new reward values in `Tunables` under `Rewards`.
- Updated `RunCurrency.watch()` so `Tier.ELITE` `Elite` enemies award
  `RewardConfig.elite_value_for_rank(entity.rank)` on death (3, 4 or 5 for
  ranks 1, 2 and 3).
- Left `MinibossSpawner.estimated_floor_currency()` using `ELITE_KILL_CURRENCY`
  so the currency miniboss director never overestimates floor earnings.

## Why
The game design calls for higher-rank elites to award moderately increased kill
currency compared to rank 1 elites.

## Affected systems
- `scripts/combat/reward_config.gd`
- `scripts/combat/tunables.gd`
- `scripts/core/run_currency.gd`
- `tests/core/test_run_currency.gd`, `tests/core/test_run_snapshot.gd`,
  `tests/enemies/test_elite_rank.gd`

## Tests run
- Headless project import and script error check (`import.log`).
- Full GUT test suite (`tests/`).

## Risks / follow-ups
- None. Normal enemies, minibosses, bosses, chests, crate drops, sanctification,
  save compatibility and seed fingerprints are unchanged.
