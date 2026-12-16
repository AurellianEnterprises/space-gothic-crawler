# Treasure chest: small kill-currency pickup (#156)

## What changed
- Added `TreasureChest` (`scripts/core/treasure_chest.gd`), `ChestPlacer` (`scripts/gen/chest_placer.gd`), and `ChestView` (`scripts/world/chest_view.gd`), plus a `Chests` node under `World` in `scenes/main.tscn`.
- Added placeholder sprites `assets/placeholder/chest_closed_placeholder.svg` and `assets/placeholder/chest_open_placeholder.svg` (24x24, palette neutrals/brass/bone only) registered on `WorldConfig`.
- Added `RewardConfig.CHEST_KILL_CURRENCY = 2`, listed it in `Tunables._REWARDS`, and added `RunCurrency.add(amount)`.
- Placed at most one closed chest on ~50% of generated floors using a dedicated `"chests"` RNG stream after enemies, demonstration demon, cycling hazards, and the optional currency miniboss are placed, avoiding start, elevator, altar, upgrade-table, doorways, enemies, and hazards.
- Wired chest opening into `Main.can_interact()` and `Main._try_interact()` (standing on or facing a closed chest), awarding 2 kill currency once, switching the sprite to open, and autosaving.
- Saved and validated optional `"chests"` positions and open states in `RunSnapshot` (keeping older v2 saves compatible and rejecting `"chests"` in v1 saves or on forbidden/hazard/duplicate tiles).
- Added `tests/world/test_treasure_chest_scene.gd` and updated `tests/core/test_run_snapshot.gd` and `tests/core/test_run_currency.gd`.

## Why
Gives some floors a small, deterministic, repeatable kill-currency pickup that integrates with Wait/Interact and mid-floor save/restore without shifting existing layouts, enemies, doors, or hazards for a seed.

## Affected systems
- Floor generation / placement (`ChestPlacer`, `Main._enter_floor`)
- Interaction & currency (`Main`, `TreasureChest`, `RunCurrency`, `RewardConfig`, `Tunables`)
- Mid-floor snapshots (`RunSnapshot`)
- World rendering (`ChestView`, `WorldConfig`, `scenes/main.tscn`)

## Tests run
- `godot_console --headless --path . --import` + script error scan on `import.log`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- Spawn chance is set to 50% (matching optional currency miniboss frequency) and uses placeholder art; visual readability on a portrait phone is untested headlessly.
- Opening a chest uses visual feedback (sprite swap, interact-button dim, currency counter increment) with no dedicated sound ID yet.
