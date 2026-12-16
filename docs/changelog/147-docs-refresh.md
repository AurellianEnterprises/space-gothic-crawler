# Docs refresh: roadmap and project state after the overnight batch (#147)

## What changed
- Updated `docs/PROJECT_STATE.md` to reflect `main` at `eb11ac5`, covering the merged overnight batch (#124–#133): closed-door noise reduction, ranged and elite noise investigation, elites on floors 4–10, cycling fire vents, per-slot win streaks, Shepherd streak shield, persistent upgrade discovery, capped streak difficulty enemy composition, bosses/Warden turning toward noise, and isolated challenge runs. Updated Partially implemented, Known issues, and Next recommended task to match `main` and the current open queue.
- Updated `docs/ROADMAP.md` to remove merged issues (#123–#133) and list every open `agent-ready` issue (#134 and #147 under Now; #148–#158 under Next), keeping Later, Deferred, and Release Blockers intact.

## Why
`docs/PROJECT_STATE.md` and `docs/ROADMAP.md` still described `main` at `6594769` and listed the merged overnight batch (#123–#133) as upcoming work.

## Affected systems
Docs only (`docs/PROJECT_STATE.md`, `docs/ROADMAP.md`).

## Tests run
Docs-only change. Ran headless Godot import, script-error scan (`import.log`), and the full GUT test suite to confirm no regressions.

## Risks / follow-ups
- #134 (share card) is still open with PR #146 under review, so it remains listed under Now in `docs/ROADMAP.md` and noted as unmerged in `docs/PROJECT_STATE.md`.
- #107 (web suspend review finding) remains open for the owner to close.
