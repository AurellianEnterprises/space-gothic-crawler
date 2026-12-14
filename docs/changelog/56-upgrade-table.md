# Upgrade table in the world and confirm screen (#56)

## What changed & why
Placed each floor's upgrade table at the center of `FloorData.upgrade_table_room` and wired the Warden unlock, wait/interact flow and modal confirm screen so players can spend kill currency in a run without UI code reading `UpgradeConfig` directly.

- **World table (`UpgradeTableView`, `WorldConfig`, `assets/placeholder/upgrade_table*_placeholder.svg`):** draws the table in locked (dim), open (bright) and used (grey) 24x24 placeholder states at `upgrade_table_room.get_center()`.
- **Core helpers (`UpgradeDef`, `UpgradeConfig`, `RunUpgrades`, `UpgradeTable`):** added placeholder `icon_path` on `UpgradeDef`, `has_requirements()` / `buyable_defs()` on `RunUpgrades`, and `can_open()` / `pending_count()` / `rows()` on `UpgradeTable` so the UI asks the table for buyable rows instead of reading `UpgradeConfig`.
- **Modal buy screen (`UpgradeScreen`, `assets/placeholder/button_*_placeholder.svg`, `upgrade_*_placeholder.svg`):** portrait full-rect `ColorRect` with `MOUSE_FILTER_STOP`, icon + level pips + next-purchase price + `+`/`-` touch buttons (`>= InputConfig.BUTTON_SIZE`), currency/basket total footer, Confirm (disabled when empty or unaffordable) and Close (cancels pending basket).
- **Main scene wiring (`scenes/main.tscn`, `scripts/world/main.gd`):** creates one `UpgradeTable` per floor (unlocking when the floor's Warden dies or immediately if a floor has no Warden), keeps sanctification independent of the table, tries altar planting before table opening on wait/interact as a free `INTERACT` action, disables `PlayerInput` while `UpgradeScreen` is open, and re-enables it on Close or Confirm.
- **Docs:** updated `docs/ARCHITECTURE.md` with `UpgradeTableView`, `UpgradeScreen` and the interaction lifecycle.

## Affected systems
- Core upgrades (`scripts/core/upgrade_def.gd`, `upgrade_config.gd`, `run_upgrades.gd`, `upgrade_table.gd`).
- World and scene (`scenes/main.tscn`, `scripts/world/main.gd`, `world_config.gd`, `upgrade_table_view.gd`).
- UI (`scripts/ui/upgrade_screen.gd`).
- Placeholder art (`assets/placeholder/upgrade_*`, `button_plus/minus/confirm/close_placeholder.svg`).

## Tests run
- `godot_console --headless --path . --import` + script error scan: no errors.
- Full GUT suite (`addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`): 235/235 passed (including 6 new scene tests in `tests/world/test_upgrade_table_scene.gd` and 1 new core test in `tests/core/test_upgrade_rules.gd`).

## Risks & follow-ups
- Tested headlessly in a 1080x1920 `SubViewport`; touch feel and visual contrast on a physical phone should be checked during device playtesting.
- Future skill tree work (#57–#59) can replace the upgrade list behind `RunUpgrades.buyable_defs()` / `UpgradeTable.rows()` without changing `UpgradeScreen`'s data boundary.
