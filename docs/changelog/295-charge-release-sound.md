# 295 — Charged Shot release sound

## What changed
- Added `&"charge_release"` to `SoundConfig.IDS` and `_DEFINITIONS`
  (`scripts/audio/sound_config.gd`) as a heavier two-step descending square
  discharge clearly distinct from `&"shot"`.
- Connected `PlayerAttacks.charged_shot_released` to `Main._on_charged_shot_released`
  (`scripts/world/main.gd`) so releasing a Charged Shot still pulses haptics and
  draws the existing ranged shot visual, while playing `&"charge_release"` instead
  of `&"shot"`. Starting a charge plays nothing; normal and aimed shots still play
  `&"shot"`.
- Updated `docs/SOUND_DIRECTION.md` to list `charge_release` as implemented.
- Updated `tests/audio/test_sound_service.gd` and added a scene test in
  `tests/world/test_sound_scene.gd` covering charge start silence, release cue,
  normal/aimed shot cues, mute toggle and web gesture gate.

## Why
The approved audio design calls for a distinct, heavier release sound when
firing a Charged Shot instead of reusing the standard shot cue.

## Affected systems
- `scripts/audio/sound_config.gd`
- `scripts/world/main.gd`
- `docs/SOUND_DIRECTION.md`
- `tests/audio/test_sound_service.gd`, `tests/world/test_sound_scene.gd`

## Tests run
- Headless project import and script error check (`import.log`).
- Full GUT test suite (`tests/`).

## Risks / follow-ups
- Headless tests verify synthesized WAV data and `SoundService` playback history;
  subjective audio mix balance is still worth a quick live ear check.
