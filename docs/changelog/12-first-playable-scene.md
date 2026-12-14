# First playable scene (#12)

- **What changed:**
  - `scenes/main.tscn` and `scripts/world/main.gd`: the main scene. Builds a floor and connects input, movement and turns.
  - `scripts/world/world_config.gd` (`WorldConfig`): tile size, scale and art paths.
  - `scripts/world/floor_view.gd` (`FloorView`) and `knight_view.gd` (`KnightView`): draw the floor and the knight.
  - `scripts/ui/debug_overlay.gd` (`DebugOverlay`): seed, turn number and facing. F3 (`toggle_debug`) shows or hides it.
  - `assets/placeholder/`: a tile sheet and a knight with an arrow for its facing, at 24x24 per tile.
  - `project.godot`: main scene, `toggle_debug` action, dark background color, and a 432x768 window on PC.
  - Tests for the scene, and a "Main scene" section in `docs/ARCHITECTURE.md`.
- **Why:** the first version that can be run and played.
- **Owner decision applied:** 24x24 px art at 5x scale with nearest-neighbor filtering, so 9 tiles fit across the screen.
- **Affected systems:** `project.godot`, `scenes/`, `scripts/world/`, `scripts/ui/`, `GameActions`. The turn, movement and generation rules are used but not changed.
- **Tests run:** import, script-error check and the GUT suite from AGENTS.md, all passing. Also run in a window on PC.
- **Risks:**
  - Not tried on a phone. The overlay can only be toggled with a keyboard.
  - The seed is fixed at 42 (`run_seed` on the Main node) until there is a way to start a run.
- **Follow-ups:** connect `PlayerAttacks` (#13) to input, since attack buttons still cost a turn without any effect; draw the elevator, altar and upgrade table; give `pause` a menu.
