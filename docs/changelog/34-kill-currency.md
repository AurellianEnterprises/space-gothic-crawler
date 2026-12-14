# Kill currency (#34)

## What changed
- Added `RewardConfig` (`scripts/combat/reward_config.gd`) defining `Tier` (`NORMAL`, `ELITE`, `MINIBOSS`, `BOSS`) and `value_for(tier)` with owner-approved `NORMAL = 1` and placeholders (`3`, `5`, `10`) for higher tiers.
- Added `RunCurrency` (`scripts/core/run_currency.gd`) tracking `total`, `total_changed(total)`, `watch(entity, tier)`, `unwatch(entity)` and `reset()`. Awards currency once and only when `DamageableEntity.died` fires; removing or unwatching an entity without `died` awards nothing.
- Added `CurrencyCounter` (`scripts/ui/currency_counter.gd`) and `assets/placeholder/hud_currency_placeholder.svg` (24x24 bone skull token scaled by `WorldConfig.PIXEL_SCALE`) wired via `WorldConfig.CURRENCY_ICON_TEXTURE` in `scenes/main.tscn`, positioned in the top-right stack below `FloorCounter` with no text labels and updating only on `total_changed`.
- Updated `scripts/world/main.gd` with one `RunCurrency` per run (persists across elevator descents, resets on restart) and promoted the single enemy registration path to `register_enemy(enemy, view, tier = RewardConfig.Tier.NORMAL)`.
- Added unit tests (`tests/core/test_run_currency.gd`) and real-key scene tests (`tests/world/test_currency_scene.gd`), and updated `docs/ARCHITECTURE.md`.

## Why
Enemy kills are the primary run currency, and sanctification will rely on despawning enemies without emitting `died` so their currency is lost. Centralizing enemy watching in `Main.register_enemy` ensures future enemy tiers plug in without duplicating registration code.

## Affected systems
- Combat config (`scripts/combat/reward_config.gd`)
- Core run state (`scripts/core/run_currency.gd`)
- Main scene and HUD (`scenes/main.tscn`, `scripts/world/main.gd`, `scripts/world/world_config.gd`, `scripts/ui/currency_counter.gd`)
- Placeholder art (`assets/placeholder/hud_currency_placeholder.svg`)
- Documentation (`docs/ARCHITECTURE.md`)

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (exit 0)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no matches)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (exit 0, 170/170 tests passed)

## Risks / follow-ups
- Tested headlessly at 1080x1920; visual check on physical phone hardware still recommended.
- Spending currency, skill tree integration, and elite/miniboss/boss spawning are separate upcoming issues.
