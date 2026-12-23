# 272 — Crate chase bashing (destructible crates, part 4 of 4)

## What changed
- New `CrateBashing` helper (`scripts/enemies/crate_bashing.gd`). `crate_toward` finds a crate
  cardinally next to an enemy on the straight centre-to-centre line to the knight (the side on the
  longer axis; on an exact diagonal only when the other side is blocked too). `bash` deals the
  enemy's attack half-hearts x 1.5 to it in half-points via `GridMapData.damage_crate`.
- Chasing melee enemies check it before stepping and bash instead of moving, spending the move:
  basic demon and carrier (via `BasicDemon._try_bash_crate`), swarm unit, rush crawler (after the
  jump checks), slow swipe (on its move turns), elite (chasing only), Warden and final boss (only
  crates inside their room). Damage per bash: 3 half-points for 1-half-heart enemies, 6 for the
  carrier, elite, Warden and boss (2 half-hearts).
- Cover notes in `docs/ARCHITECTURE.md` and `docs/PROJECT_STATE.md` now describe destructible crates
  vs indestructible pillars across all four parts.

## Why
El Cid decided enemies can break crates too (#261). Without this, chasers always walked around crates.

## Affected systems
Enemy turn logic (no path cost changes), crate HP. Feedback and drops reuse the existing
`crate_hit` / `crate_broken` handling in Main. No save format change.

## Tests
- New `tests/enemies/test_crate_chase_bashing.gd`: every eligible enemy bashes and deals the right
  damage; 6 bashes (basic) / 3 bashes (elite) break a crate and the enemy then walks through;
  sleeping, patrolling and investigating enemies don't bash; pillars and off-line crates aren't
  bashed; line rule cases; repeat runs match; a bash-broken crate gives its normal potion or currency drop.
- Full GUT suite.

## Risks / follow-ups
- On an exact diagonal the enemy only bashes when the other side is blocked; otherwise it steps around.
- Slow swipe and Warden bash only on their move turns but, like door breaks, a bash doesn't push
  back their next move turn, so they can bash on consecutive turns.
