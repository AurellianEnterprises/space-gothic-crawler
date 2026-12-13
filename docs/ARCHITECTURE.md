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

## Not built yet

Turn resolution, dungeon generation, saves, challenge-mode isolation, skill tree, enemy AI,
UI state, input abstraction and monetization extension points.
