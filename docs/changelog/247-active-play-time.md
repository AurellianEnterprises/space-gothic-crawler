# Active play time in saves and share card (#247)

## What changed
- Added `play_time_seconds` tracking to `Main` (`scripts/world/main.gd`), incrementing in `_process` only while a floor is actively being played (paused menu, app pause/background, app/window focus loss, upgrade screen, elevator confirmation popup, death/game over and victory/ending screens all pause the clock).
- Persisted `play_time_seconds` as an optional non-negative finite number in `RunSnapshot` (`scripts/core/run_snapshot.gd`), defaulting to `0.0` for older saves, carrying across elevators and resetting on new runs or restarts (including challenge runs).
- Added `play_time_seconds`, `ShareCard.format_play_time` (`M:SS` under one hour, `H:MM:SS` from one hour on), `describe_fields["play_time"]` and a sixth `TIME` row on the share card ledger plate (`scripts/ui/share_card.gd`) without overlapping the footer or corruption reservoir.
- Added unit and scene tests in `tests/ui/test_share_card.gd` and validation coverage in `tests/core/test_run_snapshot.gd`.

## Why
The design doc ("Challenge Run Statistics") specifies recording active in-game completion time rather than real-world elapsed time across suspended sessions, preserving it across saves and displaying it on the mission debrief share card.

## Affected systems
- Main scene run lifecycle and notifications (`scripts/world/main.gd`)
- Run snapshot capture, validation and restore (`scripts/core/run_snapshot.gd`)
- Debrief share card rendering (`scripts/ui/share_card.gd`)

## Tests run
- `godot_console --headless --path . --import` (0 script/parse errors)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- None.
