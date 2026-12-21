# 258 — Charged Shot (part 1)

## What changed
- New Gun-branch pick `charged_shot` (row 2, requires `piercing_shot`, cost 12, max level 1,
  placeholder icon). It is alone in its branch/row group, so the skill-layout shuffle is unchanged.
- With the pick owned, the ranged button starts a charge for free instead of opening aim mode.
  The next press releases it along the facing.
- While charged: turning (turn buttons/keys or swipe) costs 1 AP and keeps the charge. Waiting
  keeps the charge (and skips interaction). Moves, tile taps, melee, utility (shove/dash/freeze)
  and the potion are **refused** and spend no AP (chosen over cancelling, so a mis-tap never
  throws away a held charge).
- Release travels until the first live enemy or blocking cell (wall, closed door, cover) with no
  range limit, hits only that enemy for `CombatConfig.CHARGED_SHOT_DAMAGE` (= melee damage, listed
  in Tunables), makes the normal shot noise, shows the plasma ball and spends all remaining AP.
- `MovementRangeView` draws the held charge as a blue line (`CHARGE_FILL` / `CHARGE_BORDER`) up to
  the first blocker. It stays visible across turns, even with 0 AP, and hides on release.
- Saves: optional `charging` field (written only when true, default false; ignored if the pick
  isn't owned; non-bool rejects the save).
- Save compatibility: `RunSnapshot.PICKS_ADDED_AFTER_LAYOUT` (now `freeze` and `charged_shot`)
  fills picks missing from older saved layouts at their default slot, replacing the Freeze-only
  special case. An owned pick missing from the layout still rejects the save.
- Review fixes: the release is tagged `TurnAction.ENDS_TURN`, and `TurnManager` skips the
  Run and Gun 1-AP discount for such actions, so a release always ends the turn. While charged,
  the interact highlight and potion button are off, and tapping the knight's own tile on the
  elevator turns the knight instead of opening the elevator.

## Affected systems
Upgrades/skill tree, player input, player attacks, movement range view, Main wiring, run snapshot.

## Tests
- New `tests/world/test_charged_shot_scene.gd` (charge free, turn keeps charge, refusals, release
  hits first enemy only, wall stops the line, line shown only while charged, save round trip,
  release with Run and Gun still ends the turn, ordinary shots keep the discount, interact/potion/
  elevator tap blocked while charged).
- `tests/core/test_skill_tree.gd` and `tests/ui/test_skill_tree_view.gd` updated for the new pick
  (row depth now follows the prerequisite chain; six edges).
- Import clean; full GUT suite passes.

## Risks / follow-ups
- Moving while charged is Part 2. No charge or release sound/haptic (out of scope).
- The on-screen ranged button has no distinct "charged" tint; the blue line is the only cue.
