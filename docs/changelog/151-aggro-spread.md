# Aggro spreads to allies in line of sight (#151)

## What changed
- New `AggroSpread.spread()` (`scripts/enemies/aggro_spread.gd`): every living enemy that sees the knight alerts allies that can see it. Sight is `BasicDemon.has_line_of_sight`, so walls and closed doors block the alert.
- Spread is one step only: spotters are picked before anyone is alerted, so an alerted ally never passes the alert on in the same check.
- New `alert_from_ally()` hook on `BasicDemon` (and so `Carrier`), `Elite`, `RushCrawler`, `SwarmUnit` and `RangedUnit`. Each wakes the way it would on seeing the knight. Elites and ranged units drop any investigation or patrol, and a swarm unit wakes its group.
- The Warden (`Miniboss`) and `FinalBoss` have no hook, so they neither receive nor pass on this alert and stay in their encounter areas.
- `scripts/world/main.gd` runs the spread after each turn-consuming knight action, before enemies act.

## Why
Design doc "Aggro Propagation". Owner default: spread only one step, from an enemy that sees the knight to allies that see that enemy.

## Affected systems
Enemy wake-up / AI (no change to noise reactions or save format).

## Tests run
- `godot_console --headless --path . --import` — no script errors in import.log
- GUT: 546/546 passing (new `tests/enemies/test_aggro_spread.gd`)

## Risks / follow-ups
- Alerted enemies emit their existing `woke_up` signal (`RangedUnit` has none, same as when it wakes by sight). There is no separate visual for "alerted by an ally" beyond the enemy starting to act.
- Spread runs on every turn-consuming action, which is O(spotters × enemies) line-of-sight checks per turn. That's fine at current enemy counts.
