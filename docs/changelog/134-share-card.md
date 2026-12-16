# Share card: mission debrief image after a run (#134)

## What changed
- Added a pure CPU mission-debrief PNG renderer and exporter (`scripts/ui/share_card.gd`, `ShareCard`) that produces a `720x960` space-gothic debrief image containing seed, streak difficulty (`0..7`), enemies killed, floors sanctified (with 10 floor pips), damage taken, and outcome (`CALL OF AID`, `SHEPHERD`, or `DEATH`), with distinct framing per outcome, a carved `0..7` scale, and rising biomechanical corruption scaled by difficulty.
- Added a wordless share button (`assets/placeholder/button_share_placeholder.svg`) alongside restart on both `EndingScreen` and `GameOverScreen`.
- Added `damage_taken` (half-hearts lost) and `enemies_killed` (defeated enemies, excluding sanctification dusting) counters to `Main` and persisted them in `RunSnapshot` (optional on restore so older saves stay compatible).
- Wired Web PNG downloads through `JavaScriptBridge.download_buffer(..., "image/png")` with a local `user://share_cards/` fallback on desktop.
- Updated `docs/ARCHITECTURE.md` and added `tests/ui/test_share_card.gd`.

## Why
Players need a shareable in-universe mission debrief image after completing or dying in a run, with web PNG download and no native share sheet or account backend.

## Affected systems
- `scripts/ui/share_card.gd`
- `scripts/ui/ending_screen.gd`, `scripts/ui/game_over_screen.gd`
- `scripts/world/main.gd`, `scripts/world/world_config.gd`
- `scripts/core/run_snapshot.gd`
- `assets/placeholder/button_share_placeholder.svg`
- `tests/ui/test_share_card.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import` (exit 0, no script or parse errors in `import.log`)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (527/527 passing across 69 scripts, exit 0)

## Risks / follow-ups
- Active play time is omitted in this first version per owner decision.
- Web download uses Godot's `JavaScriptBridge.download_buffer`, which cannot be exercised directly in headless Windows tests; verify browser download on a real Web export.
- Placeholder space-gothic framing and pixel-font debrief layout can be refined during the later art pass.
