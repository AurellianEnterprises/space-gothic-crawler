# Architecture

How the code is put together today. The approved design is in `docs/design/GAME_DESIGN.md`.

## Engine

Godot 4.8, GDScript, Mobile renderer. Portrait 1080x1920 base size, stretch mode
`canvas_items`, aspect `expand`.

## Folders

| Folder | Contents |
|---|---|
| `scenes/` | Scenes (empty so far) |
| `scripts/` | GDScript code; shared services are in `scripts/core/` |
| `tests/` | GUT tests, mirroring the layout of `scripts/` |
| `addons/gut/` | GUT 9.7.1 test framework, an unmodified copy of the release |
| `assets/placeholder/` | Placeholder art (empty so far) |
| `docs/changelog/` | One entry per PR |

## Deterministic RNG

`scripts/core/rng_service.gd`, autoloaded as `RngService`, is the only source of gameplay randomness.

- `start_run(run_seed)` sets the run seed and restarts every stream.
- `stream(name)` returns the `RandomNumberGenerator` for a named stream, such as `dungeon`,
  `enemies` or `skill_tree`.
- A stream's seed is the first 8 bytes (little-endian) of SHA-256 of `"<run_seed>:<name>"`.
  Streams are therefore independent: drawing from one never changes another.
- Renaming a stream or changing the derivation changes what every existing seed produces.

## Turn System

`scripts/core/turn_action.gd` (`TurnAction`) and `scripts/core/turn_manager.gd` (`TurnManager`)
form the deterministic, event-driven turn loop core.

- Both are plain `RefCounted` classes (not autoloads or scene-tree `Node`s), so nothing runs in
  `_process` or `_physics_process`, nothing simulates while idle, and each floor/run or test owns an
  isolated instance.
- `TurnAction` represents player actions as structured data (`Type`: `MOVE`, `TURN`, `WAIT`,
  `MELEE`, `RANGED`, `UTILITY`, `INTERACT`) with a `consumes_turn` flag and optional `payload`
  dictionary. `INTERACT` defaults to free (`consumes_turn = false`, e.g. opening/closing a door);
  all other action types default to consuming a turn, and any action can override `consumes_turn`.
- `TurnManager.submit_action(action)` accepts one action at a time (rejecting `null` or re-entrant
  calls). For turn-consuming actions it increments the turn counter, emits `turn_started(turn)`,
  emits `player_acted(action)`, calls `take_turn(turn)` on every registered actor in deterministic
  registration order (FIFO), and emits `turn_ended(turn)`. For free actions it emits only
  `player_acted(action)` without advancing the turn or running actors.

## Not built yet

Grid and movement rules, dungeon generation, saves, challenge-mode isolation, skill tree, enemy AI,
UI state, input abstraction and monetization extension points.
