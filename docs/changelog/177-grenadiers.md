# Grenadier enemies (#177)

Added grenadier enemies in four hazard-matched types (`electric`, `fire`, `vacuum`, `acid`) starting on floor 5 to punish hallway camping without changing hallway layouts or existing enemies and hazards.

## What changed and why
- Added `Grenadier` (`scripts/enemies/grenadier.gd`) with 2 HP, 1 half-heart damage (where a type deals damage), Manhattan throw range 5, off-axis Bresenham line-of-sight throwing over pillars, crates, and other enemies (still blocked by walls and closed doors), 1-turn red telegraphing via `TelegraphedAttack`/`TelegraphBoard`, adjacent retreat, no melee attack, and 5-turn survival cooldown (keeping distance >= 3, stepping off the knight's row/column, preferring cover that blocks the knight's view, and never walking adjacent on purpose, with deterministic N/E/S/W tie-breaking).
- Implemented all four grenade behaviors affecting only the knight: electric 2-3 tile strip following hallway direction (deterministic in rooms), fire single-tile blast, vacuum landing blast with 1-2 cardinal tile pull blocked by walls/closed doors/cover (and breach-pull warning cancellation), and acid 5x5 square marking spawning up to 5 seeded 3-turn `AcidPool` tiles excluding walls, closed doors, and cover.
- Wired spawning from floor 5 on a dedicated `&"grenadiers"` RNG stream in `EnemySpawner` (placed after floor hazards and before `Carrier` so all existing enemy and hazard layouts stay unchanged), registered balance constants and floor counts in `CombatConfig`/`Tunables`, added four distinct placeholder SVGs plus `GrenadierView` and blast flashes in `AttackEffects`, and integrated into `Main`, `RunSnapshot` (including multi-pool acid saves and grenadier state validation), and `SimulatedFloor`.

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (exit 0)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no output)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (609/609 tests passed, 90,783 asserts)

## Risks and follow-ups
- Placeholder art and balance counts (1 on floors 5-7, 2 on floors 8-10) should be reviewed during playtesting and art passes.
