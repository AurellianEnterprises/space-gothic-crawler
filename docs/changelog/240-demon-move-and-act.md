# #240 Demons move 1 tile and act in the same turn

## What changed
- After a 1-tile chase step, enemies re-check from the new tile and, if they now can,
  attack or start their telegraph in the same enemy turn:
  - Basic demon, swarm unit: melee hit when now cardinally adjacent.
  - Rush crawler: melee hit when adjacent, otherwise crouch and show the jump warning
    when lined up at the 2-tile gap (jump still resolves next turn).
  - Ranged unit and diagonal shooter: `_try_fire` again after an awake chase step.
  - Grenadier: throws after a `_step_to_range` step when in range and sight.
    Survival/retreat steps (cooldown or adjacent) never throw. The turn its grenade
    lands now ends there (cooldown still ticks); before, it also took a survival step.
  - Elite: starts its warning after a chase step that ends adjacent (not on patrol or
    investigation steps).
  - Carrier: still moves every other turn; a move that ends adjacent starts the burst.
  - Slow swipe: still moves every other turn; swings after a move if the knight is in reach.
  - Warden and final boss: warn after a move if the knight is in the arc (boss: or lane).
    Turning to face still costs the turn.
- Door breaks, warning resolution, facing turns, cadence waits, interrupts, patrols,
  investigations and retreats get no follow-up. No enemy moves more than 1 tile.

## Why
Owner decision on #240: stop hallway camping while keeping the knight's 2 AP turns.

## Affected systems
`scripts/enemies/` (basic_demon, swarm_unit, rush_crawler, ranged_unit, grenadier, elite,
carrier, slow_swipe, miniboss, final_boss). No save format change: follow-ups only use
existing state.

## Tests
- New `tests/enemies/test_move_then_act.gd`.
- Updated tests that asserted the old "move or attack, never both" rule
  (basic demon, swarm, rush crawler, ranged, grenadier, carrier, miniboss, final boss, shove).
- Full GUT suite run headless.

## Risks / follow-ups
- Enemies are noticeably more dangerous; balance (damage, spawn counts) may need a pass.
- `tools/` balance sim numbers will shift because enemy behavior changed.
