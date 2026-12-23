# Project state

## Current milestone

At `main` commit `eb34774`, a seeded run spans ten larger floors with two action points per
turn, tile movement and free dashing, cone-aimed ranged shots, room cover, four floor
hazard types, pickups (chests and healing potions), an optional kill-currency miniboss room,
and a full enemy roster including grenadiers, diagonal shooters and a slow damage-resistant
two-row swiper. Each save slot tracks win streaks, Shepherd shields, streak difficulty with
matching station corruption visuals and streak-break explosions, persistent upgrade
discovery, isolated challenge runs and shareable mission-debrief PNG cards. See the
[roadmap](ROADMAP.md) for upcoming work and [architecture](ARCHITECTURE.md) for system
details.

## Works

- **Start, saves and slots.** Godot 4.8 opens `scenes/start.tscn` in portrait. Three local
  slots support new runs and mid-floor saves. Autosaves cover partial-turn AP spending,
  completed turns, upgrade screen closure, free door toggles, chest opens, potion drinks,
  descent, pauses from the operating system and focus loss. Loading a slot keeps the save
  until the next autosave replaces it. A saved slot card shows a trash icon; deleting asks
  for confirmation in a check-and-X popup. Death and victory clear the active run save.
- **Streaks, corruption, discovery and challenge runs.** Each slot persists its win streak,
  Shepherd streak shield and discovered upgrade IDs in a separate progress file that
  survives death and run deletion. Call of Aid adds 1 to the streak; Shepherd adds 1 and
  stores one angel-wings shield (or adds 2 total when a shield is already stored). Death
  consumes a stored shield to keep the streak, or resets the streak to 0 and plays a
  placeholder station explosion animation on the game-over screen when the reset is saved.
  Streak difficulty (capped at 7) drives station-wide biomechanical wall-corruption visuals
  across all ten floors and introduces tougher enemy compositions earlier without changing
  enemy health or damage, while capping floors 1–2 at one dangerous archetype. Each slot
  also has a replay button for isolated challenge runs that use the slot's seed and streak
  difficulty, save separately, replay the same seed on restart, and leave streak, shield
  and discovery unchanged.
- **Action points, tile movement and exploration.** Independent seeded streams reproduce
  larger floors (pitch 12, a shuffled mix of 5, 7 and 9 tile sides,
  6 rooms on floors 1–3 growing by two rooms at
  floors 4, 7 and 10), corridors, landmarks, solid room cover (pillars and crates from
  floor 3; pillars are indestructible, while crates crack and break under knight melee and
  shots, enemy telegraphs, shots and grenades, and chasing melee enemies' bashes, sometimes
  dropping a potion or currency), doors, hazards, pickups and enemy placements. A normal turn grants two action
  points (shown as lightning icons on the HUD): 1-tile moves, 1–2 tile short moves, turns
  and Shove spend 1 AP, while 3–5 tile free dashes, attacks and waiting spend all remaining
  AP (unless discounted by Spirit upgrades). Swarm hits pin for one turn, leaving 1 AP
  even after multiple hits. A green snare and slashed second pip show the effect. Another
  hit renews it. Stepping onto the elevator spends that last point and clears the pin.
  Unspent AP carries across elevators. Reachable
  short-move and dash tiles highlight on the grid in two distinct non-red, non-blue colors;
  keys, taps/clicks on tiles (the only touch way to move), swipes anywhere on the field and
  taps on the knight's own tile (both turn in place for 1 AP; a swipe never moves), and
  on-screen buttons all route through InputMap actions. Multi-tile moves resolve pickups, elevator
  entry and active hazards step by step. Blocked steps are free and enemies stay still
  while idle. Each sector has a palette and HUD icon. Wordless hints introduce tap-to-move,
  swipe-to-turn, melee, AP depletion and ranged aim on floor 1.
  Wait/interact lights up near usable targets.
- **Doors and noise.** About a third of eligible doorways start closed; doors into the
  start, altar, upgrade-table and beacon rooms always start open. Facing an empty door and
  pressing wait/interact opens or closes it for free and makes a small noise. Closed doors
  block movement, sight and shots, and each closed door crossed reduces noise loudness by
  2 (favoring equal-length Manhattan paths with fewer closed doors). Awake chasing enemies
  spend an extra turn to break a closed door, which leaves a passable frame that can't be
  closed and makes a loud noise.
- **Hazards.** Four floor hazards spawn from dedicated seeded streams: straight electric
  strips (floors 2–10), single-cell fire vents (floors 3–10), cycling vacuum breaches that
  pull an adjacent actor and cancel telegraphs (floors 5–10), and always-visible spike
  traps that damage once per entry (floors 2–10). Cycling hazards step through safe,
  warning and live phases, damage the knight and enemies neutrally, resolve immediately
  when crossed mid-move, and preserve their phases and occupancy in mid-floor saves.
- **Pickups and optional encounters.** Some floors place a deterministic treasure chest
  (wait/interact awards 2 kill currency once, shown by a brief rising "+N" skull-token popup
  above the chest) and/or a healing potion (stepping onto it
  fills a single carried slot that persists across floors; pressing the potion button or
  `H` heals 1 whole heart as a free interact action). Eligible floors can also roll an
  optional single-entrance side room marked with a currency icon on its door and guarded
  by a Warden-style currency miniboss paying bonus kill currency. The default chance
  rises from 50% to 75% if savings plus expected floor earnings fall short of the cheapest
  reachable upgrade, and to 100% if the shortfall exceeds half its price.
- **Combat and enemies.** Melee sweeps three front cells (plus both flanks with Wide
  Sweep). Pressing the ranged action toggles aim mode for free and highlights unblocked
  cells in a 5-tile, 45° forward cone (blocked by walls, closed doors and cover); tapping
  or clicking a cone tile fires along that ray, hits the first target (second with Piercing
  Shot) and emits a noise bubble. A blue plasma ball bursts at each hit.
  Shove pushes an enemy one cell for 1 AP and can cancel a
  warning. Spotters spread aggro one step to allies in line of sight. Basic demons pursue
  and herd the knight toward an awake visible ranged ally's firing lane. A tunable
  detour limit defaults to uncapped. Elites and ranged units patrol near the closest
  reachable tile when a noise is inaccessible. A one-turn `!` marks enemies waking
  through sight, noise or an ally. Ordinary pursuit avoids damaging floor hazards live
  now or next turn and waits if blocked. Jumps, forced movement and room bosses are exempt.
  Swarms start awake in separate groups of three, favoring rooms with shooters, then
  other demons. They escort reachable shooters while the knight is out of sight,
  preferring awake allies. With both targets visible, they cut off escape routes away
  from awake shooters, including diagonal shooters and grenadiers. Without support
  they chase directly. Ranged enemies (floors 2+) mark cardinal firing lanes and
  patrol near investigated noises; diagonal shooters (floors 6+) mark violet diagonal lanes
  and recheck blockers at impact; rush crawlers (floors 3+) telegraph jumps; elites
  (floors 4+, or earlier at higher streak difficulty) telegraph close strikes and patrol
  near investigated noises; carriers (floors 5+) burst and leave acid pools; grenadiers
  (floors 4+) lob telegraphed electric, fire, vacuum or acid grenades over cover and
  enemies; and a slow, damage-resistant melee enemy (floors 6+) moves every other turn,
  reduces hits by 1 (minimum 1) and swipes two three-tile rows immediately, including as a
  follow-up after being shoved. The Warden and final boss flash crimson on hits,
  show partial HP in each melee-hit pip and turn toward
  heard noise without leaving their rooms or canceling active telegraphs.
- **Move, then act.** An enemy that can attack or start a warning after a chase step
  does so in the same turn (melee demons, swarms and rush crawlers
  hit; crawlers can also crouch; ranged, diagonal, grenadier, elite, carrier, Warden and
  boss start their 1-turn warning; slow swipes swing). Swarms move up to two
  tiles per turn and stop to hit as soon as adjacent. Other enemies keep their one-tile
  chase limit. Nobody moves after acting. A door break ends the turn. Patrols, investigations, retreats, facing
  turns and cadence waits get no follow-up. The knight normally gets 2 AP.
- Demons spawn in connected packs in separate non-start rooms when possible. Floors
  1-10 have 2, 2, 3, 3, 4, 4, 5, 5, 6 and 6 packs before streak bonuses. Each pack
  has two basic demons or two rush crawlers. A ranged unit or grenadier accompanies
  every crawler pair and some basic pairs. Old saves retain their current floor layout.
- **Upgrades.** Defeating the Warden unlocks that floor's upgrade table. Switch between
  the list and tree, then confirm the basket to spend kill currency once per floor.
  Each run shuffles skills within their branch and tier. Prerequisites follow the
  slots. Brass bands on the sword and pistol show distinct weapon upgrades.
  Wide Sweep adds both flanks, Piercing Shot
  reaches a second target, Dash keeps Shove equipped while passively discounting a 3–5 tile
  dash to 1 AP on a 4-turn cooldown, and Run and Gun reduces full-AP attacks to 1 AP while
  limiting the remaining point to moving or turning. Previously purchased upgrades stay
  marked as discovered per slot; undiscovered picks show a darker inset.
- **Progression.** Planting the cross at an altar heals the knight and clears normal
  enemies and elites without rewards; the caged demonstration demon turns fearful over a
  dark red blood pile once ordinary enemies and elites are cleared, and dusts on
  sanctification. The Warden and boss survive. Elevators on floors 1–9 carry health,
  currency, upgrades, held potions, unspent AP and sanctification progress forward.
  Stepping onto an elevator pauses play for an icon-only choice. Confirm to descend
  or cancel to stay on the tile. Tap the occupied elevator to reopen for free.
  Reloading on the elevator leaves the choice closed.
- **Victory and share cards.** Defeat the floor 10 boss to light the beacon, then interact
  on or facing it. Sanctifying all ten floors gives **Shepherd**. All other victories give
  **Call of Aid**. Both victory and game-over screens offer a wordless share button that
  renders a 720x960 mission-debrief PNG (seed, streak difficulty, kills, sanctified floors,
  damage taken and outcome) for web download or local export.
- **Pause and feedback.** Pause to resume, inspect the skill tree, check the active run
  seed, toggle sound, music, vibration or screen shake, or restart. Restart asks for
  confirmation. Settings persist separately from saves. Placeholder sounds accompany
  potion use, doors, grenade blasts, chests, hazard hits and aim toggles. The exploration
  drone gains percussion for awake enemies and choir in guarded boss rooms. Sanctifying
  briefly swells the choir.
- **Development.** F3 shows debug information. Open the placeholder gallery with F5
  at slot selection or `?gallery=1` on web. F4 opens debug tuning. On web, `?tune=1`
  adds Tune to the pause menu. Changes last for the session. Tuned gameplay cannot
  overwrite slot saves or progress.
  `scripts/tools/balance_sim.gd` models AP movement, streak difficulty, door-damped
  noise, hazards and pickups. Seed regression tests compare all ten floors at two
  difficulties against saved layouts. See the [test commands](../README.md#run-and-test).
- **Deployment.** Pushes to main publish the single-threaded [web build](https://aurellianenterprises.github.io/space-gothic-crawler/).
  Failed Pages deployments retry the same upload after 5, 20 and 60 seconds.

## Partially implemented

- Art and sound remain placeholders. The gallery supports phone checks, but on-device
  readability still needs verification.
- The share card and saves lack active play time (#247). Enemy wake and hazard phase
  cues are visual only (#248), and music does not yet respond to corruption (#249).

## Known issues

- Touch controls still need verification in Chrome on a physical Android phone.

## Next recommended task

Start with #247, recording active play time across saves and displaying it on the
mission debrief. See the [roadmap](ROADMAP.md) for the rest of the December 21 batch.
