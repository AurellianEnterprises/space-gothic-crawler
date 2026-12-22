# Lunge Utility Ability (#275)

## What changed and why
- Added `LungeAbility` (`scripts/combat/lunge_ability.gd`, `id = &"lunge"`, cooldown 3, placeholder icon `assets/placeholder/button_utility_lunge_placeholder.svg`) implementing the Lunge utility ability from the design doc.
- Lunge steps forward up to 2 tiles, stopping before walls, closed doors, cover, movement blockers, or actors, and strikes the first live enemy directly ahead for current melee damage. It fails without spending AP or starting cooldown when it can neither move nor hit.
- Each entered tile runs `Main._on_move_step` so hazards (including electric floors, fire vents, acid pools, spikes, and vacuum breaches), potion pickups, and elevator entry work identically to normal movement. `PlayerUtility.try_use` marks `moved` on the utility action payload when the knight changes cells so stepping onto the elevator triggers the elevator confirmation popup without reopening it on an in-place lunge hit.
- Added the `lunge` upgrade in the Blade branch (`Vector2i(0, 2)`, requiring `wide_sweep`, max level 1, base cost 12) and updated `Main._sync_utility` and `RunSnapshot` (`_VALID_UTILITIES`, `PICKS_ADDED_AFTER_LAYOUT`, and utility/upgrade consistency checks) so Lunge persists across floors and saves, coexists cleanly with Freeze if both are owned, and keeps older saves compatible.

## Affected systems
- Utility combat (`scripts/combat/lunge_ability.gd`, `scripts/combat/player_utility.gd`)
- Skill tree and upgrades (`scripts/core/upgrade_def.gd`, `scripts/core/upgrade_config.gd`)
- Main scene and snapshots (`scripts/world/main.gd`, `scripts/core/run_snapshot.gd`)
- Placeholder art (`assets/placeholder/button_utility_lunge_placeholder.svg`)

## Tests run
- `godot_console --headless --path . --import` + `Select-String` script error scan (clean)
- `tests/combat/test_lunge.gd`, `tests/core/test_skill_tree.gd`, `tests/ui/test_skill_tree_view.gd`, `tests/core/test_run_snapshot.gd`
- Full GUT suite (`addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`): 838/838 passing

## Risks and follow-ups
- Placed Lunge in Blade tier 3 at base cost 12 (matching Freeze and Charged Shot); cost and cooldown can be tuned during balance passes.
- Uses placeholder SVG art and existing dash/melee visual and sound cues.
- If a player buys both Freeze and Lunge in one run, whichever was purchased more recently is equipped (with no manual toggle between owned utilities yet).
