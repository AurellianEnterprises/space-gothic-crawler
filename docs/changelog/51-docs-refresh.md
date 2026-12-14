# Refresh roadmap and project state (#51)

## What changed & why
Updated `docs/ROADMAP.md` and `docs/PROJECT_STATE.md` to reflect `main` at `2e5c55f` after #30–#36, #50, #28, #53, #54 and #55 merged (art direction doc, reusable attack telegraphs, swarm units, ranged lane-warning units, kill currency and HUD counter, altar sanctification, caged tutorial demon, demon determinism test, basic demon detour cap, shove utility slot, Warden miniboss and single-use upgrade rules) and after the owner's Dec 14 updates on #28, #44 and the new #53–#66 queue.

- `docs/ROADMAP.md`: removed merged #28, #30–#36, #50 and #53–#55 from Now/Next, listed the open `agent-ready` issues (#56–#66) under Now and Next, kept the upcoming roadmap phase overview (upgrades and the upgrade table, small skill tree, full ten-floor run with boss, ending and saves) and other design-doc phases under Later, cleared Deferred (per owner update: #28 merged after becoming `agent-ready` and #44 was closed as not planned), and updated the snapshot line to #51 / `2e5c55f`.
- `docs/PROJECT_STATE.md`: added the merged #30–#36, #28 and #53–#55 features to Works (including shove utility, basic demon detour cap, Warden miniboss and run upgrade rules), updated stale entries in Partially implemented and Known issues (altar interaction, telegraphs, sanctification, utility slot, Warden guard, upgrade rules, removed #28 known issue), kept the Android Chrome verification note, and updated Next recommended task to #56 followed by #57–#59.

## Affected systems
- Documentation only (`docs/ROADMAP.md`, `docs/PROJECT_STATE.md`). No code, scenes, tests, or `docs/agents/` files changed.

## Tests run
- `godot_console --headless --path . --import` + script error scan: no errors.
- Full GUT suite (`addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`): 228/228 passed.

## Risks & follow-ups
- None. Both files will need another periodic refresh after the #56–#66 batch merges.
