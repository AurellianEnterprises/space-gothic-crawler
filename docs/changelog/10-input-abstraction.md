# Input abstraction (#10)

- **What changed:**
  - `project.godot`: InputMap actions with keyboard bindings, and `emulate_touch_from_mouse` so a mouse can swipe and tap on PC.
  - `scripts/input/game_actions.gd` (`GameActions`): action names, their directions, and `fire()` to trigger an action from code.
  - `scripts/input/input_config.gd` (`InputConfig`): swipe and tap thresholds, and the button layout, sizes and icons.
  - `scripts/input/gesture_classifier.gd` (`GestureClassifier`) and `touch_gestures.gd` (`TouchGestures`): swipe to `move_*`, tap to `face_*`.
  - `scripts/ui/action_buttons.gd` (`ActionButtons`): on-screen melee, ranged, utility and wait/interact buttons with placeholder icons.
  - `scripts/input/player_input.gd` (`PlayerInput`): converts actions into moves, turns and `TurnAction`s.
  - Tests for all of the above, and an "Input" section in `docs/ARCHITECTURE.md`.
- **Why:** gameplay code should react to actions and never know whether they came from a key, a gesture or a button.
- **Owner decisions applied:** swipe, tap and the four one-handed buttons as described in the comment on #10.
- **Affected systems:** `project.godot`, `scripts/input/`, `scripts/ui/`, `assets/placeholder/`, `docs/ARCHITECTURE.md`. The turn and movement rules are used but not changed.
- **Tests run:** import, script-error check and the GUT suite from AGENTS.md, all passing.
- **Risks:**
  - Four actions were added that the issue doesn't list: `face_up/down/left/right`. A tap can point in any direction, including behind the player, which `turn_left` and `turn_right` can't express in one turn.
  - Thresholds and button sizes haven't been tried on a real phone.
  - Melee, ranged and utility already cost a turn but have no effect yet.
- **Follow-ups:** the first playable scene (#12) adds these nodes to a scene; attacks get their effect in #13; `wait_interact` always waits until there is something to interact with.
