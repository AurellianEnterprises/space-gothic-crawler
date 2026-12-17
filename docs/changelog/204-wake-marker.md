# #204 Wake marker ("!") above newly woken enemies

Enemies now display a small bone-colored (`#d9cfc1`, Void `#14151c` outline) `!`
marker above their sprite for the single turn they wake, whether woken by sight,
noise, or an ally alert (`AggroSpread`). The marker stays upright as enemies
rotate, clears automatically on the next turn, and is not persisted in saves.

## Affected systems
- `scripts/world/wake_marker.gd`: new `WakeMarker` view node bound to each
  registered enemy and `TurnManager` (event-driven, no `_process`). Clears
  above `HealthPips` on the Warden and final boss.
- `scripts/enemies/ranged_unit.gd`: added `signal woke_up(unit: RangedUnit)`
  emitted once when waking from sight, noise, or ally alert (inherited by
  `DiagonalShooter`).
- `scripts/enemies/miniboss.gd` and `scripts/enemies/final_boss.gd`: added
  `signal woke_up` emitted once when waking from sight.
- `scripts/world/main.gd`: attaches `WakeMarker` to every registered enemy view
  and keeps its upright orientation synced in `_refresh()`.

## Tests
- Headless import (`--import`), script error scan on `import.log`, focused GUT
  run on `test_wake_marker`, and full GUT suite.
- Added `tests/world/test_wake_marker.gd` verifying palette and upright
  orientation, marker appearance on sight/noise/ally wakes, disappearance on the
  next turn, `RangedUnit.woke_up`, and that the marker is not saved on reload.

## Risks / follow-ups
- None. Aggro rules and save format are unchanged.
