# #87 Sector themes

## What changed
- New `SectorConfig` (`scripts/world/sector_config.gd`): ten entries, one per floor in the design
  doc's fixed sector order, each with an id, floor tint, wall tint and icon path.
- `FloorView.show_grid(grid, sector)` tints the floor and wall tiles through their tile data;
  door tiles stay untinted. New `FloorView.tile_tint(type)` reads the current tint.
- Main passes the floor's sector to `FloorView` on every floor change and sets the new
  `Hud/FloorCounter/Number/SectorIcon` (`TextureRect`, anchored left of the floor number).
- Ten 22x22 placeholder icons: `assets/placeholder/sector_<id>_placeholder.svg`.
- `docs/ART_DIRECTION.md` gains a "Sector palettes" table; `docs/ARCHITECTURE.md` describes sectors.

## Why
All ten floors looked the same. Now progress reads at a glance by palette and icon, with no text.

## Affected systems
Floor drawing, HUD floor counter. Generation, enemies, seeds and saves are untouched.

## Tests run
- `godot_console --headless --path . --import`: no script errors.
- Full GUT suite: 345/345 passing, including new `tests/world/test_sector_config.gd` (10 entries in
  order, icons exist and are 22x22, distinct tints and icons, tints light and not reserved, clamping) and
  `tests/world/test_sector_scene.gd` (floors 1-10 show their tint and icon, doors and other nodes never
  take a sector tint, the same floor looks the same after restart, icon fits on screen left of the
  number and clear of the hearts).

## Risks / follow-ups
- Tints and icons are placeholder values, tuned by reading numbers, not on a device. The owner may
  want to adjust them after seeing them on a phone.
- The icon is shown at 3x (66 px) so it fits the number's line height; the rest of the HUD uses 5x.
