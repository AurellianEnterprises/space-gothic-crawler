# #305 Switch between owned utilities with the dual-button cycle

## What changed
- New `UtilityCycle` (`scripts/combat/utility_cycle.gd`) tracks the owned utilities in purchase
  order, with Shove always first, and which one is equipped. Main keeps one across floors.
- Buying Freeze or Lunge appends it to the order and equips it (last in the basket wins, as before).
- The utility slot gets a smaller back button, built by the same `_add_back_button` helper as the
  #302 ranged back button (same size, peek, anchor, `show_behind_parent` and touch split). It is
  shown only with two or more utilities and shows the next utility's icon.
- The back button fires the new `utility_cycle` action. On the player's turn it equips the next
  utility in purchase order (wrapping). It costs no AP, uses nothing and does not end the turn.
- `PlayerUtility.swap()` changes the ability while keeping the shared cooldown and
  used-this-turn state, so cycling never resets or bypasses the cooldown.
- Snapshots save `utility.order`. Saves with Shove equipped alongside Freeze/Lunge are now valid.
  Older saves without the order rebuild Shove, Freeze, Lunge (owned ones), with the saved utility in front.
- Respec drops Freeze and Lunge from the order, so the slot returns to a single Shove button.

## Why
Lets builds mix utilities instead of being locked to the newest purchase (#275 follow-up,
GAME_DESIGN.md "Utility / Movement Slot").

## Affected systems
Main utility sync, PlayerUtility, PlayerInput, GameActions, ActionButtons, RunSnapshot, project.godot (new InputMap action).

## Tests
- New `tests/world/test_utility_cycle_scene.gd`.
- `tests/combat/test_lunge.gd`: a save with Shove equipped while Lunge is owned now validates
  (the issue asked for this rule to be relaxed).
- Full GUT suite.

## Risks / follow-ups
- Cycling autosaves immediately so the choice survives quitting mid-turn.
- Entering a new floor still starts the utility cooldown fresh, as before.
