# Elite ranks: rank value, color and crest, saved (#251)

## What changed
- `Elite` has a `rank` from 1 to `Elite.MAX_RANK` (3). It defaults to 1 and is clamped. `Elite.RANK_COLORS` holds Rank teal, Rank violet and Rank pink from `docs/ART_DIRECTION.md`.
- The elite save row has a new optional `rank` field. It is written only for rank 2 or higher, so rank 1 rows stay byte-for-byte the same as older saves. `RunSnapshot` accepts a missing `rank` (older saves load as rank 1) and rejects anything that isn't an integer from 1 to 3.
- `DemonView` shows rank. Rank 1 keeps today's untinted elite art. Ranks 2 and 3 tint the body with `self_modulate` and show one or two crest marks (`assets/placeholder/elite_crest_placeholder.svg`) on the elite's back. The hit flash still uses `modulate`, so it never clears the rank tint.
- Tests are in `tests/enemies/test_elite_rank.gd`.

## Why
This is the first step toward ranked counterparts ("enemy color = counterpart rank"). It adds only the data and the look. Spawning higher ranks comes later.

## Affected systems
Elite enemy, enemy view, run snapshot validation.

## Tests run
- `godot_console --headless --path . --import`, then the import.log script-error scan (clean).
- Full GUT suite (`-gdir=res://tests -ginclude_subdirs`).

## Risks / follow-ups
- Rank 1 keeps the current violet-ish elite art instead of a teal tint, because the issue says rank 1 must look as it does today. Ranks 2 and 3 multiply their color over that art, so the hue is approximate. The crest count is the clearer signal until final art exists.
- No elite spawns above rank 1 yet. That is a later issue.
