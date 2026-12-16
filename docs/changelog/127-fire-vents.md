# Fire vents (#127)

**What changed**
- Added `FireVent` (`scripts/hazards/fire_vent.gd`), a single-cell neutral floor hazard extending `Hazard` that cycles through `OFF -> WARN -> ON` using `CombatConfig`'s existing hazard cycle lengths and damage values (`HAZARD_DAMAGE_HALF_HEARTS` for the knight, `HAZARD_ENEMY_DAMAGE` for enemies).
- Added fire-vent floor counts and period helpers to `HazardConfig` (`VENTS_PER_FLOOR`: 0 on floors 1-2, 1 on floors 3-6, 2 on floors 7-10).
- Added `HazardPlacer.place_fire_vents()` on its own `"fire_vents"` RNG stream so existing rooms, doors, enemies and electric strips stay unchanged for any seed. Vents are placed on single `FLOOR` cells inside eligible rooms and avoid electric strips, doorways, the start cell, the elevator, occupied floor-start cells, and the start, altar, upgrade-table and floor-10 beacon rooms.
- Added three distinct 24x24 placeholder SVGs (`assets/placeholder/tile_fire_vent_{off,warn,on}_placeholder.svg`) and updated `HazardView` to render fire vents with them (pulsing during `WARN` without countdown text).
- Wired fire-vent placement into `Main._place_floor_hazards()` and added `Main.fire_vent_count()`.
- Added `fire_vent_phases` capture, validation, and restore in `RunSnapshot` (preserving compatibility with older v2 saves without the key and rejecting v1 saves that include it).
- Added `tests/hazards/test_fire_vent.gd` and updated `tests/core/test_run_snapshot.gd` for the new optional snapshot key.

**Why**
Implements the second cycling neutral floor hazard from the design doc ("Environmental Hazards" and "Hazard Faction Rules") as specified in #127.

**Affected systems**
`HazardConfig`, `FireVent`, `HazardPlacer`, `HazardView`, `Main`, `RunSnapshot`.

**Tests**
Ran headless Godot import, script-error scan (`import.log`), and the full GUT test suite including `tests/hazards/test_fire_vent.gd`.

**Risks / follow-ups**
- Verified headlessly only; placeholder readability on mobile screens has not been visually checked in the editor.
- `DebugOverlay` continues to display `electric_floor_count()` to keep existing overlay assertions intact.
- Vacuum breaches, player-activated hazards, and balance tuning remain out of scope.
