# Skill tree screen (#59)

## What changed
- Added reusable `SkillTreeView` (`scripts/ui/skill_tree_view.gd`) drawing all implemented picks across the three branches (Blade, Gun, Spirit) using `tree_position`, with icons, level pips, prices (in table mode), and prerequisite connector lines.
- Distinguished owned (bright, full pip row when maxed), reachable (highlighted, tappable when interactive), pending (in-basket green highlight and pips), and locked (dimmed node and dimmed prerequisite edge) states, while omitting unimplemented picks.
- Supported read-only reuse without an `UpgradeTable` via `show_owned()`, `show_upgrades()`, and `read_only`.
- Added a tree/list toggle button to `UpgradeScreen` (`scripts/ui/upgrade_screen.gd`) using placeholder icons (`button_tree_placeholder.svg`, `button_list_placeholder.svg`) so players can switch between the default reachable list and the full tree while preserving the shared basket, footer totals, Confirm, and Close controls.
- Exposed `owned_levels()`, `basket()`, and `cost_of_next()` snapshots on `UpgradeTable` (`scripts/core/upgrade_table.gd`).
- Added unit and scene tests in `tests/ui/test_skill_tree_view.gd` and updated `docs/ARCHITECTURE.md`.

## Why
Players need to inspect the full branching skill tree alongside the reachable upgrade list at the upgrade table, and a reusable read-only tree view is required for a future pause menu.

## Affected systems
- `scripts/ui/skill_tree_view.gd`
- `scripts/ui/upgrade_screen.gd`
- `scripts/core/upgrade_table.gd`
- `scripts/world/world_config.gd`
- `assets/placeholder/button_tree_placeholder.svg`, `assets/placeholder/button_list_placeholder.svg`
- `tests/ui/test_skill_tree_view.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- Verified headless only; placeholder icons, line alignment, and touch feel should be checked visually on a portrait device.
- Pause menu integration, respec, per-run tree shuffle, and persistent discovery remain out of scope for future issues.
