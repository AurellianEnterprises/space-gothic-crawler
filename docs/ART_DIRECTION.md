# Art direction

The shared reference for everything drawn in the game, placeholder or final.

**How to read the tags.** Every rule starts with one of these:

- **[Design doc: Section]**: approved. The named section of `docs/design/GAME_DESIGN.md` says it.
- **[Proposed]**: a suggestion waiting for El Cid. Follow it for placeholders so they match each other,
  but don't treat it as approved. Where it describes what the code already does, it says so.
- **[Open: owner to decide]**: the design doc is silent and only the owner can choose. Don't fill it in.

If this file and the design doc ever disagree, the design doc wins.

## Style in one paragraph

**[Design doc: Art Direction]** Simple 2D pixel art in a space-gothic style: "more derelict sci-fi
station than medieval cathedral", with gothic motifs layered over industrial architecture. It stays
readable on a portrait mobile display and avoids "excessive decorative noise".
**[Design doc: Visual Communication Rules]** The player should understand almost everything without
reading. **[Proposed]** So no words are drawn into any art, and when detail and readability compete,
readability wins.

Owner inspirations (from issue #30): Darkest Dungeon and The Enchanted Cave 2. Take mood and clarity
from them, not their level of detail.

## Size and scale

The design doc sets no sizes. These rules describe the current code (`WorldConfig`, `KnightView`,
`DemonView`).

- **[Proposed]** Tiles and sprites are 24x24 px (`WorldConfig.TILE_SIZE`). In code today.
- **[Proposed]** The dungeon is drawn at 5x (`WorldConfig.PIXEL_SCALE`): 120 viewport units per tile,
  so 9 tiles fit across the 1080-unit portrait width. In code today.
- **[Proposed]** Nearest-neighbor filtering, whole-pixel positions, no anti-aliasing and no soft edges.
  In SVG placeholders, use whole-number coordinates and `shape-rendering="crispEdges"`.
- **[Proposed]** Scale art only by whole numbers. HUD icons are also 24x24 at 5x, like the hearts.
- **[Proposed]** Characters are seen from above, drawn facing north and rotated in 90 degree steps. In
  code today. They must read in all four directions, so don't bake in light or shadow from one side.
- **[Proposed]** Tiles and fixed objects (altar, elevator) are not rotated.
- **[Proposed]** Leave at least 1 px empty around a character so neighbors never merge.
- **[Proposed]** Anything bigger than one tile uses multiples of 24 (48x48, 24x48). None is needed yet.

## Palette

**[Proposed]** The whole table: 17 colors, with no others in new art except by opacity. Most of the
neutrals come from the existing placeholders.

| Name | Hex | Role |
|---|---|---|
| Void | `#14151c` | Background, outlines, unlit space |
| Wall | `#1d1f29` | Wall panels |
| Seam | `#3a3d4b` | Floor edges, grooves, empty hearts |
| Floor | `#464a5a` | Walkable floor |
| Steel | `#8a8fa0` | Metal in shadow, machinery, conduits |
| Plate | `#c9ccd6` | Lit metal, the knight's armor, default UI symbols |
| Door | `#7a5a34` | Door panels |
| Brass | `#b9a06a` | Door hardware, button frames, gothic trim |
| Bone | `#d9cfc1` | Horns, skulls, dust |
| Corruption | `#98a24a` | Biomechanical growth, bodies of normal enemies |
| Holy gold | `#ffcf5a` | **Reserved:** sanctified and holy things |
| Danger red | `#ff3b4e` | **Reserved:** enemy danger and telegraphs |
| Player blue | `#5aaeff` | **Reserved:** player telegraphs |
| Interact green | `#5fe08a` | **Reserved:** interaction available |
| Rank teal | `#3fc4b8` | Counterpart, base rank |
| Rank violet | `#b48cf5` | Counterpart, rank 2 |
| Rank pink | `#f7a8e0` | Counterpart, rank 3 |

### Reserved colors

Never use these as decoration. The meanings have the tags below; the exact hex values are all Proposed.

- **[Design doc: Enemy Telegraphs]** Enemy danger zones use red.
- **[Design doc: Player Telegraphs]** Player telegraphs use blue.
- **[Design doc: Wait / Interact Button]** The triangle symbol changes color when an interaction is
  available, and "all interaction types use the same active color". The design doc doesn't name the
  color; green is **[Proposed]**.
- **[Proposed]** Holy gold is only for sanctified and holy things, including the knight's holy markings.
  Use Brass for ordinary trim.
- **[Proposed]** Two uses of Danger red outside telegraphs are allowed, because they report harm and
  aren't decoration: the knight's hit flash and the fill of HUD hearts.

## Silhouette and readability

- **[Design doc: Visual Communication Rules]** Communicate with silhouette, color, animation, spatial
  layout, posture, iconography, weapon appearance and environmental change.
- **[Design doc: Enemy Design Philosophy]** Each enemy has "a distinct battlefield job".
  **[Proposed]** So each type has its own silhouette, recognizable as solid black at 1x (24x24).
- **[Design doc: Turn-Based Combat]** "The player's facing direction matters." **[Proposed]** So the
  front of every character is obvious at a glance, from its shape and not only its color.
- **[Proposed]** Characters get a 1 px Void outline, and their main body color has at least 3:1 contrast
  with Floor. Corruption, Plate, Bone and the three rank colors all pass.
- **[Proposed]** Danger red is only about 2.5:1 against Floor and Player blue about 3.7:1, so neither may
  rely on hue alone. Always add a border or hatch, which also helps color-blind players.
- **[Proposed]** Floors are the quietest thing on screen. Put detail on walls.
- **[Design doc: Audio]** Every gameplay-critical audio cue has a visual equivalent, and the game is
  fully playable with sound off.
- **[Design doc: Narrative Philosophy]** Text is limited to the title, the opening and the final boss's
  pre-fight dialogue, with no tutorial popups or explanatory boxes. **[Proposed]** Plain numbers
  (floor number, currency total) may appear in the UI, never inside art.

**[Proposed]** Check before opening a PR: fill the sprite with black and view it at 1x; place it on Floor
beside the knight and the other enemies; turn it all four ways; view it at phone size with sound muted.

## Enemy color and rank

- **[Design doc: Visual Communication Rules]** "enemy color = counterpart rank".
- **[Design doc: Counterpart / Elite]** Higher ranks have a "visible color distinction". Lower ranks
  keep appearing later in the game; rank progression doesn't replace the roster.
- **[Proposed]** The ladder is Rank teal (base), Rank violet (rank 2), Rank pink (rank 3). One hue per
  rank, used on the main body area, and never Danger red.
- **[Proposed]** All ranks share one silhouette. Each rank above base adds one small crest mark, so rank
  doesn't depend on color alone.
- **[Proposed]** Normal types differ by silhouette, not rank color. All use Corruption, Bone and Void:

| Type | Silhouette (Proposed) |
|---|---|
| Carrier | Bulging green sac, dark outline and two short legs. The red cross warns of the burst. A flat green puddle with bright bubbles marks lingering acid. |
| Demon | Broad, square shoulders with two horns pointing forward |
| Swarm | Small and low, about half the demon's area, no horns, pointed front |
| Ranged | Narrow body with one long barrel or limb pointing forward |

- **[Open: owner to decide]** How many ranks there are, and how upgraded minibosses and bosses are marked.

## Feedback visuals

| Cue | How to draw it |
|---|---|
| Knight hit flash | **[Proposed]** Tint the whole sprite red and fade back in about a third of a second. In code today. |
| Enemy hit flash | **[Proposed]** Brighten the whole sprite toward white and fade back. Never red. In code today. |
| Enemy telegraph | **[Design doc: Enemy Telegraphs]** Red danger zone, shown before the attack resolves. **[Proposed]** One 24x24 tile per cell: see-through fill, solid border or hatch, floor still visible. |
| Player telegraph | **[Design doc: Charged Ranged Attack]** Blue targeting visuals that contrast with enemy red. **[Proposed]** Use a different pattern from the red tile, such as corner brackets. |
| Melee and ranged flashes | **[Design doc: Player Equipment Visual Progression]** Keep changes to attack animations "heavily downplayed". **[Proposed]** One brief flat shape on the cells hit or along the shot, then fade. |
| Dust puff | **[Design doc: Wordless Sanctification Tutorial]** The demonstration enemy turns to dust when the cross is planted. **[Proposed]** A few Bone squares spreading out from the cell and fading. Use it only for purified enemies, never ordinary kills. |
| Fearful posture | **[Design doc: Wordless Sanctification Tutorial]** The demonstration enemy appears fearful once all normal enemies are dead. **[Proposed]** Same demon, pulled in and smaller, horns lowered. Change the shape, not just the color. |
| Hearts | **[Design doc: Health System]** Binding of Isaac-style hearts. **[Proposed]** Full, half and empty share one outline; only the fill changes. |
| Sanctified altar | **[Design doc: Sanctification]** The cross is planted in the altar. **[Proposed]** Bare altar in Steel with an empty socket; sanctified altar has the cross standing and Holy gold lit. |
| Noise | **[Design doc: Noise and Aggro]** A brief translucent bubble centered on the source; its size is the loudness. **[Proposed]** A thin Plate ring, so it can't be read as danger. |
| Hazard cycles | **[Design doc: Environmental Hazards]** Shown through animation, never countdown text. |
| Boss and miniboss health pips | **[Design doc: Visual Communication Rules]** Wordless progress readout over multi-hit enemies (Warden and final boss only; normal enemies show nothing). **[Proposed]** A short horizontal row of 3x2 px Bone (`#d9cfc1`) filled / Seam (`#3a3d4b`) empty segments inside a 1 px Void (`#14151c`) outline, 1 px above the sprite, never red or blue, staying upright as the enemy turns. Each pip is one melee hit's worth of HP (`ceil(hp / melee_damage)`), hidden until the enemy is seen or damaged. In code today (`HealthPips`). |

## Sector palettes

**[Design doc: Fixed Sector Progression]** Each floor belongs to a fixed sector, in this order.
**[Proposed]** The look of a sector is a tint on the floor and wall tiles plus a HUD icon next to the
floor number, with no sector name text. Tints multiply the placeholder tiles, stay light (every channel
at least 0.5) so tiles keep their contrast on a phone, and never use the reserved colors. Doors, enemies,
telegraphs, hazards, the knight and effects are never tinted. The values live in `SectorConfig`.

| Floor | Sector | Floor tint | Wall tint | Icon |
|---|---|---|---|---|
| 1 | Docking/Cargo | `#f5ebd1` dusty ochre | `#ebdbb8` | Strapped crate |
| 2 | Habitation | `#ffe0cc` warm lamp | `#ffd1b8` | Bunk with pillow |
| 3 | Industrial/Foundry | `#ffcca8` ember | `#ffb88f` | Anvil |
| 4 | Hydroponics/Life Support | `#d1f5cc` sap green | `#bdebb8` | Leaf on a stem |
| 5 | Reliquary/Chapel | `#f0dbff` incense violet | `#e6c7ff` | Chalice |
| 6 | Security/Armory | `#d6dbe0` gunmetal | `#c7ccd6` | Shield with cross |
| 7 | Research/Apothecarion | `#ccf0eb` reagent teal | `#b8e6e0` | Flask |
| 8 | Reactor/Engine Sanctum | `#fff0b8` reactor amber | `#ffe699` | Reactor ring |
| 9 | Command/Bridge | `#dbe0f5` cold navy | `#ccd1f0` | Helm wheel |
| 10 | Cathedral Core/Beacon | `#fffaf0` ivory | `#faf0e0` | Spired beacon tower |

## Placeholder art

- **[Design doc: AI-Assisted Asset Pipeline]** Placeholders need no approval. They must be clearly marked,
  easy to replace and not treated as final. AGENTS.md project rule 4 sets how: they live in
  `assets/placeholder/` and have `placeholder` in the filename.
- **[Proposed]** Use flat, simple shapes at the same size and facing as the final art, so replacing one
  needs no layout changes.
- **[Proposed]** Keep each art path in `WorldConfig` or another config, never as scattered literals.
- **[Design doc: AI-Assisted Asset Pipeline]** Final candidates need explicit owner approval, and several
  variants rather than one. AGENTS.md adds the `needs-human` label.
- **[Proposed]** Candidates go in `assets/candidates/<name>/`, numbered `_v1`, `_v2` and so on, with a
  `.gdignore` file in `assets/candidates/` so Godot doesn't import them. Game code never points there.

## File naming

- **[Proposed]** Lowercase snake_case: `<category>_<name>[_<state>]_placeholder.<ext>`. Leave out the name
  when the category has only one thing, as in `altar_sanctified_placeholder.svg`.
- **[Proposed]** Categories: `tile`, `knight`, `enemy`, `fx`, `telegraph`, `hud`, `button`, `altar`.
- **[Proposed]** Final art uses the same name without `_placeholder`.
- **[Proposed]** Commit the `.import` file Godot creates beside each asset. Don't write it by hand or copy
  one from another asset, because each holds a unique ID. Never commit `.godot/`.

Existing examples are `tiles_placeholder.svg` (a sheet with one tile per `GridMapData.Cell`, in enum
order), `knight_placeholder.svg` and `button_melee_placeholder.svg`. Older files that don't fit, such as
`basic_demon_placeholder.svg` and `heart_full_placeholder.svg`, keep their names for now.

## Approved motifs

**[Design doc: Project Overview]** Ruined stations and ships, bulkheads, airlocks, conduits, machinery,
reactor spaces, habitation decks, command areas, gothic arches, reliquaries, shrines, cathedral
influences, crusader imagery and biomechanical corruption.

## Rejected directions

None recorded yet. When the owner rejects a direction, add it here with the reason.

## UI style

- **[Design doc: Health System]** Binding of Isaac-style hearts: simple and easy to understand.
- **[Design doc: Wait / Interact Button]** A triangle, play-style symbol with no text label.
- **[Design doc: Utility / Movement Slot]** The utility button shows a symbol for the current effect.
- **[Design doc: Upgrade Discovery]** Undiscovered upgrades look subtly depressed or inset. Known but
  unavailable nodes are dimmed.
- **[Design doc: Shepherd's Streak Shield]** Angel wings represent the stored streak protection.
- **[Proposed]** Buttons share one frame: Wall or Void fill, Brass border, one Plate symbol.
- **[Open: owner to decide]** The typeface for the few places that show text or numbers.

## Character design

- **[Design doc: Core Player Character]** One fixed knight: "crusader + space-age battle suit". Holy
  imagery is "obvious but restrained"; the knight never becomes excessively ornate.
- **[Design doc: Core Player Character]** Possible cues: restrained cross motifs, crusader silhouette,
  practical armor, space-age weapons, reinforced boots, compact backpack or life support, medieval helm.
- **[Design doc: Final Boss]** The final boss isn't monstrous. It looks pure, beautiful, radiant, majestic,
  peaceful and deceptively trustworthy, in heavy contrast with the corruption elsewhere.
- **[Open: owner to decide]** Whether the final boss may use Holy gold as part of its deception.

## Biomechanical corruption

- **[Design doc: Corruption and Difficulty]** Corruption is biomechanical, organic-mechanical, invasive and
  integrated into the architecture.
- **[Design doc: Corruption and Difficulty]** Streak difficulty sets it, not floor depth. It stays about the
  same across all 10 sectors of a run. Difficulty 0 looks relatively intact; 7 is heavily corrupted.
- **[Design doc: Streak Reset Visuals]** Corruption returns to baseline after a streak breaks.
- **[Proposed]** Grow it along walls, conduits and door frames. Keep it off walkable floor, where it could be
  mistaken for an enemy or a hazard.

## Holy and crusader imagery

- **[Design doc: Core Player Character]** Obvious but restrained.
- **[Design doc: Sanctification]** The main holy act is planting a cross in the floor's altar.
- **[Proposed]** One clear holy symbol per object. A plain cross beats an ornate one at 24x24.

## Environment examples

The motifs are from **[Design doc: Project Overview]**; how to draw them is **[Proposed]**.

| Motif | How to draw it |
|---|---|
| Bulkhead | Thick flat wall panel with a Seam line and a few rivets |
| Airlock | Heavy split door with a Brass frame |
| Conduit | One or two straight Steel lines along a wall |
| Gothic arch | Pointed top on an industrial door or wall panel |
| Reliquary | Small Steel case with one Brass accent |
| Shrine | Niche set into a machine wall, with one plain cross |

**[Design doc: Fixed Sector Progression]** recommends ten sectors, from Docking / Cargo to Cathedral Core /
Beacon. **[Open: owner to decide]** whether each sector gets its own accent color or tiles.

## Share card

- **[Design doc: Share Card]** An "in-universe mission debrief", not a generic scorecard, in the space-gothic
  style. Its framing changes with the ending: Antichrist, Call of Aid or Shepherd's Ending.
- **[Design doc: Share Card]** Corruption rises from the bottom like a reservoir level, against a carved
  measurement scale: little or none at difficulty 0, near the top at 7. It is a rising level, not a set
  of separate themes.
- **[Open: owner to decide]** The card's size, layout and framing for each ending.

## Weapon visual progression

- **[Design doc: Player Equipment Visual Progression]** The sword's blade changes with its active upgrade:
  shape, material, edge treatment or a subtle effect.
- **[Design doc: Player Equipment Visual Progression]** The pistol's grip changes with its active upgrade.
- **[Design doc: Player Equipment Visual Progression]** The base weapon stays recognizable.
- **[Open: owner to decide]** The look of each specific upgrade.

## What fits and what doesn't

All examples are **[Proposed]**, applying the rules above.

| Fits | Doesn't fit |
|---|---|
| A steel bulkhead with one pointed arch | A stone castle wall with torches |
| A knight in plain armor with one cross | A knight covered in filigree, capes and halos |
| A floor tile with four faint rivets | A floor tile with cracks, stains and runes competing with sprites |
| An enemy known by its outline | Two enemies that differ only by color |
| A red bordered tile where an attack will land | Red lamps or banners used as decoration |
| Growth fused into a conduit | Loose gore scattered over walkable floor |
| A cross that lights up when planted | The word "SANCTIFIED" |

## Existing placeholders that don't match yet

Issue #30 doesn't change any assets, so these stay until their own issue:

- `basic_demon_placeholder.svg` has a dark red body (about 1.1:1 contrast with Floor) and gold eyes. The
  Proposed rules call for Corruption and Bone.
- `knight_placeholder.svg` has a small crimson panel, which is decorative red.
- `elevator_placeholder.svg` uses a gold close to Holy gold for its arrows.
- The `button_*` icons use a 22-unit grid with fractional coordinates and curves, so they aren't on the
  24x24 pixel grid.
- The heart fill is `#d02a3c`, darker than Danger red.
