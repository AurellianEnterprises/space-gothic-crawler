# Seed regression test for all ten floors (#197)

## What changed
- Added `tests/gen/test_seed_regression.gd`. It builds floors 1–10 through the real `Main` scene for seeds 42, 1337 and 987654321 at streak difficulty 0 and 7, giving 60 floors. Each floor becomes a text fingerprint: grid size, start and exit, room rectangles, altar, upgrade-table and currency rooms, doors with their state, cover cells and kinds, hazards (type and cells), chests, potions, and every enemy's type and cell, including the demonstration demon.
- Added `tests/gen/seed_fingerprints.json` with the expected fingerprints from `main` at the time of this PR.
- A second test checks that the fingerprint really changes when one enemy, hazard, cover cell or room moves.
- The test file's header explains how to update the stored fingerprints on purpose: run with `SEED_FINGERPRINTS_UPDATE=1`, which rewrites the JSON and reports the test as pending.

## Why
Before this, no test covered a whole run's layout, so a new spawn stream or a change in placement order could silently change existing seeds. That would break mid-floor saves and challenge replays.

## Affected systems
- Tests only. No gameplay or generation code changed.

## Tests run
- `godot_console --headless --path . --import`: then checked import.log for script errors and found none.
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`: full suite, see the PR for the result.

## Risks / follow-ups
- Any future PR that changes generation on purpose must regenerate `seed_fingerprints.json`, and reviewers should check the JSON diff.
- The fingerprint uses enemy class names, so renaming an enemy class also needs the fingerprints regenerated.
