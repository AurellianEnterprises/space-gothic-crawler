# Player attacks v0 (#13)

- **What changed:** Added `scripts/combat/combat_config.gd` (`CombatConfig`),
  `scripts/combat/damageable_entity.gd` (`DamageableEntity`), and
  `scripts/combat/player_attacks.gd` (`PlayerAttacks`), plus unit tests in
  `tests/combat/test_player_attacks.gd` and architecture documentation in `docs/ARCHITECTURE.md`.
- **Why:** Implements the player's first two combat slots (melee 3-tile front arc and ranged
  straight-line shot) against a minimal training dummy, with a single owner-approved v0 balance
  config and ranged noise events for future enemy hearing.
- **Affected systems:** Combat logic (`scripts/combat/`), TurnManager action submission, docs.
- **Tests run:** Headless Godot import, script-error check on `import.log`, and full GUT suite
  covering every facing (N/E/S/W), melee arc exclusion of flanks/rear, ranged stop conditions
  (entity, wall/closed door, grid edge), open-door/dead-dummy passthrough, damage values, silent
  melee vs ranged noise emission, mid-turn re-entrancy rejection, and determinism.
- **Risks:** `RANGED_NOISE_LOUDNESS` (8 cells) is an initial v0 constant with no listeners yet and
  will need tuning once enemy hearing and closed-door attenuation are built.
- **Follow-ups:** Wire `PlayerAttacks` into `PlayerInput` / playable floor scene (#12), add enemy
  AI listeners for `noise_emitted`, and implement charged shots, utility slot, and player hearts.
