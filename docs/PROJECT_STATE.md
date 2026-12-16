# Project state

## Current milestone

At `main` commit `eb11ac5`, a seeded run spans ten floors and can end in death or either
of two victories. Floors include closable doors, electric strips, fire vents and
noise-aware enemies (including elites), and each save slot tracks win streaks, Shepherd
shields, streak difficulty, persistent upgrade discovery and isolated challenge runs. See
the [roadmap](ROADMAP.md) for upcoming work and [architecture](ARCHITECTURE.md) for system
details.

## Works

- **Start, saves and slots.** Godot 4.8 opens `scenes/start.tscn` in portrait. Three local
  slots support new runs and mid-floor saves. Autosaves cover completed turns, upgrade
  screen closure, free door toggles, descent, pauses from the operating system and focus
  loss. Loading a slot keeps the save until the next autosave replaces it. A saved slot
  card shows a trash icon; deleting asks for confirmation in a check-and-X popup. Death
  and victory clear the active run save.
- **Streaks, discovery and challenge runs.** Each slot persists its win streak, Shepherd
  streak shield and discovered upgrade IDs in a separate progress file that survives death
  and run deletion. Call of Aid adds 1 to the streak; Shepherd adds 1 and stores one
  angel-wings shield (or adds 2 total when a shield is already stored). Death consumes a
  stored shield to keep the streak, or resets the streak to 0. Streak difficulty (capped
  at 7) introduces tougher enemy compositions earlier without changing enemy health or
  damage, while capping floors 1–2 at one dangerous archetype. Each slot also has a replay
  button for isolated challenge runs that use the slot's seed and streak difficulty, save
  separately, replay the same seed on restart, and leave streak, shield and discovery
  unchanged.
- **Exploration.** Independent seeded streams reproduce rooms, corridors, landmarks,
  doors, hazards and enemy placements. Each sector has a palette and HUD icon. Keys,
  swipes, taps and buttons control movement and facing. Blocked steps are free and enemies
  stay still while idle. Wordless hints introduce controls on floor 1. Wait/interact lights
  up near usable targets.
- **Doors and noise.** About a third of eligible doorways start closed; doors into the
  start, altar, upgrade-table and beacon rooms always start open. Facing an empty door and
  pressing wait/interact opens or closes it for free and makes a small noise. Closed doors
  block movement, sight and shots, and each closed door crossed reduces noise loudness by
  2 (favoring equal-length Manhattan paths with fewer closed doors). Awake chasing enemies
  spend an extra turn to break a closed door, which leaves a passable frame that can't be
  closed and makes a loud noise.
- **Hazards.** Floors 2–10 place straight electric strips (one on floors 2–4, two on 5–7,
  three on 8–10) and floors 3–10 place single-cell fire vents (one on floors 3–6, two on
  7–10) inside ordinary rooms. Both cycle through safe, warning and live phases, damage
  the knight and enemies neutrally, and preserve their phases in mid-floor saves.
- **Combat.** Melee sweeps three cells. Shots hit the first target and show a noise
  bubble. Shove pushes an enemy one cell and can interrupt a warning. Basic demons pursue,
  swarms wake from nearby noise, ranged enemies mark firing lanes and hear/investigate
  noise from farther away, rush crawlers telegraph jumps, carriers burst and leave acid,
  and elites (from floor 4 onward, or earlier at higher streak difficulty) telegraph
  close-range strikes and investigate noise. The Warden and final boss have health pips
  and turn toward heard noise without leaving their rooms or canceling active telegraphs.
- **Upgrades.** Defeating the Warden unlocks that floor's upgrade table. Switch between
  the list and tree, then confirm the basket to spend kill currency once per floor.
  Blade, Gun and Spirit use prerequisites. Wide Sweep adds both flanks, Piercing Shot
  reaches a second target and Dash replaces Shove for the rest of the run. Previously
  purchased upgrades stay marked as discovered per slot; undiscovered picks show a darker
  inset.
- **Progression.** Planting the cross at an altar heals the knight and clears normal
  enemies and elites without rewards. The Warden and boss survive. Elevators on floors 1–9
  carry health, currency, upgrades and sanctification progress forward.
- **Victory.** Defeat the floor 10 boss to light the beacon, then interact on or facing
  it. Sanctifying all ten floors gives **Shepherd**. All other victories give **Call of Aid**.
- **Pause and feedback.** Pause to resume, inspect the skill tree or restart. Restart
  opens a popup with a check to confirm and an X to cancel. Sound effects have visual
  cues. Sound, vibration and screen shake preferences persist separately from saves.
- **Development.** F3 shows debug information. F4 opens the tunables table in debug builds.
  `scripts/tools/balance_sim.gd` simulates seeded runs and writes a per-floor report to
  `build/balance_report.txt`. See the [test commands](../README.md#run-and-test).
- **Deployment.** Pushes to main publish the single-threaded [web build](https://aurellianenterprises.github.io/space-gothic-crawler/).
  Failed Pages deployments retry the same upload after 5, 20 and 60 seconds.

## Partially implemented

- Ranged enemies and elites go back to sleep after investigating a noise instead of
  patrolling near the investigated area (#149, #150). Enemies do not yet spread aggro to
  allies in line of sight (#151).
- Enemies do not avoid electric strips or fire vents, and a hazard may sit on a room's
  path to the elevator. Vacuum breaches (#152) and always-visible spike traps (#157) are
  not implemented yet. Hazard counts and door noise radii are placeholders awaiting
  balancing.
- Streak difficulty changes enemy composition but does not yet drive station corruption
  visuals (#153), and deaths that break a streak do not yet show the station exploding
  (#154).
- The run seed is shown only in the F3 debug overlay, not in the pause menu (#148).
  Mission-debrief share cards are in review (#134, PR #146) and not yet merged to `main`.
- Optional kill-currency miniboss rooms (#155), treasure chests (#156) and healing
  potions (#158) are not implemented yet.
- The balance simulation (`scripts/tools/simulated_floor.gd`) spawns elites and opens
  doors for its bot, but places no electric strips or fire vents, does not apply noise or
  door damping, and runs only at difficulty 0.
- [Art](ART_DIRECTION.md) and [sound](SOUND_DIRECTION.md) still use placeholders. Recent
  placeholder tiles and UI (doors, fire vents, elites, streak/shield badges, discovery
  insets, restart/delete popups and challenge replay buttons) have not been checked by eye
  on a phone.

## Known issues

- The [Chrome reload retest](changelog/66-slot-screen.md) passed at `e1aa800`, but the
  review finding for it (#107) is still open for the owner to close.
  Touch controls still need verification in Chrome on a physical Android phone.

## Next recommended task

Showing the run seed in the pause menu (#148) is the oldest unclaimed `agent-ready` task
and pairs directly with challenge runs. After that, elite patrol after noise investigation
(#149) sets up patrol behavior that ranged enemies (#150) can reuse, followed by
line-of-sight aggro spread (#151) and vacuum breaches (#152).
