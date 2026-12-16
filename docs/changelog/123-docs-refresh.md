# Docs refresh after doors and save changes (#123)

## What changed
- `docs/PROJECT_STATE.md` now describes `main` at `6594769`: door toggling, closed doors at
  generation, enemy door breaking, generated electric strips, the restart popup, and loading
  a slot keeping the save (with slot deletion). Removed the stale claims that doors start open
  and can't be toggled, that generated floors place no electric plates, and that resuming
  consumes the save. Partially implemented, Known issues and Next recommended task were
  rewritten to match the current queue.
- `docs/ROADMAP.md` lists every open `agent-ready` issue (#124–#134) and no merged work.
  The Later items that are now queued issues (streak, discovery, challenge runs, share cards,
  elites, more hazards) moved to Next.

## Why
Both files still described `main` at `493ebfa`, before #92, #93, #95, #115 and #116 merged.

## Affected systems
Docs only.

## Tests run
Docs-only change. Ran the headless import and GUT suite to confirm nothing else changed
(results in the PR).

## Risks / follow-ups
- #107 (web suspend review finding) is still open even though the #66 changelog records the
  Chrome retest passing at `e1aa800`. The owner may want to close it.
