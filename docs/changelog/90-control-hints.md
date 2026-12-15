# #90 Wordless first-floor control hints

## What changed and why
New players didn't know that a swipe moves and a tap turns. Floor 1 now shows wordless hints that
go away once the player has done each thing.
- `ControlHints` (`scripts/ui/control_hints.gd`, node `Hud/ControlHints`): a ghost-hand icon loops a
  swipe above the screen center until the knight first moves, then loops a tap until the knight first
  turns. The melee button pulses the first time an awake enemy is orthogonally next to the knight,
  and stops for good once the player attacks.
- What's learned is kept in a static set for the session, so restarting doesn't repeat a learned
  hint. Nothing is saved between sessions (out of scope).
- Only floor 1 shows hints. `ControlHints.enabled` (default `HintConfig.ENABLED = true`) turns
  everything off.
- It's driven by `TurnManager.player_acted`, plus `set_floor` and `set_enemy_adjacent` calls from
  `Main` (`_enter_floor`, `_refresh`). Nothing polls game state in `_process`. The animations are Tweens.
- The node and the hand use `MOUSE_FILTER_IGNORE`, and the hand sits above the center, away from the
  bottom action buttons.
- `ActionButtons.get_button(action)` returns an on-screen button, so the hints can pulse melee.
- Placeholder icon: `assets/placeholder/hint_hand_placeholder.svg`.

## Affected systems
- `scripts/ui/control_hints.gd`, `scripts/ui/hint_config.gd`, `scripts/ui/action_buttons.gd`
- `scripts/world/main.gd`, `scenes/main.tscn`
- `tests/ui/test_control_hints.gd`, `tests/world/test_control_hints_scene.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import` → no `SCRIPT ERROR|Parse Error|Failed to load script`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` → 367/367 passing, exit 0

## Risks and follow-ups
- Not seen on a phone. Hand size, position and timings are first guesses in `HintConfig`.
- "Turn" means a `TURN` action. A swipe that changes facing counts only as a move, so the tap hint
  still shows after it.
- The melee pulse counts any awake enemy orthogonally adjacent, even if the knight faces away.
  It also ends on any melee action, even a miss.
- The settings issue (#96) can bind a toggle to `Main`'s `Hud/ControlHints.enabled`.
