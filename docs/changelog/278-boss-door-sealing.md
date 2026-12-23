# #278 Boss door sealing

## What changed
- `scripts/core/grid_map_data.gd`: added `sealed_doors` state plus `is_door_sealed(cell)`, `seal_door(cell)` (sets `DOOR_CLOSED` and marks sealed) and `unseal_door(cell)` (clears sealed and opens to `DOOR_OPEN`).
- `scripts/enemies/boss_spawner.gd`: added `beacon_room_doors(floor_data)` returning every doorway cell directly bordering the floor 10 beacon room in deterministic row-major order.
- `scripts/enemies/final_boss.gd`: updated `take_turn` per El Cid's owner decision on #278 so `offer_on_sight` only triggers `surrender_offered` once the knight has stepped inside the floor 10 beacon room (not from the corridor or doorway threshold).
- `scripts/enemies/door_breaking.gd` and `scripts/enemies/ranged_unit.gd`: prevented enemies from entering, routing through or breaking sealed doors.
- `scripts/world/floor_view.gd`: drew a distinct placeholder sealed-door lock overlay (iron rim, crimson crossbars and gold lock sigil) over sealed doors and exposed `is_door_sealed(cell)`.
- `scripts/world/main.gd`:
  - Added `signal boss_doors_sealed`.
  - Blocked `_can_toggle_door` on sealed doors.
  - Sealed every doorway of the floor 10 beacon room on offer rejection (`_resolve_offer(false)`), redrawing tiles/overlay, playing `door_close` and emitting `boss_doors_sealed`.
  - Unsealed and opened sealed doors when the final boss dies (`_on_boss_died`).
  - Left doors unsealed when the offer is accepted.
- `scripts/core/run_snapshot.gd`: saved optional `"sealed_doors"` when non-empty, validated and restored it on load (rejecting malformed or inconsistent payloads), and preserved older saves without `"sealed_doors"` unchanged.
- `tests/world/test_boss_door_sealing.gd`: added 7 scene/unit tests covering the inside-room offer delay, sealing all beacon room doorways and signal emission, movement/sight/shot/toggle/door-breaking blocking, unsealing on boss defeat, accepting leaving doors unsealed, snapshot round-trip/legacy/validation, and determinism.

## Why
Lock in the floor 10 final battle when the knight rejects the final boss's surrender offer, with indestructible encounter-controlled boss doors and a clean `boss_doors_sealed` signal for the follow-up haptics issue (#281).

## Affected systems
Core grid state, enemy door breaking, final boss encounter, floor view, world main scene, run snapshots.

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` and `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`: no matches.
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`: 889/889 passing (112,740 asserts across 102 scripts).
- New tests: `tests/world/test_boss_door_sealing.gd` (7 tests, 114 asserts).

## Risks
- Sealed-door visuals are placeholder overlay art drawn on `FloorView._overlay`.

## Follow-ups
- #281: extra haptics reacting to `boss_doors_sealed`.
