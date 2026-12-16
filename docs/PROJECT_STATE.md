# Project state

## Current milestone

At `main` commit `6594769`, a seeded run spans ten floors and can end in death or either
of two victories. Floors now have closable doors and electric floor strips. See the
[roadmap](ROADMAP.md) for upcoming work and [architecture](ARCHITECTURE.md) for system details.

## Works

- **Start and resume.** Godot 4.8 opens `scenes/start.tscn` in portrait. Three local slots
  support new runs and mid-floor saves. Autosaves cover completed turns, upgrade screen
  closure, free door toggles, descent, pauses from the operating system and focus loss.
  Loading a slot keeps the save until the next autosave replaces it. A saved slot card shows
  a trash icon; deleting asks for confirmation in a check-and-X popup. Death and victory
  clear the active slot.
- **Exploration.** Independent seeded streams reproduce rooms, corridors, landmarks,
  doors, hazards and enemy placements. Each sector has a palette and HUD icon. Keys, swipes,
  taps and buttons control movement and facing. Blocked steps are free and enemies stay
  still while idle. Wordless hints introduce controls on floor 1. Wait/interact lights up
  near usable targets.
- **Doors.** About a third of eligible doorways start closed; doors into the start, altar,
  upgrade-table and beacon rooms always start open. Facing an empty door and pressing
  wait/interact opens or closes it for free and makes a small noise. Closed doors block
  movement, sight and shots. Awake chasing enemies spend an extra turn to break a closed
  door, which leaves a passable frame that can't be closed and makes a loud noise.
- **Hazards.** Floors 2–10 place straight electric strips (one on floors 2–4, two on 5–7,
  three on 8–10) inside ordinary rooms. Strips cycle through safe, warning and live phases,
  and mid-floor saves keep their phases.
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
- **Pause and feedback.** Pause to resume, inspect the skill tree or restart. Restart opens
  a popup with a check to confirm and an X to cancel. Sound effects have visual cues. Sound, vibration and screen shake preferences persist
  separately from saves.
- **Development.** F3 shows debug information. F4 opens the tunables table in debug builds.
  `scripts/tools/balance_sim.gd` simulates seeded runs and writes a per-floor report to
  `build/balance_report.txt`. See the [test commands](../README.md#run-and-test).
- **Deployment.** Pushes to main publish the single-threaded [web build](https://aurellianenterprises.github.io/space-gothic-crawler/).
  Failed Pages deployments retry the same upload after 5, 20 and 60 seconds.

## Partially implemented

- Noise from doors does not yet depend on whether doors between the source and the listener
  are closed (#124). Only swarms react to noise; ranged enemies and bosses ignore it
  (#125, #132). There is no elite enemy yet (#126).
- Enemies do not avoid electric strips, and a strip may sit on a room's path to the elevator.
  Strip counts and door noise radii are placeholders awaiting balancing.
- The balance simulation (`scripts/tools/simulated_floor.gd`) opens doors for its bot but
  places no electric strips and does not apply door noise.
- [Art](ART_DIRECTION.md) and [sound](SOUND_DIRECTION.md) still use placeholders. The door
  tiles, restart popup and slot delete popup have not been checked by eye on a phone.

## Known issues

- The [Chrome reload retest](changelog/66-slot-screen.md) passed at `e1aa800`, but the
  review finding for it (#107) is still open for the owner to close.
  Touch controls still need verification in Chrome on a physical Android phone.

## Next recommended task

Closed doors reducing noise range (#124) builds directly on the merged door work.
Ranged-enemy noise (#125) and the elite enemy (#126) follow from it. The win streak (#128)
unlocks the streak shield (#129) and streak difficulty (#131).
