# Bosses and the Warden turn toward noise (#132)

## What changed
- `Miniboss` (the Warden) and `FinalBoss` now have an `on_noise(cell, loudness)` hook, so
  `Main.register_enemy` registers them with the `NoiseBus` like other listeners.
- When they hear noise they turn to face its source, along the longer axis (ties face
  north/south). They do not move, wake up or leave their room.
- If they are mid-telegraph, the noise is ignored so the warned attack keeps its cells.
- Added `Facing.toward(delta, fallback)` to pick the cardinal direction of a delta.
- Closed-door noise reduction already applies through `NoiseBus`; nothing new was needed.

## Why
Design doc "Enemy Noise Reactions": bosses turn toward noise but never leave their encounter area.

## Affected systems
- `scripts/enemies/miniboss.gd`, `scripts/enemies/final_boss.gd`, `scripts/core/facing.gd`
- Tests: `tests/enemies/test_miniboss.gd`, `tests/enemies/test_final_boss.gd`,
  `tests/core/test_facing.gd`, `tests/core/test_noise_bus.gd`, `tests/world/test_noise_scene.gd`

## Tests run
- Headless import: the script-error scan printed nothing.
- Full GUT suite: 518/518 passing.

## Risks / follow-ups
- Facing is already saved in snapshots, so there is no save-format change.
- Noise doesn't wake them. An awake Warden turned away by noise still turns back to an
  adjacent knight on its next turn, as before.
