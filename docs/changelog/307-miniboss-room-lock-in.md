# #307 Boss / miniboss room lock-in

## What changed
- Added `MinibossEncounter` (`scripts/enemies/miniboss_encounter.gd`) to track each non-final
  miniboss encounter (Warden, currency guard, secret-room guard) through `PENDING`, `TELEGRAPHING`,
  `LOCKED`, and `DEFEATED`, with generalized `room_doors`, hallway skull tile lookup, and
  deterministic occupied-tile fallback spawn selection.
- Generalized `BossSpawner.beacon_room_doors` to delegate to `MinibossEncounter.room_doors`.
- Extended `GridMapData` (`scripts/core/grid_map_data.gd`) with `SealKind` (`BOSS` vs `MINIBOSS`)
  so miniboss-locked doors and floor 10 final-boss sealed doors are tracked and unsealed
  independently.
- Updated `Main` (`scripts/world/main.gd`) so fresh floors keep Warden, currency, and secret-room
  minibosses pending at their exact planned cells (preserving floor-start occupancy for hazards,
  pickups, demonstration demon, and diagonal shooter). Stepping onto any tile inside a pending
  room (walk, dash, Lunge, or hazard relocation — never the doorway tile) seals every entrance
  (including broken doors), evicts doorway enemies (#278), displays skull icons outside entrances,
  plays a brief fire telegraph (`MinibossFireEffect`), plays the new `&"miniboss_spawn"` cue,
  and registers the miniboss asleep. Defeating that miniboss unseals only its own entrances,
  removes its skull icons, and preserves all existing rewards.
- Updated `FloorView` (`scripts/world/floor_view.gd`) to render a placeholder yellow/black diagonal
  caution-tape overlay on miniboss-locked doors (distinct from the #278 final-boss lock overlay)
  and placeholder skull icons on hallway-side floor tiles immediately outside locked entrances.
- Added `MinibossFireEffect` (`scripts/world/miniboss_fire_effect.gd`) and synthesized placeholder
  8-bit burning cue `&"miniboss_spawn"` in `SoundConfig` (`scripts/audio/sound_config.gd`).
- Updated `RunSnapshot` (`scripts/core/run_snapshot.gd`) with optional `pending_minibosses` and
  `locked_minibosses` fields, relaxed `_apply_sealed_doors` for miniboss-locked entrances while
  keeping floor 10 final-boss validation intact, supported restoring mid-telegraph saves without
  losing the miniboss, and kept older saves loading unchanged without retroactive locking.
- Updated `tests/gen/test_seed_regression.gd` to include pending minibosses at their planned
  roster positions so `tests/gen/seed_fingerprints.json` remains unchanged.

## Why
Prevents the knight from standing in a hallway and safely shooting a miniboss that cannot leave
its room.

## Affected systems
`GridMapData`, `MinibossEncounter`, `BossSpawner`, `FloorView`, `MinibossFireEffect`,
`SoundConfig`, `Main`, `RunSnapshot`.

## Tests
- New `tests/world/test_miniboss_lock_in.gd`.
- Updated existing scene/snapshot/seed tests for delayed miniboss spawning.
- Full GUT suite and headless Godot import check.

## Risks / follow-ups
- `scripts/tools/simulated_floor.gd` was intentionally left unchanged (places Warden and currency
  guard at floor start for balance simulation), as noted in the issue.
- Placeholder caution-tape, skull icon, fire animation, and `&"miniboss_spawn"` cue are procedural
  placeholders; final art/audio is out of scope.
