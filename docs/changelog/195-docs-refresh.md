# Docs refresh: roadmap and project state after the action-points batch (#195)

## What changed
- Updated `docs/ROADMAP.md` to snapshot `main` at `dab7bd2` (17 December 2026), removed shipped issues (#134, #147–#158, #170, #171, #173, #177–#179, #184–#187, #193), listed #195 under Now, and listed the unclaimed open `agent-ready` queue (#196–#209) under Next.
- Updated `docs/PROJECT_STATE.md` to snapshot `dab7bd2`, added all shipped features from #134, #148–#158, #170, #171, #173, #177–#179, #184–#187 and #193 under Works, pruned completed items from Partially implemented, removed closed issue #107 from Known issues, and refreshed Next recommended task.
- Audited `docs/ARCHITECTURE.md` against the action-points, Spirit upgrade, and ranged cone aiming code and fixed outdated lines in Turn System, Grid and Movement, Input, Combat (`try_melee`), Elevator travel, Action points snapshots, and Not built yet (challenge-mode isolation is already shipped).

## Why
`docs/ROADMAP.md` and `docs/PROJECT_STATE.md` were still pinned to `eb11ac5` from before #148–#193 merged, and several lines in `docs/ARCHITECTURE.md` had drifted from the action-points and aiming implementation.

## Affected systems
- Documentation only: `docs/ROADMAP.md`, `docs/PROJECT_STATE.md`, `docs/ARCHITECTURE.md`, `docs/changelog/195-docs-refresh.md`.

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` (exit 0)
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no matches)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (all tests passed, exit 0)

## Risks / follow-ups
- None; documentation-only refresh. Follow-up work is tracked in the open `agent-ready` issues (#196–#209).
