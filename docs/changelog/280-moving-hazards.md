# 280: Moving sawblade hazard

## What changed
- New `MovingHazard` (`scripts/hazards/moving_hazard.gd`): a sawblade on a straight 2-4 cell track. It is always live, steps one cell per turn and reverses at each end. `cells` holds only the blade's current cell; `track`, `index`, `direction` and `next_cell()` describe the rest.
- `HazardField`:
  - `blocks_enemy` ignores the sawblade, so enemies can path onto its current and warned cells (owner decision, Dec 21, 2026). Other hazards still block enemies, including one on the same cell.
  - The knight stepping onto the blade mid-turn takes `HAZARD_DAMAGE_HALF_HEARTS`.
  - At turn end, an enemy (or the knight) that walked or was pushed onto the blade this turn is cut first. Then the blade moves and cuts whoever is on its new cell (`HAZARD_ENEMY_DAMAGE` for enemies). Each unit is hit at most once per blade position, so standing still on it is not a second hit.
- `HazardPlacer.place_sawblade`: at most one per floor from floor 5 (`HazardConfig.SAWBLADE_MIN_FLOOR`), on a new `sawblades` RNG stream. The track is open floor either inside one large eligible room (area >= 36; not start, altar, table, currency or beacon rooms) or wholly in a corridor. It avoids the start cell, the elevator and its neighbours, floor-start actors, chests, other hazards and the switch console. The blade never blocks movement, so it can't cut off the elevator. It is placed after the switch hazard, so earlier layouts are unchanged.
- `HazardView` draws placeholder track rails, a pulsing amber warning on the next cell and the blade (`assets/placeholder/sawblade_placeholder.svg`, `tile_saw_track_placeholder.svg`, `tile_saw_warn_placeholder.svg`).
- `RunSnapshot`: optional `sawblade: {index, direction}` field. Older saves without it restore with no sawblade. On restore, the track is rebuilt from the seed, blocking the seeded spikes and switch hazard just like a fresh floor.
- `Main`: places the sawblade after the switch hazard, restores it from saves, and `sawblade()` returns it.

## Why
Issue #280: the design lists machinery and moving hazards. The owner chose the sawblade over the earlier crusher.

## Affected systems
Hazards, hazard placement, enemy hazard avoidance, the hazard view, saves.

## Tests
- `tests/hazards/test_moving_hazard.gd` (9 tests): movement and reversal, warned next cell, damage when the blade moves onto units, walking onto the blade, enemies not avoiding it while still avoiding spikes, an awake demon pathing onto it, restore, deterministic and safe placement, and a snapshot round trip with invalid and legacy saves.
- `tests/gen/seed_fingerprints.json` updated on purpose. All 36 floor 5-10 fingerprints gain one `MovingHazard[x,y]` token at the end of `hazards=`. Nothing else changed.

## Risks / follow-ups
- `scripts/tools/simulated_floor.gd` (balance sim) doesn't place sawblades, the same as switch hazards today.
- Sound: the blade reuses the existing hazard-hit feedback and adds no new sound cue.
