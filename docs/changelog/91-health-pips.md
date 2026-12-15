# #91 Health pips over the Warden and the boss

## What changed and why
The Warden (12 HP) and final boss (24 HP) take multiple hits, and previously gave no visual progress readout between attacks.
- `HealthPips` (`scripts/world/health_pips.gd`): a `Node2D` attached as a child of the enemy view (`MinibossView` / `BossView`). Draws a horizontal row of crisp 3x2 px Bone (`#d9cfc1`) filled and Seam (`#3a3d4b`) empty segments inside a 1 px Void (`#14151c`) outline above the sprite, with no text, numbers, or red/blue colors.
- Each pip represents one melee hit's worth of HP (`ceil(hp / melee_damage)` via `HealthPips.pips_for()`), so the Warden shows 3 pips at base melee damage (4) and the final boss shows 6. Partial damage from ranged shots keeps the ceiling until crossing a melee-hit boundary.
- Pips stay hidden until the enemy has been seen (awake or in line of sight) or damaged, update only on `DamageableEntity.damaged`, `died`, `RunUpgrades.purchased`, and sight reveal (never in `_process`), and vanish on death.
- `MinibossView.show_miniboss()` and `BossView.show_boss()` call `HealthPips.sync_orientation()` so the bar counter-rotates and stays horizontal above the sprite regardless of facing.
- `RunUpgrades` (`scripts/core/run_upgrades.gd`) emits `purchased(basket)` after applying non-empty purchases; `Main` connects to it to recompute live enemy pips immediately when melee damage increases (e.g. buying Keen Edge on floor 10 while the boss is still alive).
- Normal enemies (`RewardConfig.Tier.NORMAL`) do not receive `HealthPips`.

## Affected systems
- `scripts/world/health_pips.gd`
- `scripts/core/run_upgrades.gd`
- `scripts/world/miniboss_view.gd`, `scripts/world/boss_view.gd`, `scripts/world/main.gd`
- `tests/world/test_health_pips.gd`, `tests/world/test_health_pips_scene.gd`
- `docs/ARCHITECTURE.md`, `docs/ART_DIRECTION.md`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` -> exit 0
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` -> no matches
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` -> 395/395 passed, 13820 asserts, exit 0

## Risks and follow-ups
- Pip dimensions (3x2 px with 1 px gap and 1 px outline, 1 px above the 24x24 sprite) are neutral placeholder defaults ready for visual tuning on device.
- When `MinibossView` / `BossView` flashes via `modulate` during `flash_hit()`, the child `HealthPips` briefly brightens along with the sprite for 0.25 s; change `flash_hit()` to `self_modulate` later if the bar should stay static during hit flashes.
- `RunUpgrades.purchased` uses the same signal name and signature as open PR #108 (`agent:gemini`), so rebasing either PR onto the other will be straightforward.
