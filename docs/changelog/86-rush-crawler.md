# #86 Rush crawler enemy

## What changed
- Added `RushCrawler` (`scripts/enemies/rush_crawler.gd`, `DamageableEntity`) with 1 HP, line-of-sight waking, cardinal adjacent attacks, 2-tile-gap jump setup pause (marking the two gap tiles and the knight's tile red on `TelegraphBoard`), next-turn jump onto the 2nd gap tile (hitting if the knight stayed on the remembered tile, missing if the knight sidestepped, staying paused if another enemy occupies the landing tile, and never entering the knight's cell), and shortest-path BFS movement toward adjacent or jump-setup tiles.
- Added `RushCrawlerSpawner` (`scripts/enemies/rush_crawler_spawner.gd`) on a private `&"rush"` RNG stream spawning one pack of 4 from floor 4 onward, avoiding the start, altar, upgrade-table and elevator/beacon rooms as well as occupied cells so existing enemy placements stay unchanged.
- Added `RushView` (`scripts/world/rush_view.gd`) with two 24x24 placeholder SVGs (`enemy_rush_placeholder.svg` and `enemy_rush_crouch_placeholder.svg`) showing a low many-legged silhouette and coiled crouch state, plus hit flash.
- Wired `RushCrawler` into `EnemySpawner`, `Main`, `SimulatedFloor`, `CombatConfig`, `Tunables`, `WorldConfig`, and mid-floor `RunSnapshot` serialization/validation (including `paused` and remembered jump line).
- Updated `docs/ARCHITECTURE.md` (Enemies section) and added unit, spawner, snapshot, determinism, and scene tests in `tests/enemies/test_rush_crawler.gd` and `tests/core/test_run_snapshot.gd`.

## Why
Introduces the low-health rush unit archetype (pack threat with telegraphed gap-closing jumps that never move and attack in the same turn) per the approved design doc and owner decision on Dec 14, 2026.

## Affected systems
- Enemies (`RushCrawler`, `RushCrawlerSpawner`, `EnemySpawner`)
- Combat balance (`CombatConfig`, `Tunables`)
- World & rendering (`Main`, `RushView`, `WorldConfig`, placeholder SVGs)
- Save/resume (`RunSnapshot`)
- Balance simulation (`SimulatedFloor`)

## Tests run
- `godot_console --headless --path . --import` -> exit 0, 0 script errors in `import.log`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` -> 347/347 tests passing (12,740 assertions, 0 leaked instances, exit 0)

## Risks / follow-ups
- Placeholder SVGs and crouch readability at phone size are unverified on a physical iOS device (tests verify texture switching and 24x24 dimensions headlessly).
- Balance numbers (`RUSH_CRAWLER_HP = 1`, `RUSH_JUMP_GAP = 2`, `RUSH_PACK_SIZE = 4`, `RUSH_FIRST_FLOOR = 4`) are placeholders in `CombatConfig` / `Tunables` for later tuning.
- Noise reactions, hazard avoidance, and special pack movement are deferred to the balancing pass.
