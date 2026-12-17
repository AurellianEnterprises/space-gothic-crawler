# #198 Skill tree shuffle each run

## What changed
- New `SkillLayout` (`scripts/core/skill_layout.gd`) holds the current run's tree layout.
  At run start, Main shuffles picks between slots of the same branch and tier with the
  `&"skill_shuffle"` RNG stream.
- Prerequisites belong to slots (owner decision on #198, option A). A pick needs whichever
  picks sit in the slots above its own slot, so every prerequisite stays one tier above.
- `SkillTree`, `UpgradeTable.rows()` and `SkillTreeView` read positions and prerequisites
  from `SkillLayout`, so the pause-menu tree and the upgrade table always agree.
- `RunSnapshot` saves the layout as `skill_layout` and validates it on load. Saves that
  have no `skill_layout` load with the default layout.

## Why
The design doc's skill tree shuffle: runs should feel less samey.

## Affected systems
Skill tree rules, upgrade table, skill tree view, run snapshot, Main run start and resume.

## Tests
- New `tests/core/test_skill_layout.gd`: same seed gives the same layout and different
  seeds give different ones; no swap crosses a tier or branch; every pick stays reachable
  and each prerequisite sits one tier above; prerequisites follow slots; Main, the tree view
  and the upgrade table share one layout; the snapshot round-trips the layout; old saves
  load the default layout; invalid layouts are rejected.
- `test_run_snapshot.gd`: `skill_layout` is optional, and bad layouts are rejected.
- `test_skill_tree.gd`, `test_upgrade_rules.gd` and `test_upgrade_table_scene.gd` pin the
  default layout because they test the default prerequisites.

## Risks / follow-ups
- The layout is static (global) state, like `UpgradeConfig.definitions`. Tests that rely on
  the default layout must call `SkillLayout.reset()`.
- Challenge runs replay the same seed, so they get the same shuffle.
