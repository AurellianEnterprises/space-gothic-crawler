# Swipe turns the knight (#236)

**What changed**
- `GestureClassifier.classify`: a swipe (travel ≥ `SWIPE_MIN_DISTANCE`) now returns the
  `face_*` action for its main direction instead of `move_*`. Swipe-to-move is gone; tapping a
  tile is the only touch way to move. Tap rules are unchanged.
- Through the existing `PlayerInput` `face_*` path, a swipe turn costs 1 AP. A swipe toward the
  current facing is rejected and free, and a swipe in ranged aim mode leaves aim mode without firing.
- `ControlHints`: the floor-1 sequence is now tap-to-move, then the swipe hand until the knight
  first turns. The separate swipe-to-move step and the tap-to-turn hand (`Hint.TAP`) are removed.
  Key moves no longer teach a hint.
- Docs: `PROJECT_STATE.md`, `ARCHITECTURE.md` (input and hints sections) and `GAME_DESIGN.md`
  Controls ("swipe to move one grid tile" → swipe to turn), as the issue asked.

**Why**
The owner wanted turning to be easier than tapping the knight's small tile.

**Affected systems**
Touch input classification and floor-1 control hints. Keyboard bindings, AP costs, tile-tap
movement and dash, enemies and saves are unchanged. No save data touches input.

**Tests**
- Updated `test_gesture_classifier.gd`, `test_player_input.gd`, `test_tile_movement_scene.gd`,
  `test_control_hints.gd` and `test_control_hints_scene.gd`.
- New tests: four-way swipe turns with no movement, a free swipe toward the current facing, and a
  swipe in aim mode.
- Headless import is clean; GUT reports 760/760 passing.

**Risks / follow-ups**
- Not tried on a phone. A long drag that used to move one tile now turns, so players used to
  swipe-moving will need a moment to adjust.
