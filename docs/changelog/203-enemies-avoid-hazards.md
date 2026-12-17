# #203 Enemies step around active hazards

Awake enemies now avoid walking onto floor hazards that hurt enemies when those
hazards are live now or will be live on the next turn (including always-on
spikes). When no safe path exists, they wait instead of stepping into danger.
Shove, vacuum pulls, enemy-made acid, Rush Crawler jumps, the Warden and the
final boss are unchanged.

## Affected systems
- `Hazard.next_phase()` and `HazardField.blocks_enemy(cell)` report whether an
  enemy-damaging hazard on a tile is `ON` now or after the next `advance()`.
- `GridMapData.hazard_blocks_enemy` / `is_hazard_blocked_for_enemy(cell)` exposes
  that check to enemy movement without altering `is_walkable` or adding circular
  script dependencies; `Main._enter_floor()` wires it to `hazard_field.blocks_enemy`.
- `BasicDemon` (including `Carrier` and `SlowSwipe`), `Elite`, `SwarmUnit`,
  `RushCrawler` (walking only), `RangedUnit`, `DiagonalShooter` and `Grenadier`
  treat hazard-blocked tiles as blocked when choosing a step.

## Tests
- Headless import (`--import`), script error scan on `import.log`, focused GUT
  run on `test_enemy_hazard_avoidance`, and full GUT suite.
- Added `tests/enemies/test_enemy_hazard_avoidance.gd` covering hazard phase
  blocking, demon detouring and waiting, other enemy classes, unchanged Rush
  Crawler jumps and Warden behavior, shove/vacuum pull hazard damage, and
  same-seed determinism.

## Risks / follow-ups
- None. Tunable hazard-avoidance policy and hazard faction rules remain out of
  scope for this issue.
