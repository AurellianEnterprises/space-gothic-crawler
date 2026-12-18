# Architecture

See the [project state](PROJECT_STATE.md), [roadmap](ROADMAP.md) and [approved design](design/GAME_DESIGN.md).

## Engine

Godot 4.8, GDScript, Mobile renderer. Portrait 1080x1920 base size, stretch mode
`canvas_items`, aspect `expand`.

### Web build

`.github/workflows/web-build.yml` exports the `Web` preset from `export_presets.cfg` on every push to
`main` and publishes it to https://aurellianenterprises.github.io/space-gothic-crawler/.

- Failed Pages deployments retry the uploaded artifact after 5, 20 and 60 seconds.
- The web build uses the Compatibility renderer and no threads. GitHub Pages can't send the
  COOP/COEP headers that threaded builds need.
- On the web the stretch aspect is `keep_width`: wide windows get black bars beside the portrait view.
- To export locally, install the matching export templates, create `build/web/`, and run
  `godot_console --headless --path . --export-release Web build/web/index.html`.

## Folders

| Folder | Contents |
|---|---|
| `scenes/` | `start.tscn` opens the slot screen and loads `main.tscn` for a run |
| `scripts/` | GDScript code: audio in `audio/`, game logic and shared services in `core/`, combat in `combat/`, enemies in `enemies/`, generation in `gen/`, input in `input/`, UI in `ui/`, command-line developer tools in `tools/`, the main scene and drawing the dungeon in `world/` |
| `tests/` | GUT tests, mirroring the layout of `scripts/` |
| `addons/gut/` | GUT 9.7.1 test framework, an unmodified copy of the release |
| `assets/placeholder/` | Placeholder art |
| `docs/ART_DIRECTION.md` | Art rules: sizes, palette, readability, placeholder and file naming conventions |
| `docs/SOUND_DIRECTION.md` | Sound cues, visual twins, accessibility rule and placeholder audio reference |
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
  `points_spent(remaining)` charges one point for 1-tile/short movement, turning or Shove and all
  remaining points for attacks, waiting, turn-ending actions (`ends_turn = true`, such as a 2-AP
  free dash), and other paid actions.
- `TurnManager.submit_action(action)` accepts one action at a time (rejecting `null`, paused or
  re-entrant calls, and non-`MOVE`/non-`TURN` actions while `attacked_this_turn` is true). It
  deducts the cost from `action_points` (initially `CombatConfig.PLAYER_ACTION_POINTS`); a paid
  `MELEE` or `RANGED` action sets `attacked_this_turn = true` and costs `1` AP instead of all
  remaining points when `upgrades` has `run_and_gun`. At zero it increments the turn counter, emits
  `turn_started(turn)`, emits `player_acted(action)`, calls `take_turn(turn)` on every registered
  actor in deterministic registration order (FIFO), refills points, clears `attacked_this_turn`,
  advances `dash.end_turn()`, and emits `turn_ended(turn)`. With points left it emits only
  `player_acted(action)` without advancing the turn or running actors.

## Grid and Movement

Pure logic in `scripts/core/`, all plain `RefCounted` classes.

- `GridMapData` holds one floor's cells: `WALL`, `FLOOR`, `DOOR_CLOSED`, `DOOR_OPEN`, `DOOR_BROKEN`. Floor, open and broken
  doors are walkable. Anything outside the grid counts as `WALL`. Neighbors are always returned in
  N, E, S, W order so that code iterating over them stays deterministic.
- `Facing` defines the four cardinal directions and the cells around a facing (front, front-left,
  front-right, left, right, behind). Coordinates match Godot 2D: y grows to the south.
- `PlayerState` is the player's cell and facing.
- `PlayerMovement` applies the rules and is the way to move or turn the player; `TurnManager` itself
  doesn't check whether a move is legal. It supports 1-tile directional moves (`try_move`), BFS
  multi-tile moves (`try_move_to` / `reachable_cells` / `find_path` in deterministic N, E, S, W
  order), and turning in place (`try_turn`). Short moves up to `PLAYER_SHORT_MOVE_RANGE` (2 steps)
  and turns cost 1 AP; standard dashes up to `PLAYER_DASH_RANGE` (5 steps) cost 2 AP and end the
  turn (or cost 1 AP without ending the turn when the passive `Dash` upgrade is ready, emitting
  `discounted_dash`).
  Paths cannot cross walls, closed doors, cover, or blocking actors, and face the player along the
  last step taken. An optional step handler resolves pickups, elevator entry, and active hazards on
  every tile crossed, stopping movement early on death, elevator entry, or a hazard pull. Blocked
  or unreachable moves, or a turn to the current facing, change nothing and are free.
- `MovementRangeView` (`World/MovementRangeView`, above hazards and below enemy warnings) draws
  reachable short-move and dash tiles in two distinct colors (avoiding red and blue). `Main`
  refreshes it after actions, turn end, and floor entry, and clears it during enemy turns, death,
  or victory.
- `PlayerState` changes before the action is submitted, so every turn signal and actor sees the
  player's new cell and facing.
- `PlayerHealth` is the player's health in half-hearts; the numbers are in `CombatConfig`.
  `take_hit(amount, from_cell, player)` never goes below 0 and emits `health_changed`, then `died`
  once. With `directional_defense` on, hits from the front, front-left or front-right cell are capped
  at 1 half-heart. It is off until the run buys Steadfast. `heal(amount)` never goes above the
  maximum, can't revive a dead knight, and emits `health_changed` when it restores anything.
- `Sanctification` lasts one run. It records which floors are sanctified (`is_sanctified(floor)`,
  `sanctified_count()`), decides when the cross can be planted, and works out the heal: 50% of max
  health, rounded up to a whole heart.

## Input

Keys, gestures and on-screen buttons all fire InputMap actions, and one node turns those into
gameplay. Gameplay code never sees which input was used.

```
keyboard -------------------------------+
TouchGestures (via GestureClassifier) --+--> InputMap action --> PlayerInput --> PlayerMovement / PlayerAttacks / PlayerUtility / TurnManager
ActionButtons --------------------------+
```

- `GameActions` names the InputMap actions, which are defined in `project.godot`. `fire()` triggers
  one from code.
- `InputConfig` is the one place for swipe and tap thresholds and the button layout, sizes and icons.
- A swipe anywhere fires `face_*` for its main direction (turn in place, 1 AP; never moves). A tap inside `TouchGestures.player_node`'s own tile
  (`InputConfig.TAP_TURN_HALF_TILE`, outside `InputConfig.TAP_DEAD_ZONE`) fires `face_*` to turn
  in place (1 AP). A tap or desktop left-click on any other grid tile emits
  `TouchGestures.tile_tapped(cell)` (ignoring emulated duplicate mouse/touch events), which
  `PlayerInput.try_tap_cell(cell)` routes to `PlayerAttacks.try_ranged_at(cell)` while in ranged
  aim mode (for reachable cone tiles) or to `PlayerMovement.try_move_to(cell)` otherwise.
  `turn_left` and `turn_right` are relative to the current facing.
- `TouchGestures` and `PlayerInput` use `_unhandled_input`, so touches on UI never become gestures.
  Buttons can't take keyboard focus, so keys never operate them.
- `PlayerInput.setup(player, movement, turns, attacks)` connects it to the current floor (`attacks`
  is optional; when provided, `melee` delegates to `PlayerAttacks.try_melee()`, and `ranged`
  toggles `ranged_aiming` without spending AP — unless `turns.attacked_this_turn` is already true —
  so tapping/clicking a highlighted cone tile fires via `PlayerAttacks.try_ranged_at(cell)` and
  pressing `ranged` again or submitting another action cancels). `pause` isn't a turn; it emits
  `pause_requested`.
- `ActionButtons.set_ranged_aiming(active)` tints the ranged button's `self_modulate` with
  `InputConfig.RANGED_AIM_TINT`, and `MovementRangeView.show_aim_cone(cells)` replaces move/dash
  highlights with a third non-red, non-blue aiming color while aim mode is active.
- `PlayerInput.set_utility(slot)` routes L and the utility button to the same slot. Without a
  slot, utility still submits a plain turn.
- `PlayerInput.set_interaction_handler(handler)` sets what `wait_interact` tries first. If the handler
  returns false, or none is set, the press is a wait.
- `ActionButtons.set_interact_available(available)` tints the wait/interact button's `self_modulate`
  with `InputConfig.INTERACT_ACTIVE_TINT` (composing cleanly with the pressed `modulate` tint).
  `Main.can_interact()` shares the same predicates as `_try_plant_cross`, `_try_open_upgrade_table`,
  `_try_light_beacon`, `_try_open_chest` and `_try_toggle_door` (returning false while
  `turns.attacked_this_turn` is true), and refreshes the button on floor entry, after turns and interactions,
  when the upgrade screen closes, when the Warden or boss dies, and on restart/resume without
  polling in `_process`.

## Floor generation

`FloorGenerator.generate(run_seed, floor_index)` returns a fresh `FloorData` for sectors 1 through 10.
It hashes the seed and index together with SHA-256 and uses the first signed 64 bits to seed a
private instance of the RNG service. Its `dungeon` stream lays out rooms, corridors and landmarks,
and its separate `doors` stream closes a deterministic share (`FloorGenerator.DOOR_CLOSED_CHANCE`,
about a third) of non-special doorways without affecting room layouts or enemy placements. Doors
touching the start room, altar room, upgrade-table room or (on floor 10) beacon room stay open.
Floors can still be generated in any order without changing the active run.

Each row has two connected rooms. One vertical corridor joins each pair of consecutive rows.
The grid grows by one row of rooms at sectors 4, 7 and 10.

`FloorData.grid` is a `GridMapData`. The `rooms` array holds interior rectangles in row order.
`start_cell` and `elevator_cell` are grid coordinates. The `altar_room` and `upgrade_table_room`
rectangles identify two distinct intermediate rooms. For a debug view, call
`print(FloorGenerator.generate(42, 1).to_ascii())`. S, E, A and U mark those four locations,
respectively. A slash marks an open door and a plus marks a closed door. A percent sign marks a broken frame.

## Combat

Pure logic in `scripts/combat/`, all plain `RefCounted` classes.

- `CombatConfig` is the single config place for starting v0 balance numbers: `MELEE_DAMAGE = 4`,
  `RANGED_DAMAGE = 1` (25% of melee), `RANGED_NOISE_LOUDNESS = 8`, `DUMMY_HP = 8`, plus player
  health, sanctify healing, enemy damage and basic demon numbers, and an owner-approved constant for
  upcoming elite damage.
- `RewardConfig` (`scripts/combat/reward_config.gd`) is the single config place for kill-currency
  values by `Tier` (`NORMAL = 1`, plus placeholder values for `ELITE = 3`, `MINIBOSS = 5`,
  `BOSS = 10`) read via `RewardConfig.value_for(tier)`.
- `RunCurrency` (`scripts/core/run_currency.gd`) tracks a run's kill currency total and emits
  `total_changed(total)`. `watch(entity, tier)` holds a weak reference and connects one-shot to
  `DamageableEntity.died`, so each live enemy awards currency at most once and only on death;
  enemies removed or unwatched without `died` (such as sanctification or leaving a floor) award
  nothing. `spend` rejects negative or unaffordable amounts and signals the new balance on success.
  `reset()` disconnects live entities and resets `total` to 0.
- `UpgradeConfig` is the one place for skill tree data: each `UpgradeDef` has a branch (Blade, Gun or
  Spirit), tree position, effect, levels, price and the picks it `requires`. Picks with
  `implemented = false` are never offered.
- `SkillTree` holds the prerequisite rules as static functions: `reachable(owned)`,
  `is_buyable(id, owned, basket)` and `children(id)`. Level 1 of each required pick is enough, and
  picks in the same basket count.
- Main creates `RunUpgrades` alongside `PlayerHealth` each run and passes it to each floor's
  `PlayerAttacks` and `ShoveAbility`, which read damage and cooldown when used. Extra hearts raise
  current and maximum health together. Steadfast turns on `PlayerHealth.directional_defense`.
- `UpgradeTable` holds one floor's pending choices. Unlocking allows edits. Removing a pick also drops
  picks that depended on it. Only a confirmed, affordable, nonempty basket spends currency, applies
  levels and consumes the table. `can_open` checks standing on or facing an open table; `rows()`
  supplies the picks that can be added or are in the basket to the UI without exposing `UpgradeConfig`
  directly. The set of rows can change whenever the basket does.
- `DamageableEntity` is a minimal damageable target (used as a training dummy in v0) holding a grid
  `cell`, `max_hp`, `hp`, `is_alive()`, `take_damage(amount)`, and `damaged` / `died` signals.
- `PlayerUtility` equips one `UtilityAbility` and counts down on subsequent `turn_ended` signals.
  Shove checks the live attack targets and grid before moving the front enemy. A failed press is free.
  A sleeping target stays asleep through that turn. An interrupted ranged unit cancels its warning
  and cannot immediately replace it. Other awake enemies respond normally.
- `PlayerAttacks` resolves the player's melee and ranged combat slots against registered
  `DamageableEntity` targets and submits turn-consuming `TurnAction`s to `TurnManager`:
  - `try_melee()` strikes front-left, front and front-right (plus both side cells with Wide Sweep),
    is silent, rejects calls when `turns.attacked_this_turn` is true, and spends AP (ending the
    turn, or leaving 1 move/turn-only AP with Run and Gun at full AP).
  - `get_ranged_cone_cells()` computes all in-bounds, unblocked cells within
    `CombatConfig.RANGED_CONE_RANGE` (5 tiles) and `CombatConfig.RANGED_CONE_HALF_ANGLE_DEG` (45°)
    of `player.facing` using integer Bresenham line-of-fire checks blocked by walls, closed doors,
    and cover (pillars/crates).
  - `try_ranged_at(target)` (and straight-ahead `try_ranged()`) traces along the integer-scaled
    Bresenham ray up to cone range to the first live target (second with Piercing Shot), wall,
    closed door, cover, or grid edge. Each hit takes the same damage and emits `ranged_hit` for
    visual feedback. The shot emits noise once and spends AP (ending the turn, or leaving 1
    move/turn-only AP with Run and Gun at full AP).
  - Damage and combat signals resolve before `TurnManager.submit_action()`, so turn signals and
    actors see post-attack target state.
- `NoiseBus` (`scripts/core/noise_bus.gd`) routes noise events (`emit_noise(cell, loudness)`) to
  registered listeners within Manhattan distance `<= loudness` (ignoring walls in v1), emitting
  `noise(cell, loudness)` and returning the reached listeners. `Main` connects
  `PlayerAttacks.noise_emitted` to `NoiseBus` so doors and future sources (hazards) share it.

## Enemies

Pure logic in `scripts/enemies/`, all plain `RefCounted` classes.

- `BasicDemon` extends `DamageableEntity` with `CombatConfig.BASIC_DEMON_HP` (4) and registers with
  `TurnManager` as an actor via `register_with(turns)`. It holds a weak reference to `TurnManager`
  so dying immediately unregisters it from the turn order without creating reference cycles.
- Live demons implement `blocks_cell(cell)`, preventing the player and other demons from stepping
  onto occupied cells; dead demons stop blocking immediately and do nothing on turns.
- **Awake rule:** demons start asleep and stay put until `BasicDemon.has_line_of_sight()` finds a
  clear Bresenham straight line to the player with no `WALL` or `DOOR_CLOSED` cell in between. Once
  awake, a demon stays awake.
- **Turn rule:** on `take_turn(turn)` (after the player acts), an awake demon cardinally adjacent
  to the player faces the player and emits `attacked_player(demon, damage_half_hearts, from_cell, from_direction)`
  with `CombatConfig.NORMAL_DEMON_DAMAGE_HALF_HEARTS` (1) without moving. Otherwise it steps one
  cell along a shortest BFS path (visiting neighbors in N, E, S, W order), routing around live
  demons when possible and queuing behind them in narrow corridors without ever entering walls,
  closed doors, the player's cell or another live demon's cell.
- `EnemySpawner` deterministically picks spawn cells on walkable cells in non-start rooms (excluding
  `start_cell`, `elevator_cell`, and the altar and upgrade-table room centers) using a private
  `RngService` instance seeded from `(run_seed, floor_index)` on the `enemies` stream. Demon count
  comes from `CombatConfig.basic_demon_count_for_floor(floor_index)` (`2 + (floor_index - 1) / 2`,
  clamped to available valid cells).
- `RangedUnitSpawner` samples remaining room cells after demons and swarms using a private
  `ranged` stream per seed and floor. Floors 3, 6 and 9 each add one ranged enemy.
- `RangedUnit` wakes on sight. A clear cardinal lane takes priority over movement.
  It locks up to five cells for one turn and spends the next turn resolving the warning.
  Otherwise it retreats inside three cells or follows a shortest path while respecting
  that minimum distance. Death cancels its warning through `TelegraphedAttack`.
- `SwarmUnit` extends `DamageableEntity` with `CombatConfig.SWARM_UNIT_HP` (1) and deals
  `CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS` (1) through the same `attacked_player` signal shape,
  `blocks_cell`, line-of-sight wake check (`BasicDemon.has_line_of_sight`), and one-action-per-turn
  BFS movement/attack rule as `BasicDemon` (no telegraphs). Members of a group link via weak
  references (`set_group`); calling `wake()` (on sight or via `on_noise` from `NoiseBus`) wakes every
  living member of that group. Other enemy types ignore noise in v1.
- `SwarmSpawner` places groups of `CombatConfig.SWARM_GROUP_SIZE` (3) starting on floor 2 using
  `CombatConfig.swarm_group_count_for_floor(floor_index)` (`0` on floor 1; `1 + (floor_index - 2) / 3`
  from floor 2) and a private `RngService` instance seeded from `(run_seed, floor_index)` on the
  `swarm` stream so demon spawns are never altered. Each group picks a distinct non-start room when
  available and expands breadth-first (N, E, S, W) from a random free cell, avoiding landmarks and
  already-occupied enemy cells and clamping if fewer cells fit.
- `Miniboss` (the Warden) guards `FloorData.upgrade_table_room`. It wakes on sight and never leaves
  the room or enters its center cell. Each turn it does one thing, in this order: resolve its slam,
  warn the three cells of `PlayerAttacks.melee_cells_for` if the knight is in them, turn to face a
  cardinally adjacent knight, or step along a shortest path. It steps at most once every
  `CombatConfig.MINIBOSS_MOVE_EVERY_N_TURNS` turns. It is `shove_immune`.
- `MinibossSpawner` picks a free cell of that room on a private `miniboss` stream. It
  returns `NO_CELL` before `MINIBOSS_FIRST_FLOOR` or if the room is full.
- `FinalBoss` guards the beacon room (`BossSpawner.beacon_room`, the room holding
  `FloorData.elevator_cell`) on `CombatConfig.BOSS_FLOOR` only. It wakes on sight, never leaves the
  room or stands on the beacon cell, and is `shove_immune`. Each turn it does one thing, in this
  order: resolve its warning, warn its front arc (like the Warden), warn a clear straight lane when
  the knight is `BOSS_LANE_MIN_RANGE`..`BOSS_LANE_RANGE` cells away (like the ranged unit), turn to
  face a cardinally adjacent knight, or step along a shortest path (every turn).
- `BossSpawner` runs after `MinibossSpawner` and picks a free cell of the beacon room on a private
  `boss` stream. It returns `NO_CELL` on every other floor or if the room is full.
- `RushCrawler` extends `DamageableEntity` with `CombatConfig.RUSH_CRAWLER_HP` (1) and wakes on
  clear line of sight (`BasicDemon.has_line_of_sight`). Awake, it takes one action per turn:
  cardinally adjacent attacks normally via `attacked_player` (cancelling any pause); if paused
  from last turn, it jumps along the remembered line to the 2nd gap tile and hits if the knight is
  still on the remembered cell (staying paused if another enemy occupies the landing tile, and
  never entering the knight's cell); if lined up cardinally with `CombatConfig.RUSH_JUMP_GAP` (2)
  empty walkable tiles between them, it pauses in place and marks the two gap tiles plus the
  knight's cell red on `TelegraphBoard`; otherwise it steps one cell along a shortest BFS path
  toward a tile where adjacent attack or jump setup applies. Killing, shoving, dusting or moving
  the crawler cancels an active pause. `RunSnapshot` persists `paused` and the remembered jump line.
- `RushCrawlerSpawner` runs after `BossSpawner` on a private `rush` stream (never altering earlier
  enemy placements) and spawns one pack of `CombatConfig.RUSH_PACK_SIZE` (4) starting on
  `CombatConfig.RUSH_FIRST_FLOOR` (4), avoiding the start, altar, upgrade-table and elevator/beacon
  rooms and any occupied cells. `RushView` draws the crawler with idle and crouched placeholder
  SVGs.

### Carrier

From floor 5, EnemySpawner appends one Carrier after the rush pack using the private
carrier stream. Start, altar, table and elevator or beacon rooms are excluded.
The balance simulator uses the same initial roster as Main. Carrier inherits BasicDemon
pursuit and moves every other turn. Cardinal adjacency takes priority over movement
and starts a red, five-cell TelegraphedAttack. On the next turn the carrier dies even
if the knight dodges. Shoving cancels the warning. Sanctifying removes the carrier
without triggering death rewards or acid.

## Enemy telegraphs

Give each warning enemy a `TelegraphedAttack.new(main.telegraph_board, enemy)` and
connect its `hit_player` signal to `Main.apply_hit_to_player`. The basic demon is
the immediate melee exception and keeps its existing attack signal.

At the start of `take_turn(turn)`, return if `advance(turn, player.cell)` resolves
the attack or `is_active()` still reports a pending warning. Starting a warning
with `begin` also spends the turn. The board snapshots the target cells.
After one turn by default, a hit reports the neighboring cell toward the origin
(dominant axis, N/E/S/W tie order). Dodging spends the same enemy turn.
Free actions never run enemies.

Death cancels that enemy's warning. Main clears the board on floor entry,
including restart. `World/TelegraphView` redraws the union of danger cells when
the board changes. `RangedUnit`, `Miniboss`, `FinalBoss` and `Carrier` use this system.

## Hazards

`Main.add_hazard(ElectricFloor.new(cells, offset))` registers walkable plates for the
current floor. Entering a floor (new run, restart, descent or resume) clears the field.
On a fresh floor `Main._place_electric_floors` asks `HazardPlacer.place` (`scripts/gen/`)
for the floor's strips, after enemies and the demonstration demon are placed.
`HazardPlacer` draws from its own `&"hazards"` stream, so terrain, doors and spawns stay
the same for a seed. It picks `HazardConfig.hazards_for_floor(floor)` straight 2-3 cell strips
inside rooms other than the start, altar, upgrade-table and (floor 10) beacon rooms, never
on the elevator or a floor-start enemy or demon cell (`floor_start_occupied`), and
gives consecutive strips consecutive phase offsets so they don't pulse in sync.
The F3 debug overlay shows `Main.electric_floor_count()`.
`Hazard` counts turns from the offset. `ElectricFloor` takes its three phase durations
from `CombatConfig`. `HazardField.is_dangerous(cell)` reports the current live cells.

On `turn_ended`, Main advances the field after actors move and before descent.
Each plate that is now live hits the knight through `apply_hit_to_player` and enemies
through `take_damage`, preserving death rewards. The warning gives one action to move
away at default settings. `World/HazardView` listens for field changes and animates
the warning visually without advancing the cycle.

Carrier death adds an AcidPool at its final position. The pool hits only the knight
for one half-heart on each of three field advances. A field advance processes a copy
so acid created by an electric plate first ticks on the following turn. RunSnapshot
stores the carrier's next movement turn and pending warning. Its optional acid_pools
array stores a live pool's cell and remaining turns. Older saves default to no pools.
Electric strips are not stored. Restore rebuilds them from the seed and the floor-start
roster, and the v2 `electric_phases` array stores each strip's tick, in placement order.
It must match the strip count, and each tick must be within the cycle. Older v2 saves
without it keep the floor-start phases. v1 rejects it.

## Main scene

`scenes/main.tscn` is where the systems above meet. `scripts/world/main.gd` starts the run, generates
one floor, creates `PlayerState`, `PlayerHealth`, `TurnManager` and the floor's `BasicDemon`s, and
connects `PlayerInput` and `TouchGestures`.

```
Main
|- World (scaled by WorldConfig.PIXEL_SCALE, nearest-neighbor filtering)
|  |- FloorView
|  |- Elevator
|  |- Altar
|  |- UpgradeTable (UpgradeTableView)
|  |- DemonstrationDemon (DemonstrationDemonView)
|  |- HazardView
|  |- TelegraphView
|  |- Enemies (DemonView, SwarmView, RangedView, MinibossView, BossView and RushView)
|  |- Knight
|  |  `- Camera (ScreenShake)
|  |- AttackEffects
|  `- NoiseEffects
|- PlayerInput
|- TouchGestures
|- SoundService
`- Hud (CanvasLayer)
   |- ActionButtons
   |- Hearts
   |- FloorCounter
   |  `- Number
   |     `- SectorIcon
   |- ControlHints
   |- CurrencyCounter
   |- DebugOverlay
   |- PauseMenu
   |- PauseCorner
   |- UpgradeScreen
   |- GameOver
   |- TunablesPanel
   `- Ending
```

- The top-left pause button fires `GameActions.PAUSE`. Main listens for
  `PlayerInput.pause_requested`, disables gameplay input and sets `TurnManager.paused`
  so even direct submissions fail. The dimmed `PauseMenu` handles pause again while
  PlayerInput is off. Resume restores input, the tree shows a read-only snapshot of
  run upgrades, and Restart opens a dimmed `RestartPopup` with the confirm check and the
  close X side by side. The check calls `Main.restart()`, while the X, the tree, Resume or
  leaving the menu close the popup without restarting. The overlay leaves
  the scene tree running so UI and visual effects can finish.
- **Control hints** (`scripts/ui/control_hints.gd`, `ControlHints`; tunables in `HintConfig`) — a
  wordless ghost hand on floor 1: a tap on a highlighted tile until the first tile-tap `MOVE`, then
  a looping swipe until the first `TURN`. The melee button (`ActionButtons.get_button`) pulses its `self_modulate` while
  `Main` reports an awake enemy orthogonally next to the knight, until the first `MELEE`. It learns
  from `TurnManager.player_acted` (`watch(turns)` each run); `Main` calls `set_floor` on floor entry
  and `set_enemy_adjacent` from `_refresh`. What's learned is a static, session-wide set, so a
  restart doesn't repeat hints; nothing is saved. `enabled` (default `HintConfig.ENABLED`) turns it
  all off. The node and hand use `MOUSE_FILTER_IGNORE`, and the hand sits above the screen center,
  clear of the bottom buttons. Its loops are Tweens (visual only), not gameplay polling.
- Views only draw. `FloorView` fills a `TileMapLayer` from a `GridMapData`, `KnightView` shows the
  player's cell and facing, and the enemy views show each live enemy's cell and facing
  (dead enemies are removed on `died`). Main redraws on `TurnManager.player_acted` and
  `TurnManager.turn_ended`, so nothing runs per frame.
- **Sectors** (`scripts/world/sector_config.gd`, `SectorConfig`) — pure data: one entry per floor
  1-10, in the design doc's fixed sector order, with an id, a floor tint, a wall tint and a HUD icon
  path. On each `_enter_floor`, Main passes `SectorConfig.for_floor(floor_index)` to
  `FloorView.show_grid(grid, sector)`, which sets the modulate of the floor and wall tiles in its
  own tile set (door tiles and all other nodes are never tinted, so danger, player and effect colors
  don't change), and sets `Hud/FloorCounter/Number/SectorIcon`, a `TextureRect` anchored to the
  left of the floor number. Sectors don't touch generation, so seeds and layouts are unchanged.
- `WorldConfig` is the one place for tile size (24 px), scale (5x, so 9 tiles fit across the portrait
  width) and the art paths. The tile sheet has one tile per `GridMapData.Cell`, in enum order.
- `DebugOverlay` shows seed, turn and facing. The `toggle_debug` action (F3) shows or hides it. It
  starts hidden in release builds.
- `Main.apply_hit_to_player(amount_half_hearts, from_cell)` is the one entry point for enemies hurting
  the knight. All enemies register through `Main.register_enemy(enemy, view, tier = RewardConfig.Tier.NORMAL)`
  for turn order, targeting, `RunCurrency` watching, views and death cleanup. Both melee attacks and
  ranged warnings use `apply_hit_to_player`. A hit that costs health flashes the knight red, and
  `HeartsHud` redraws on `health_changed`. `CurrencyCounter` shows the placeholder icon plus the run
  total and updates only when `RunCurrency.total_changed` fires.
- **Multi-hit enemy health pips.** `HealthPips` (`scripts/world/health_pips.gd`) is attached as a
  child of the enemy view during `Main.register_enemy` only for `MINIBOSS` and `BOSS` tiers (normal
  enemies show nothing). It draws a horizontal row of neutral Bone/Seam segments in a Void outline
  above the sprite, counter-rotated so it stays upright as the enemy turns. Each segment is one
  melee hit's worth of HP (`ceil(hp / melee_damage)`). Pips stay hidden until the enemy has been
  seen (awake or in line of sight) or damaged, update on `DamageableEntity.damaged`, `died`, and
  `RunUpgrades.purchased` (never in `_process`), and vanish on death.
- **Hit feedback.** `FeedbackConfig` (`scripts/core/feedback_config.gd`) holds the shake strengths,
  durations, pulse lengths and the `reduce_motion` / `haptics_enabled` defaults (shake and vibration
  both on). A hit that costs health also calls `Main.haptics.pulse(ms)` (`Haptics`,
  `scripts/core/haptics.gd`, a wrapper around `Input.vibrate_handheld` with an `enabled` flag that is
  a no-op on desktop) and shakes `World/Knight/Camera` (`ScreenShake`, `scripts/world/screen_shake.gd`).
  A hit of a whole heart or more uses the stronger shake and longer pulse. A killing hit vibrates but
  doesn't shake over the game-over screen. The Warden's or the final boss's death gives one strong
  shake. `ScreenShake` offsets the camera with a fixed two-sine wobble that decays to zero. It runs
  `_process` only while a shake is active and always ends at the exact offset it started from. It
  never uses the gameplay RNG, so shake and vibration can't change a seeded run.
  `ScreenShake.reduce_motion` turns shaking off.
- **Utility:** Each floor equips Shove. The Spirit Dash upgrade is passive. PlayerMovement
  uses the same tile paths for discounted dashes, charging 1 AP when ready. TurnManager
  keeps DashAbility across floors and counts four full turns after the activation turn.
  Run and Gun reduces the attack cost to 1 AP. TurnManager restricts any remaining point
  to movement or turning. RunSnapshot saves both the restriction and Dash timing.
  ActionButtons follows the equipped icon and cooldown
  via `changed`. AttackEffects flashes the two shove cells blue before enemies respond.
- **Player combat:** Each floor creates one `PlayerAttacks` bound to the floor's grid, `player`,
  `turns` and spawned enemies, and hands it to `PlayerInput`. `melee_resolved` and
  `ranged_resolved` trigger brief placeholder visuals on `AttackEffects` (three-cell arc flash for
  melee; shot line along the path for ranged, including misses into walls) and `DemonView.flash_hit()`
  on surviving hit enemies. `noise_emitted` routes through `NoiseBus`, waking in-range `SwarmUnit`
  groups and spawning a fading neutral `NoiseBubble` (`scripts/world/noise_bubble.gd`) under
  `World/NoiseEffects`. On `died`, dead enemies are removed from `enemies`, `PlayerAttacks`,
  `TurnManager`, `NoiseBus` and `World/Enemies` before enemy turns run.
- **Altar tutorial.** After normal enemies spawn, `DemonstrationDemon.place` takes the first
  unoccupied altar-room corner in a private seeded `tutorial` stream order. Four occupied corners
  leave the room without a cage. The cage sets `GridMapData.movement_blocker` for pathfinding and
  movement. Shots use terrain alone. The demonstration stays outside turn order, targets and rewards.
  Main updates its posture when the live list changes, ignoring enemies above `NORMAL` tier. Planting hides it, frees its cell and
  adds a puff to AttackEffects. Each floor gets a fresh placement.
- **Sanctifying:** The altar is the walkable center cell of `FloorData.altar_room`, drawn by
  `AltarView`. Main's interaction handler plants the cross when `Sanctification.can_plant()` allows it
  (knight on the altar, or facing it from the next cell). It marks the floor, heals the knight and
  removes every `NORMAL`-tier enemy without `died` (the Warden stays): each is unregistered, unwatched by `RunCurrency`,
  has its warning cancelled and leaves a `DustEffect` under `AttackEffects`. Only then does it submit
  the free `INTERACT` action, so no enemy acts. `Sanctification` survives the elevator and is
  replaced on restart.
- **Final boss:** On the last floor Main registers the `FinalBoss` with `RewardConfig.Tier.BOSS`
  (pays 10), emits `boss_defeated` when it dies and sets `is_boss_defeated` (false on earlier
  floors, reset on restart, and true at once if the boss floor has no room for the boss).
  Sanctifying leaves it alone because it is not `NORMAL` tier.
- **Miniboss and upgrade table:** Each floor creates one `UpgradeTable` at the center of
  `FloorData.upgrade_table_room`, drawn by `UpgradeTableView` (locked, open, or used). Main emits
  `miniboss_defeated` when the floor's Warden dies, unlocks the floor's table, and sets
  `is_miniboss_defeated` (reset on floor entry, and true immediately on a floor without a Warden).
  Sanctifying does not change table state. Main's interaction handler tries planting at the altar
  first, then opening an `OPEN` table as a free `INTERACT` action (standing on or facing it).
  Opening disables `PlayerInput` and shows `UpgradeScreen`, a full-rect modal `ColorRect` that
  blocks touches behind it, lists rows from `UpgradeTable.rows()` with `+`/`-` touch buttons in a
  scrolling area above a fixed footer (default view), and toggles to `SkillTreeView` via the
  footer's tree/list button without losing the basket. `SkillTreeView` (`scripts/ui/skill_tree_view.gd`)
  is a reusable `MarginContainer` that lays out implemented picks across the three branches using
  each pick's `tree_position`, draws prerequisite edges, and distinguishes owned, reachable and
  locked states; in interactive table mode tapping a reachable pick toggles it in the shared
  basket, and in read-only mode (`show_owned`/`show_upgrades`) it renders state with no table or
  purchasing. `UpgradeScreen` confirms purchases (updating `HeartsHud`, `CurrencyCounter` and
  `SkillTreeView`, and marking the table `USED`), or cancels on Close and re-enables input.
- **Elevator travel:** On floors 1–9 a move onto the elevator unregisters the old demons during
  `player_acted`. If unspent AP remain, Main descends immediately so those points carry to the next
  floor; on the last AP, it sets `_descending` and calls `_descend()` at `turn_ended`. Descending
  advances the floor number and calls `_enter_floor()`, rebuilding the grid, player position and
  facing, movement and combat bindings, and enemies, clearing active attack effects, moving the
  elevator sprite and updating the HUD number. The seed, health, turn manager and `RunCurrency`
  last the whole run (surviving enemies on the previous floor are unwatched before clearing).
- **Victory:** Floor 10 replaces the elevator sprite with a beacon that lights on boss defeat.
  After altar and table checks, interacting on or facing the lit beacon is free. Main disables
  gameplay input and emits `run_won(kind, sanctified_count)` once. `EndingRules` selects Shepherd
  for all ten sanctified floors and Call of Aid otherwise. `EndingScreen` shows the corresponding
  emblem and one pip per floor, then routes share and restart to Main. No result is persisted.
- **Death:** Main unregisters every demon, which also stops those that haven't acted yet this turn,
  turns off `PlayerInput`'s input handling, and shows `GameOverScreen`, which catches all touches
  and routes share and restart to Main.
- **Share card** (`scripts/ui/share_card.gd`, `ShareCard`) — pure CPU `Image` renderer (`720x960`
  PNG) triggered by the wordless share button on `EndingScreen` and `GameOverScreen`. Displays an
  in-universe mission debrief with seed, streak difficulty (`0..7`), enemies killed, floors
  sanctified (with a 10-pip bar), damage taken (formatted from half-hearts), and outcome (`CALL OF AID`,
  `SHEPHERD`, or `DEATH`), with outcome-distinct space-gothic frames, a carved `0..7` scale, and a
  rising biomechanical corruption fill scaled by difficulty. Exports via
  `JavaScriptBridge.download_buffer` on Web (`image/png`) and writes under `user://share_cards/`
  off-web.
- **Restart:** `Main.restart()` takes a new seed from the system clock and begins a fresh run on floor 1.
  This is the only place a seed comes from outside the run.
- **Run snapshot** — `RunSnapshot.capture(main)` writes a JSON-safe version 2 dictionary between
  turns. It stores the seed, depth, turn, health, currency, sanctification, upgrades, utility,
  knight pose, table state, defeat and victory flags, run counters (`damage_taken`, `enemies_killed`,
  optional on restore for legacy saves), open, closed and broken door states (`doors`), and live enemies in turn order. The basket
  and transient effects are excluded. Version 1 snapshots retain their floor-start semantics.
- `Main.resume_from(data)` works before or after scene readiness. `RunSnapshot.restore` validates
  on a detached seeded floor (applying saved `doors` — or opening all doors when a legacy v2
  save omits `doors` — before validating player/enemy walkability). `EnemySpawner.initial_roster` reproduces the original occupied
  altar corners so the demonstration demon keeps its position even after enemies move or die.
  Invalid data returns `ERR_INVALID_DATA` before replacing live state.
- `EnemySpawner.from_dict` constructs each survivor and applies its saved state, including the
  Warden's move timer. `TelegraphedAttack` restores each warning on the shared board with its
  remaining delay. `Main.register_enemy` reconnects turns, targets, rewards and views. Main
  reconnects boss deaths and relinks surviving swarm peers by group.
- **Save slots** (`scripts/core/save_slots.gd`, `SaveSlots`) — plain `RefCounted` local storage
  managing three independent versioned JSON files (`slot_1.json`..`slot_3.json`, default base
  directory `user://saves`, configurable for tests). Each file wraps `{format_version, saved_at,
  floor_index, snapshot}` so `list()` reads slot summaries without validating or rebuilding floors.
  `write()` validates via `RunSnapshot.validate()`, writes to a `.tmp` file, and renames it into
  place so failed writes leave any previous save intact. `read()` validates the full snapshot and
  checks `floor_index` agreement; `take()` reads and deletes the slot on success (suspend-save
  semantics). Empty, truncated, corrupt, wrong-type or unknown-version files are reported as errors
  in summaries (`is_empty = true`, non-`OK` `error`) without crashing or mutating the broken file.
- **Slot screen** (`scenes/start.tscn`, `scripts/ui/slot_screen.gd`, `SlotScreen`) — the project's
  main scene. A plain `Node` that builds three card buttons (floppy-disk icon plus floor number, or a
  plus for an empty or unreadable slot). Opening a slot instantiates `main.tscn` as its own child,
  sets `Main.active_slot` and `Main.save_slots`, and resumes via `read()`. A failed read starts a fresh run.
  Only validated saves show a trash button. The shared `ConfirmPopup` check deletes that slot
  and restores the plus on success. The X leaves it unchanged. When the run's game-over or victory restart button is pressed,
  Main emits `exit_requested`; the slot screen frees Main and shows the refreshed cards again.
- **Challenge runs** use the replay button beside each slot. A challenge instance of `SaveSlots`
  uses the same snapshot format in `slot_N_challenge.json`. It reads normal progress for difficulty
  and discovery but ignores progression writes. The button resumes that file first. A fresh challenge
  starts on floor 1 at the current streak difficulty with the normal save's seed, falling back to
  `slot_N.seed`. Normal wins and deaths record this seed. If neither seed exists, the first challenge
  records a fresh one. Restarting a challenge retains its seed.
- **Action points** appear as a row of lightning icons under `Hud/ActionPoints`. Main refreshes
  them on each action, turn end and floor entry. Unspent points carry through the elevator.
  Snapshots store remaining points, `attacked_this_turn`, passive Dash cooldown/usage, whether the
  utility was just used and which enemies were interrupted by Shove. Older snapshots resume with
  full points and no pending interruptions.
- **Autosave** lives in Main and is active only when `active_slot > 0` (Main loaded on its own, as in
  scene tests, never touches disk; its restart buttons still call `restart()`). `Main.autosave()`
  writes a mid-floor `RunSnapshot` after spending a point mid-turn and after every finished turn (`TurnManager.turn_ended`, reconnected
  after each floor's `PlayerUtility` so the saved cooldown is already ticked), after the upgrade
  screen closes (purchases land after the interact turn's save), on
  `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_APPLICATION_FOCUS_OUT`,
  `NOTIFICATION_WM_WINDOW_FOCUS_OUT`, at the start of a new run (including the pause menu's in-game
  `restart()`, which replaces the slot's old save) and after each descent. The per-turn save is what
  makes web reloads work: on web, `user://` writes reach IndexedDB only on a later frame, and a hidden
  tab stops running frames, so a save made only on focus loss may never be flushed. Resuming keeps
  the file intact until the next autosave. Dying or winning deletes the slot, and `autosave()` refuses while dead or won.
- **Doors** — facing an open or closed door cell with no actor occupying it makes `Main.can_interact()`
  true and lets wait/interact toggle the door (`DOOR_OPEN` <-> `DOOR_CLOSED`) as a free `TurnAction.interact`
  (no turn passes, enemies do not act, `FloorView.update_cell()` redraws the tile, and `autosave()` persists
  the change when a slot is active). Altar, upgrade table and beacon interactions keep priority over doors.
  Awake enemies use `DoorBreaking.path` for pursuit. Its breadth-first search delays closed doors
  by one turn. A chaser spends that turn breaking the door in place, then can pass on a later
  move. Room-bound enemies still stay in their room. `GridMapData.door_broken` tells Main to
  redraw the frame and broadcast `DOOR_BREAK_NOISE` at the door through NoiseBus. Toggling
  emits a quarter of that radius rounded up. Both produce bubbles and can wake swarms.
  Broken frames stay walkable and cannot be toggled. Snapshot v2 stores them as open with
  an optional `broken: true` flag. Older rows without the flag remain intact doors.
- **Audio** (`scripts/audio/sound_config.gd`, `scripts/audio/sound_service.gd`) — `SoundConfig`
  maps the 13 v1 cue ids (`melee`, `shot`, `shove`, `player_hit`, `enemy_hit`, `enemy_death`,
  `warning`, `sanctify`, `upgrade_bought`, `elevator`, `boss_defeated`, `victory`, `game_over`)
  to cached deterministic `AudioStreamWAV` placeholder tones (replaceable later with audio asset
  paths). `SoundService` is a child node of `Main` (`Main.sound`) using a small pool of
  `AudioStreamPlayer`s, a `muted` flag, linear `volume` (default `0.7`), `last_played` history for
  tests, and a Web first-gesture unlock gate (`_input`) so browsers do not log autoplay errors
  before the first tap. `Main` hooks existing combat, health, upgrade, telegraph, elevator, boss,
  and ending signals into `sound.play()` without changing gameplay rules (and suppresses `warning`
  during `apply_run_snapshot`). Every cue has a visual twin listed in `docs/SOUND_DIRECTION.md`.
  `MusicPlayer` (`scripts/audio/music_player.gd`) shares the Web unlock gate. Main updates
  the drone, percussion and choir mix on floor and turn refreshes. Sanctification adds a
  timed choir swell. Music has independent players and a separate mute preference.
- **Settings** (`scripts/core/settings.gd`, `Settings`) — plain `RefCounted` preferences store
  holding `sound_on`, `music_on`, `vibration_on`, and `shake_on` (all defaulting to on), persisted via
  `ConfigFile` to `user://settings.cfg` (separate from `SaveSlots`, with `Main.settings_path`
  overridable in tests). Missing, unreadable, or malformed files fall back to defaults without
  crashing. `PauseMenu` displays a row of four icon toggle buttons (`SoundToggle`, `MusicToggle`,
  `VibrationToggle`, `ShakeToggle`, struck-through when off) that emit `setting_toggled` to
  `Main`, which applies the change immediately to `SoundService`, `MusicPlayer`, `Haptics`, and `ScreenShake`
  and saves to disk.
- `run_seed` and `floor_index` are exported on Main and set up the first run of each launch.

## Balance tools

For tuning by feel. Both only read the numbers, which stay in their config classes.

- `Tunables.entries()` (`scripts/combat/tunables.gd`) lists every number in `CombatConfig`,
  `RewardConfig` and `UpgradeConfig` with its value and the file and constant to edit. A test fails
  if a config constant isn't listed. `TunablesPanel` shows the list in debug builds with the
  `toggle_tunables` action (F4).
- `scripts/tools/balance_sim.gd` is a headless command that plays many seeds with a simple bot and
  reports each floor's enemies, turns, hearts lost, deaths and earned currency. Its header has the usage.
  `SimulatedFloor` plays one floor with the real spawners, enemies and `TurnManager` but no scene.
  Both Main and the simulator use `EnemySpawner.initial_roster` to build the enemy list.

## Not built yet

Quicksave and monetization extension points remain future work.
