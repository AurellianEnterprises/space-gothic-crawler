# Switch-activated machinery hazards with a console (#260)

## What changed
- New `SwitchHazard` (`scripts/hazards/switch_hazard.gd`): a strip that stays dormant (never ON) until its console is used, then starts at WARN and cycles OFF, WARN, ON for the rest of the floor.
- `HazardPlacer.place_switch` places at most one per floor from floor 4 (`HazardConfig.SWITCH_MIN_FLOOR`) on a new `switch_hazards` RNG stream. It avoids the start cell, the elevator and its neighbours, the altar, table, beacon and currency rooms, chests and other hazards. It runs after chests, potions and the diagonal shooter so their layouts don't change.
- `Main`: standing on or facing the console and pressing wait/interact switches it on as a free action with door-toggle noise; `can_interact` lights the interact highlight.
- `HazardView` draws dormant, off, warn and on plates plus a console that dims once used (placeholder SVGs under `assets/placeholder/`).
- `RunSnapshot`: optional `switch_hazard: {active, tick}` field. Older saves without it restore with no switch hazard. Dormant saves must have tick 0.

## Why
The design doc ("Environmental Hazards") allows player-activated hazards that then repeat on their own and never give permanent protection.

## Affected systems
Hazards, hazard placement, interact handling in `main.gd`, hazard view, run snapshot, seed fingerprints (floors 4+).

## Tests run
- Import + script error scan: clean.
- `tests/hazards/test_switch_hazard.gd`: 7/7 pass (dormant never ON, activation and cycle, damage to knight and enemies, restore, deterministic placement with path check, console interact plus snapshot round-trip and legacy save).
- `tests/gen/seed_fingerprints.json` was refreshed on purpose by the owner. A word-level `git diff` of that commit shows only 42 added `SwitchHazard[...]` tokens and nothing removed or changed.
- Full suite after merging `main` (crates, Lunge and others): 96 scripts, 845/845 pass.

## Risks / follow-ups
- Floors 4+ change only by the added switch entry, because the switch is placed last on its own RNG stream.
