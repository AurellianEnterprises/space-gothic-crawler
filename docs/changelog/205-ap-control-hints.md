# #205 First-floor hints for tile movement, action points and aim mode

## What changed
- New ghost-hand hint on floor 1: the hand taps a highlighted short-move tile (the one
  in front of the knight if it is highlighted, else the first one) until the knight
  first moves by tapping a highlighted tile. It shows before the swipe hint. It follows
  the highlights as they change and hides while none are shown (aim mode, no action points).
- The swipe hint stays, because swiping still moves the knight. It is now learned only
  by a swipe or key move, not by a tap-move. Order: tap-move, then swipe, then tap-to-turn.
- The action point row pulses (twice, then stops) the first time action points run out.
- The ranged button pulses while any living enemy stands in the ranged cone, until aim
  mode is first opened.
- `PlayerInput.is_tap_moving()` lets the hints tell a tile-tap move from a swipe.

## Why
Hints still taught the pre-#184 to #187 controls only.

## Affected systems
`ControlHints`, `HintConfig`, `PlayerInput`, `Main` (wiring, and picking the tap-move
target tile from the movement highlights).

## Tests
- `tests/ui/test_control_hints.gd`: the tap-move hand follows its target and hides
  without one; AP pulse plays once and ends; ranged pulse starts and stops and tints
  only the real button; nothing shows off floor 1.
- `tests/world/test_control_hints_scene.gd`: the tap-move hand sits on a highlighted
  tile and tapping that tile moves the knight; a walled-off front tile is never the
  target; the hand hides while aiming and comes back over a highlighted tile after.
  Tap-move hint first, then swipe, in either order; hand stays above the action
  buttons; AP pulse in the main scene; ranged pulse in the main scene until aim mode
  is opened.
- Headless import with an empty script-error scan, plus the full GUT suite.

## Risks / follow-ups
- The tap-move hand's screen spot assumes the camera keeps the knight centered, as
  the other hands already do. During a camera shake it can be a few pixels off.
- On floor 1 the hand now loops longer for players who only ever tap-move,
  because the swipe hint waits for a swipe.
