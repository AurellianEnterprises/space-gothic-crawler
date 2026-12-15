# #84 Noise v1: noise bubble on gunshots and swarm wake on noise

## What changed and why
- Added `NoiseBus` (`scripts/core/noise_bus.gd`, `RefCounted`): broadcasts `emit_noise(cell, loudness)`
  to living registered listeners within Manhattan distance `<= loudness`, emits `noise(cell, loudness)`,
  and returns the reached listeners.
- Implemented `SwarmUnit.on_noise` (`scripts/enemies/swarm_unit.gd`) calling `wake()` so any
  in-range swarm unit immediately wakes its whole group. Basic demons, ranged units, the Warden,
  and the final boss do not register and ignore noise in v1.
- Added `NoiseBubble` (`scripts/world/noise_bubble.gd`): draws a neutral pale grey-white (`Plate`
  `#c9ccd6`) translucent circle with radius `loudness * WorldConfig.TILE_SIZE` centered on the noise
  source, fading out over `0.4` s and freeing itself (no `_process`).
- Wired `Main` (`scripts/world/main.gd`, `scenes/main.tscn`) with `noise_bus` and `World/NoiseEffects`:
  `PlayerAttacks.noise_emitted` feeds `noise_bus.emit_noise`, `noise_bus.noise` spawns a `NoiseBubble`,
  enemies register/unregister via `register_enemy` / `_remove_enemy`, and floor transitions clear
  both listeners and active bubbles.
- Reused `CombatConfig.RANGED_NOISE_LOUDNESS` (already listed in `Tunables`); no new config
  constants were needed.

## Affected systems
- `scripts/core/noise_bus.gd`, `scripts/world/noise_bubble.gd`
- `scripts/enemies/swarm_unit.gd`, `scripts/world/main.gd`, `scenes/main.tscn`
- `tests/core/test_noise_bus.gd`, `tests/world/test_noise_scene.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import` -> no `SCRIPT ERROR|Parse Error|Failed to load script`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` -> all passing

## Risks and follow-ups
- Manhattan range ignores walls and closed doors in v1 per owner decision; door noise reduction
  and other enemy archetypes' noise reactions wait for later issues.
- Visual tuning of the bubble opacity and outline on a real phone screen remains unverified in
  headless tests.
