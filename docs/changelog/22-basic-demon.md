# Basic demon enemy v0 (#22)

- **What changed:**
  - Added `scripts/enemies/basic_demon.gd` (`BasicDemon`, subclass of `DamageableEntity`) with
    sleeping/waking Bresenham line-of-sight rules, deterministic N/E/S/W BFS pathfinding,
    cardinal adjacent attacks reporting half-heart damage and attack direction, cell occupancy
    (`blocks_cell`), and automatic unregistration from `TurnManager` on death.
  - Added `scripts/enemies/enemy_spawner.gd` (`EnemySpawner`) with deterministic private-stream
    `(run_seed, floor_index)` spawning on walkable non-start room cells excluding landmarks.
  - Added tunable floor spawn-count ramp (`basic_demon_count_for_floor`, 2 on floor 1 to 6 on
    floor 10) to `scripts/combat/combat_config.gd`.
  - Updated `scripts/core/player_movement.gd` so `can_move` rejects cells occupied by live actors
    implementing `blocks_cell(cell)` without spending a turn.
  - Added 24x24 placeholder sprite `assets/placeholder/basic_demon_placeholder.svg`,
    `scripts/world/demon_view.gd` (`DemonView`), `WorldConfig.BASIC_DEMON_TEXTURE`, and wired
    spawning, turn registration, death cleanup, and turn-driven redraws into `scenes/main.tscn`
    and `scripts/world/main.gd`.
  - Added unit and scene tests in `tests/enemies/test_basic_demon.gd`,
    `tests/enemies/test_enemy_spawner.gd`, and `tests/world/test_main_scene.gd`, and updated
    `docs/ARCHITECTURE.md`.
- **Why:** Introduces the first enemy archetype on generated floors so the dungeon has turn-based
  threats that respect determinism, idle performance, and `DamageableEntity` combat integration.
- **Affected systems:** Enemies (`scripts/enemies/`), combat config (`scripts/combat/`), player
  movement occupancy (`scripts/core/`), world scene and views (`scripts/world/`, `scenes/main.tscn`),
  placeholder assets (`assets/placeholder/`), docs.
- **Tests run:** Headless Godot import, `import.log` script-error check, and full GUT test suite
  covering spawn ramp, placement constraints, seed/order determinism, sleeping/waking LOS
  (cardinal, diagonal, walls, closed/open doors), BFS chasing and obstacle avoidance, adjacent
  attack damage/direction on all four sides, no move-and-attack in one turn, registration order,
  free actions, demon/player occupancy, death cleanup, `PlayerAttacks` kill compatibility, and
  real main-scene rendering/determinism.
- **Risks:** `BasicDemon.attacked_player` currently has no listener in `Main` because player health
  is out of scope until the player hearts issue (#23); combat buttons are not wired to damage
  demons in `Main` yet (#25).
- **Follow-ups:** Connect `BasicDemon.attacked_player` to player health (#23) and register spawned
  demons with `PlayerAttacks` in `Main` (#25).
