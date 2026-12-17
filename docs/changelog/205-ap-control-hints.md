# #205 First-floor hints for tile movement, action points and aim mode

## What changed
- New ghost-hand hint on floor 1: the hand taps a tile just above the knight until
  the knight first moves by tapping a highlighted tile. It shows before the swipe hint.
- The swipe hint stays, because swiping still moves the knight. It is now learned only
  by a swipe or key move, not by a tap-move. Order: tap-move, then swipe, then tap-to-turn.
- The action point row pulses (twice, then stops) the first time action points run out.
- The ranged button pulses while any living enemy stands in the ranged cone, until aim
  mode is first opened.
- `PlayerInput.is_tap_moving()` lets the hints tell a tile-tap move from a swipe.

## Why
Hints still taught the pre-#184 to #187 controls only.

## Affected systems
`ControlHints`, `HintConfig`, `PlayerInput`, `Main` (wiring only).

## Tests
- `tests/ui/test_control_hints.gd`: AP pulse plays once and ends; ranged pulse
  starts and stops and tints only the real button; nothing shows off floor 1.
- `tests/world/test_control_hints_scene.gd`: tap-move hint first, then swipe, in
  either order; hand stays above the action buttons; AP pulse in the main scene; ranged
  pulse in the main scene until aim mode is opened.
- Headless import with an empty script-error scan, plus the full GUT suite.

## Risks / follow-ups
- The tap-move hand is placed a fixed `HintConfig.TAP_MOVE_EXTRA_RAISE` above the
  usual hand spot, not snapped to a real highlighted tile. Worth a look on a phone.
- On floor 1 the hand now loops longer for players who only ever tap-move,
  because the swipe hint waits for a swipe.
