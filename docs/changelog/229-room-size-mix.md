# 229 — Room size mix

## What changed
- `FloorGenerator.generate` draws room widths and heights from per-floor shuffled bags
  (two copies each of radius 2, 3 and 4, refilled when empty) on the same `&"dungeon"` stream.
  Each room picks a width/height pair from the bags whose size differs from its already placed
  left and upper neighbors. Sides stay 5, 7 or 9 tiles; room count, `PITCH` 12 and the
  two-room width are unchanged.
- New optional `room_mix` argument (default `true`). `false` reproduces the original
  independent rolls exactly.
- `FloorData.room_mix` records which mode built the floor. `RunSnapshot` saves it as
  `"room_mix"`; a save without the field (made before this change) rebuilds its floor with the
  original sizes, and saves made on that floor keep `"room_mix": false`. The next floor uses the mix.
- `main.gd` has a `room_mix` member (default `true`) passed to the generator; tests use it to
  build a pre-change save.

## Why
The owner asked for different room sizes to show up more often without widening the range.

## Measured (seeds 0–199, floors 1–10)
| | Before (main `00b2f67`) | After |
|---|---|---|
| Neighbor pairs with the same width and height | 2404 of 21200 | 0 of 21200 |
| Floors using 5-, 7- and 9-tile sides | 1736 of 2000 (widths) | 2000 of 2000 |
| Side counts 5 / 7 / 9 | 11282 / 11076 / 11242 | 11203 / 11224 / 11173 |

## Seeds
**Existing seeds now produce different room sizes** (and therefore different corridors, doors,
spawns, hazards and cover positions) on new floors. Mid-floor saves made before this change
still load with their original layout.

## Note on the issue's premise
The issue says mid-floor saves store the generated grid. They don't: `RunSnapshot` stores the
seed, floor and door states and regenerates the terrain. Without the `room_mix` flag every
pre-change mid-floor save would have been rejected (or, worse, loaded onto a different layout),
so the legacy path follows the existing `with_cover` precedent.

## Affected systems
Floor generation, run snapshot save/restore, main scene floor entry.

## Tests
- `tests/gen/test_floor_generator.gd`: sides only 5/7/9, fewer matching neighbors than 2404,
  more all-size floors than 1736, legacy mode reproduces the 2404 baseline, deterministic replay,
  and a pre-change mid-floor save restores to the legacy layout and re-saves as legacy.
- `tests/gen/seed_fingerprints.json` regenerated on purpose: all 60 stored floors
  (seeds 42, 1337, 987654321 × difficulty 0 and 7 × floors 1–10) change because their room
  sizes change.
- `tests/core/test_run_snapshot.gd` `test_carrier_warning_burst_and_acid_resume`: on the new
  seed 42 floor 5 layout another enemy dies to a floor hazard on turn one, so the test now checks
  the carrier burst's currency as a delta and asserts that only the carrier dies in the burst.
- Full GUT suite run headless: 746 passing.

## Risks / follow-ups
- Zero matching neighbors may be stronger than the owner wants; the issue leaves the exact mix
  to tuning. Allowing occasional repeats would mean adding a match chance to `_mixed_radius`.
