# #278 Boss door sealing

## What changed
- `scripts/core/grid_map_data.gd`: added `sealed_doors` state plus `is_door_sealed(cell)`, `seal_door(cell)` (closes any `DOOR_OPEN`, `DOOR_CLOSED`, or `DOOR_BROKEN` doorway back to `DOOR_CLOSED` and marks it sealed) and `unseal_door(cell)` (clears sealed and opens to `DOOR_OPEN`).
- `scripts/enemies/boss_spawner.gd`: added `beacon_room_doors(floor_data)` returning every doorway cell directly bordering the floor 10 beacon room in deterministic row-major order.
- `scripts/enemies/final_boss.gd`: updated `take_turn` per El Cid's owner decision on #278 so `offer_on_sight` only triggers `surrender_offered` once the knight has stepped inside the floor 10 beacon room (not from the corridor or doorway threshold).
- `scripts/enemies/door_breaking.gd` and `scripts/enemies/ranged_unit.gd`: prevented enemies from entering, routing through or breaking sealed doors.
- `scripts/world/floor_view.gd`: drew a distinct placeholder sealed-door lock overlay (iron rim, crimson crossbars and gold lock sigil) over sealed doors and exposed `is_door_sealed(cell)`.
- `scripts/world/main.gd`:
  - Added `signal boss_doors_sealed`.
  - Blocked `_can_toggle_door` on sealed doors.
  - Sealed every doorway of the floor 10 beacon room on offer rejection (`_resolve_offer(false)`), first pushing any living enemy standing on a doorway to the nearest free walkable tile (preferring outside the beacon room) and cancelling position-bound telegraphs, and skipping sealing if a doorway remains occupied (e.g. by `movement_blocker`), then redrawing tiles/overlay, playing `door_close` and emitting `boss_doors_sealed`.
  - Unsealed and opened sealed doors when the final boss dies (`_on_boss_died`).
  - Left doors unsealed when the offer is accepted.
- `scripts/core/run_snapshot.gd`: saved optional `"sealed_doors"` when non-empty, validated and restored it on load (requiring a resolved rejection `offer_resolved == true` and `offer_accepted == false` and rejecting malformed or inconsistent payloads), and preserved older saves without `"sealed_doors"` unchanged.
- `tests/world/test_boss_door_sealing.gd`: added 9 scene/unit tests covering the inside-room offer delay, sealing all beacon room doorways and signal emission, movement/sight/shot/toggle/door-breaking blocking, unsealing on boss defeat, accepting leaving doors unsealed, evicting a pursuing enemy (with active telegraph) off a sealing doorway, skipping a doorway occupied by `movement_blocker`, snapshot round-trip/legacy/validation (including missing or false `offer_resolved`), and determinism.
- `tests/world/test_final_boss_scene.gd`: updated the pre-#255 legacy save simulation in `test_rejection_is_deterministic_and_legacy_fights_stay_awake` to also strip `sealed_doors`, matching saves written before #278.

## Why
Lock in the floor 10 final battle when the knight rejects the final boss's surrender offer, with indestructible encounter-controlled boss doors and a clean `boss_doors_sealed` signal for the follow-up haptics issue (#281).

## Affected systems
Core grid state, enemy door breaking, final boss encounter, floor view, world main scene, run snapshots.

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` and `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`: no matches.
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`: 891/891 passing (112,803 asserts across 102 scripts).
- New tests: `tests/world/test_boss_door_sealing.gd` (9 tests, 177 asserts).

## Risks
- Sealed-door visuals are placeholder overlay art drawn on `FloorView._overlay`.

## Follow-ups
- #281: extra haptics reacting to `boss_doors_sealed`.
