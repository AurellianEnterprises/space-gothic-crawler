# Grid, facing and player movement (#9)

- **What changed:**
  - `scripts/core/grid_map_data.gd` (`GridMapData`): 2D grid of wall, floor, closed-door and open-door cells, with walkability and neighbor lookups.
  - `scripts/core/facing.gd` (`Facing`): four cardinal directions, rotation, and the front, front-left, front-right, left, right and behind cells.
  - `scripts/core/player_state.gd` (`PlayerState`): the player's cell and facing.
  - `scripts/core/player_movement.gd` (`PlayerMovement`): move and turn rules on top of `TurnManager`.
  - Tests for all of the above, and a "Grid and Movement" section in `docs/ARCHITECTURE.md`.
- **Why:** the first playable scene (#12) and player attacks (#13) need to know where the player is, where they can go and which way they face.
- **Owner decision applied:** moving also changes facing; turning in place is a separate action that costs one turn (see the comment on #9).
- **Affected systems:** `scripts/core/`, `tests/core/`, `docs/ARCHITECTURE.md`. The turn system is used but not changed.
- **Tests run:** import, script-error check and the GUT suite from AGENTS.md, all passing.
- **Risks:** two small rules were not spelled out in the issue: a blocked move leaves facing unchanged, and turning to the current facing is rejected without costing a turn.
- **Follow-ups:** opening and closing doors (the cell types exist, the interaction doesn't), and cells blocked by enemies.
