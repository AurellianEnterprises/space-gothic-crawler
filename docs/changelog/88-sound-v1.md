# #88 Sound v1: one sound service and placeholder sound effects

## What changed and why
- Added `SoundConfig` (`scripts/audio/sound_config.gd`) mapping all 13 v1 sound ids
  (`melee`, `shot`, `shove`, `player_hit`, `enemy_hit`, `enemy_death`, `warning`,
  `sanctify`, `upgrade_bought`, `elevator`, `boss_defeated`, `victory`, `game_over`)
  to cached, deterministic synthesized `AudioStreamWAV` placeholder tones so real audio
  files can later replace entries in one table.
- Added `SoundService` (`scripts/audio/sound_service.gd`) as a child node of `Main`
  (`scenes/main.tscn`) with a fixed pool of `AudioStreamPlayer`s, `muted` flag, linear
  `volume` (default `0.7`), `last_played` history for tests, no-op handling for unknown
  ids, and a Web first-gesture unlock gate (`require_gesture_unlock`, enabled on
  `OS.has_feature("web")`) that keeps audio silent before the first press gesture.
- Added three thin event signals (`PlayerHealth.damaged`, `RunUpgrades.purchased`,
  `TelegraphBoard.warning_added`) and connected all 13 cues in `scripts/world/main.gd`
  without changing gameplay rules; snapshot restoration suppresses `warning` playback.
- Added `docs/SOUND_DIRECTION.md` listing every v1 cue, its meaning, its visual twin, and
  planned future audio areas, and updated `docs/ARCHITECTURE.md`.
- Added unit and scene GUT tests in `tests/audio/test_sound_service.gd` and
  `tests/world/test_sound_scene.gd`.

## Affected systems
- `scripts/audio/sound_config.gd`, `scripts/audio/sound_service.gd`
- `scripts/core/player_health.gd`, `scripts/core/run_upgrades.gd`, `scripts/enemies/telegraph_board.gd`
- `scenes/main.tscn`, `scripts/world/main.gd`
- `tests/audio/test_sound_service.gd`, `tests/world/test_sound_scene.gd`
- `docs/SOUND_DIRECTION.md`, `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import` -> 0 script errors in `import.log`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` -> 377/377 passing (13774 asserts, exit 0)

## Web audio check
- Verified via GUT (`test_sound_service.gd::test_web_gesture_gate_blocks_before_first_tap_and_unlocks_on_press`,
  `test_sound_scene.gd::test_scene_start_plays_no_sounds_and_uses_default_volume`, and
  `test_sound_scene.gd::test_first_real_input_unlocks_web_audio_before_gameplay_action`):
  with `require_gesture_unlock = true` (automatic on `OS.has_feature("web")`), `play()`
  does not call `AudioStreamPlayer.play()` before the first touch/mouse/key press, scene
  startup plays no sounds, and the first press unlocks playback cleanly before gameplay
  actions run.
- Live browser verification on an exported Web build was **not** run locally because Web
  export templates and a browser are not installed in this headless agent environment.
  Marked `needs-human` on the PR so the owner can verify (no audio console errors before
  the first tap, and audio plays after the first tap) or waive this check.

## Risks and follow-ups
- Pending owner verification (`needs-human`): live browser console check on an exported Web
  build before the first tap and playback after the first tap.
- Pause-menu sound toggle (#96) can bind directly to `Main.sound.muted` (or persist it in
  a settings store).
- Placeholder tones are synthetic bleeps only; real SFX can replace entries in
  `SoundConfig` later.
