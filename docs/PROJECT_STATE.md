# Project state

## Current milestone

At `main` commit `493ebfa`, a seeded run spans ten floors and can end in death or either
of two victories. See the [roadmap](ROADMAP.md) for upcoming work and
[architecture](ARCHITECTURE.md) for system details.

## Works

- **Start and resume.** Godot 4.8 opens `scenes/start.tscn` in portrait. Three local slots
  support new runs and mid-floor saves. Autosaves cover completed turns, upgrade screen
  closure, descent, pauses from the operating system and focus loss. Resuming consumes
  the save. Death and victory clear the active slot.
- **Exploration.** Independent seeded streams reproduce rooms, corridors, landmarks and
  enemy placements. Each sector has a palette and HUD icon. Keys, swipes, taps and buttons
  control movement and facing. Blocked steps are free and enemies stay still while idle.
  Wordless hints introduce controls on floor 1. Wait/interact lights up near usable targets.
- **Combat.** Melee sweeps three cells. Shots hit the first target and show a noise bubble
  that can wake nearby swarms. Shove pushes an enemy one cell and can interrupt a warning.
  Basic demons pursue, ranged enemies mark firing lanes, rush crawlers telegraph jumps
  and carriers burst and leave acid. The Warden and final boss have health pips.
- **Upgrades.** Defeating the Warden unlocks that floor's upgrade table. Switch between
  the list and tree, then confirm the basket to spend kill currency once per floor.
  Blade, Gun and Spirit use prerequisites. Wide Sweep adds both flanks, Piercing Shot
  reaches a second target and Dash replaces Shove for the rest of the run.
- **Progression.** Planting the cross at an altar heals the knight and clears normal
  enemies without rewards. The Warden and boss survive. Elevators on floors 1–9 carry
  health, currency, upgrades and sanctification progress forward.
- **Victory.** Defeat the floor 10 boss to light the beacon, then interact on or facing
  it. Sanctifying all ten floors gives **Shepherd**. All other victories give **Call of Aid**.
- **Pause and feedback.** Pause to resume, inspect the skill tree or confirm a restart.
  Sound effects have visual cues. Sound, vibration and screen shake preferences persist
  separately from saves.
- **Development.** F3 shows debug information. F4 opens the tunables table in debug builds.
  `scripts/tools/balance_sim.gd` simulates seeded runs and writes a per-floor report to
  `build/balance_report.txt`. See the [test commands](../README.md#run-and-test).
- **Deployment.** Pushes to main publish the single-threaded [web build](https://aurellianenterprises.github.io/space-gothic-crawler/).
  Failed Pages deployments retry the same upload after 5, 20 and 60 seconds.

## Partially implemented

- Doors start open. Players cannot toggle them and enemies cannot break them.
- Electric plates cycle through safe, warning and live phases when placed manually.
  Generated floors do not place them yet.
- [Art](ART_DIRECTION.md) and [sound](SOUND_DIRECTION.md) still use placeholders.

## Known issues

- Closing immediately after loading a slot can lose the run before the next autosave (#116).
- The [Chrome reload retest](changelog/66-slot-screen.md) passed at `e1aa800`.
  Touch controls still need verification in Chrome on a physical Android phone.

## Next recommended task

Finish door interaction (#92) so generated electric floors and enemy door breaking can proceed.
The pause restart popup (#115) can proceed independently.
