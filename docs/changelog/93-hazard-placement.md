# #93 Hazard placement: electric floors on generated floors

## What changed
- New `HazardConfig` (`scripts/hazards/hazard_config.gd`) holds the placeholder strip counts per
  floor: none on floor 1, one on 2-4, two on 5-7 and three on 8-10.
- New `HazardPlacer` (`scripts/gen/hazard_placer.gd`) picks straight 2-3 cell electric strips inside
  rooms on its own `&"hazards"` RNG stream. It never uses the start, altar, upgrade-table or
  floor-10 beacon room, doorways, the elevator, or a floor-start enemy or demonstration-demon cell.
  Consecutive strips get consecutive phase offsets.
- `Main` places strips on every fresh floor. Restart and descent clear them through the existing
  `_enter_floor` clear. The F3 overlay shows a `hazards N` line.
- `RunSnapshot` v2 saves `electric_phases`, one tick per strip. Restore rebuilds the strips
  from the seed and validates the ticks. Older v2 saves without the key restore with the
  floor-start phases.
- `Hazard` exposes `tick()` and `period()` for saving.

## Why
The electric floor hazard from #85 is now part of the real dungeon.

## Affected systems
Floor entry, hazards, save snapshots and the debug overlay.

## Tests
- New `tests/gen/test_hazard_placer.gd`: placement rules across 8 seeds × 10 floors, same seed
  gives the same strips, and terrain/doors/spawns are unchanged.
- New `tests/world/test_hazard_placement_scene.gd`: floor with hazards, floor 1 is clear,
  descent replaces strips, restart clears them, mid-floor save round-trips phases, and bad
  phase arrays are rejected.
- Updated `test_run_snapshot.gd` (optional key, acid-only filters) and `test_main_scene.gd`
  (overlay text).
- Import: 0 script errors. GUT: 466/466 passed.

## Risks / follow-ups
- `SimulatedFloor` (balance sim) does not place strips yet, so the sim ignores floor hazards.
- Enemies don't avoid plates (out of scope per the issue). Strips may sit in a room's path to the
  elevator.
- Counts are placeholders for the balancing pass. They are not in the Tunables panel yet.
