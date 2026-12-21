# Placeholder sounds for enemy wake and hazard phase changes (#248)

## What changed
- Added `&"enemy_wake"`, `&"hazard_warn"`, and `&"hazard_on"` placeholder synthesized cues to `SoundConfig` (`scripts/audio/sound_config.gd`).
- Added `HazardField.phase_entered(phase)` (`scripts/hazards/hazard_field.gd`), emitted at most once per phase (`WARN`, `ON`) per `advance()` when any cycling floor hazard transitions into that phase (non-cycling `SpikeTrap` and `AcidPool` do not emit phase transitions).
- Wired `Main` (`scripts/world/main.gd`) to play `&"enemy_wake"` at most once per turn when any registered enemy emits `woke_up` (including aggro spread) and `&"hazard_warn"` / `&"hazard_on"` on `hazard_field.phase_entered`, suppressing all three while restoring a snapshot.
- Updated `docs/SOUND_DIRECTION.md` to list the new implemented cues and their existing visual twins (`WakeMarker` and `HazardView`) and removed them from Planned.
- Added unit and scene tests in `tests/audio/test_sound_service.gd` and `tests/world/test_sound_scene.gd`.

## Why
Enemy wake and cycling hazard phase changes previously had only visual cues (`WakeMarker` and `HazardView`). Adding matching placeholder audio cues reinforces tactical awareness while preserving muted playability via existing visual twins.

## Affected systems
- Sound config (`scripts/audio/sound_config.gd`)
- Hazard field phase advance (`scripts/hazards/hazard_field.gd`)
- Main scene audio hooks (`scripts/world/main.gd`)
- Sound direction documentation (`docs/SOUND_DIRECTION.md`)

## Tests run
- `godot_console --headless --path . --import` (0 script/parse errors)
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- None.
