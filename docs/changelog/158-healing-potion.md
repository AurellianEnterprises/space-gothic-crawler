# Healing potion pickup (#158)

## What changed
- Added `HealingPotion` (`scripts/core/healing_potion.gd`), `PotionPlacer` (`scripts/gen/potion_placer.gd`), and `PotionView` (`scripts/world/potion_view.gd`) with distinct placeholder art (`assets/placeholder/potion_placeholder.svg`, `assets/placeholder/button_potion_placeholder.svg`).
- Placed at most one healing potion on some generated floors (`SPAWN_CHANCE = 0.4`) using a dedicated seeded `"potions"` RNG stream so rooms, doors, enemies, hazards, and chests stay unchanged for a seed. Excludes start, elevator, doorways, altar/upgrade-table centers, initial enemies, demonstration demon, hazards, and chests.
- Stepping onto a potion picks it up into a single held slot (`has_potion`) without healing automatically; a second potion stays on the floor while already holding one. Held potions persist across floor descents and reset on restart.
- Added `PotionButton` (`scripts/ui/potion_button.gd`) and `GameActions.DRINK_POTION` (`drink_potion` action, key `H`) showing a small drink button above the action row while holding a potion. Drinking restores `CombatConfig.POTION_HEAL_HALF_HEARTS` (2 half-hearts / 1 whole heart), clamped to maximum health, consumes the potion as a free interact action, and autosaves.
- Extended `RunSnapshot` to save, validate, and restore `potions` and `has_potion` while staying compatible with older v1/v2 saves.
- Added `tests/world/test_healing_potion_scene.gd` and updated `tests/core/test_run_snapshot.gd` and `Tunables`.

## Why
Gives players a small, carryable backup heal without replacing floor sanctification as the primary healing mechanic.

## Affected systems
- Floor generation (`PotionPlacer`)
- World view & main scene (`PotionView`, `main.gd`, `main.tscn`, `WorldConfig`)
- Input & HUD (`GameActions`, `InputConfig`, `PlayerInput`, `PotionButton`, `project.godot`)
- Balance config & tunables (`CombatConfig`, `Tunables`)
- Save/restore (`RunSnapshot`)

## Tests run
- `godot_console --headless --path . --import` + script error scan
- `tests/world/test_healing_potion_scene.gd`
- Full GUT test suite (`tests/`)

## Risks / follow-ups
- Headless only; phone thumb-zone feel and potion spawn rate (`0.4`) should be tuned during playtesting.
- Drinking a potion does not yet have a dedicated sound ID (kept v1 `SoundConfig.IDS` unchanged; visual feedback is heart refill and button disappearance).
