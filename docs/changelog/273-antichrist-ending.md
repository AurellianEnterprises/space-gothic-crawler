# #273 Antichrist ending, part 2: false all-clear and biomechanical hellscape

## What changed
- Extended `EndingRules.kind_for(sanctified_count, offer_accepted = false)` in `scripts/core/ending_rules.gd` so lighting the beacon after accepting the floor-10 boss offer resolves to `EndingRules.Kind.ANTICHRIST`.
- Updated `scripts/world/main.gd` (`_try_light_beacon` and snapshot restore) to resolve the Antichrist ending when `offer_accepted` is true, and to apply `save_slots.record_loss(active_slot)` (consuming a stored Shepherd shield or resetting the win streak to 0; leaving challenge and tuned runs unchanged).
- Added placeholder 3-frame station transformation strip `assets/placeholder/ending_antichrist_placeholder.svg` (registered in `scripts/world/world_config.gd`) and updated `scripts/ui/ending_screen.gd` to show a wordless false all-clear frame before transitioning into the biomechanical hellscape station and crimson backdrop.
- Updated `scripts/ui/share_card.gd` with an Antichrist palette, horned biomechanical frame and emblem, `ANTICHRIST` outcome label, and `antichrist` filename slug.
- Added scene, streak, and share-card tests in `tests/world/test_antichrist_ending.gd`.

## Why
Completes the Antichrist ending sequence, streak consequence, and debrief share card following part 1 (#255).

## Affected systems
- `scripts/core/ending_rules.gd`
- `scripts/world/world_config.gd`
- `scripts/world/main.gd`
- `scripts/ui/ending_screen.gd`
- `scripts/ui/share_card.gd`
- `assets/placeholder/ending_antichrist_placeholder.svg`
- `tests/world/test_antichrist_ending.gd`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` (no output)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` (821/821 passing)

## Risks
- Visuals use placeholder SVG art (`ending_antichrist_placeholder.svg`) and share-card pixel patterns; final-candidate art remains future work.

## Follow-ups
- None.
