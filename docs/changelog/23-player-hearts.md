# Player hearts, damage and death (#23)

- **What changed:**
  - `PlayerHealth` holds the knight's health in half-hearts, with the directional defense rule built
    in but off.
  - Basic demon attacks now hurt the knight through `Main.apply_hit_to_player()`.
  - Hearts are shown at the top right of the screen, and the knight flashes red when hurt.
  - At 0 health a game-over screen appears, demons and input stop, and its one button starts a new
    run on floor 1 with a new seed and full health.
  - In `CombatConfig`, the player health numbers moved out of the "not implemented yet" section. No
    values changed.
- **Why:** The knight needs to be able to lose a run.
- **Affected systems:** core (health), main scene, HUD, combat config comments, placeholder art.
- **Tests run:** headless import, script error check, full GUT suite. New tests are in
  `tests/core/test_player_health.gd` and `tests/world/test_player_death.gd`.
- **Risks:** The new seed comes from the system clock in milliseconds. It is only read in
  `Main._new_seed()`, and each run still replays from its seed.
- **Follow-ups:** The skill tree should turn on `directional_defense`. #24 (elevator) must keep the
  same `PlayerHealth` when changing floors.
