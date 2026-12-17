# #178 Diagonal shooter

## What changed
- New `DiagonalShooter` enemy (`scripts/enemies/diagonal_shooter.gd`), a subclass of `RangedUnit`.
  It fires only along the four diagonals, up to 5 diagonal steps, and never along rows or columns.
  The shot stops at a wall, closed door, cover, the first enemy, or when it would squeeze
  between two solid corners. It moves or fires on a turn, never both. When it can't fire it walks
  to the nearest cell 2–5 diagonal steps from the knight that has a clear shot, avoiding the
  knight's row and column when it can. It wakes, investigates and patrols like `RangedUnit`.
- 2 HP, 1 half-heart damage, one per floor from floor 6 (`CombatConfig.DIAGONAL_SHOOTER_*`, also in Tunables).
- Violet lane: `TelegraphBoard` now stores a style per warning (`DEFAULT` or `DIAGONAL`) and
  `TelegraphView` draws diagonal lanes with the new `telegraph_diagonal_placeholder.svg`.
- Placeholder art `enemy_diagonal_placeholder.svg`: the regular shooter's crescent, outline and
  bone details, with the body recolored to `#7a4fb5`. Drawn by `DiagonalShooterView`.
- Saves: rows use kind `"diagonal"` with the same fields as `"ranged"`. `RunSnapshot` validates them
  and rejects them before floor 6.
- At impact the diagonal shooter rechecks its locked lane from the origin outward: if an enemy
  or a closed door now sits before the knight's cell, the shot resolves as a miss. Things entering
  the lane past the knight don't matter.
- `RangedUnit`: firing moved into `_try_fire()`, HP is an optional constructor argument, and a
  `_shot_reaches_player()` hook (always true for regular shots) feeds `TelegraphedAttack.advance()`'s
  new optional `reaches` argument. Regular shooter behavior is unchanged.
- `TelegraphedAttack`: new `origin()` and `lane_cells()` getters.

## Why
The owner wanted a shooter that punishes holding one straight line (hallway camping).

## Affected systems
Enemy AI, spawning (`Main`, `SimulatedFloor`), telegraph drawing, save validation.

## Spawn placement and save compatibility
The shooter is placed **after** the floor's other enemies, hazards, chests and potions, on its own
`"diagonal"` RNG stream. Earlier spawns, hazards and pickups keep their cells, so older saves
still validate and replay the same layout. `SimulatedFloor` places it the same way.

## Tests
- `tests/enemies/test_diagonal_shooter.gd` (new), including impact-time blocker tests (enemy or
  door entering the lane before the knight, enemy entering past the knight, regular shot unchanged).
- `test_run_snapshot.gd`: the all-kinds mid-floor replay now expects 10 kinds, including `"diagonal"`,
  and keeps aiming the regular shooter.
- `test_balance_sim.gd`: counts regular shooters and diagonal shooters separately.
- Full suite: 615/615 passing.

## Risks / follow-ups
- The corner-squeeze rule isn't in the issue. I added it so shots can't pass through wall corners.
- Floor 10 (boss floor) gets a diagonal shooter too.
