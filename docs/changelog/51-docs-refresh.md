# Refresh roadmap and project state (#51)

## What changed & why
Updated `docs/ROADMAP.md` and `docs/PROJECT_STATE.md` to reflect `main` at `b229ac8` after #30–#36 and #50 merged (art direction doc, reusable attack telegraphs, swarm units, ranged lane-warning units, kill currency and HUD counter, altar sanctification, caged tutorial demon, and demon determinism test) and after the owner's Dec 14 updates on #28, #44 and the new #53–#66 queue.

- `docs/ROADMAP.md`: removed merged #30–#36 (and #50) from Now/Next, listed the open `agent-ready` issues (#28, #53–#66) under Now and Next, kept the upcoming roadmap phase overview (upgrade table, minibosses, small skill tree, full ten-floor run with boss, ending and saves) and other design-doc phases under Later, cleared Deferred (per owner update: #28 is now `agent-ready` and #44 was closed as not planned), and updated the snapshot line to #51 / `b229ac8`.
- `docs/PROJECT_STATE.md`: added the merged #30–#36 features to Works, updated stale entries in Partially implemented and Known issues (altar interaction, telegraphs, sanctification, #28 decision), kept the utility-button and Android Chrome notes, and updated Next recommended task to #53 followed by #54–#56.

## Affected systems
- Documentation only (`docs/ROADMAP.md`, `docs/PROJECT_STATE.md`). No code, scenes, tests, or `docs/agents/` files changed.

## Tests run
- `godot_console --headless --path . --import` + script error scan: no errors.
- Full GUT suite (`addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`): 195/195 passed.

## Risks & follow-ups
- None. Both files will need another periodic refresh after the #53–#66 batch merges.
