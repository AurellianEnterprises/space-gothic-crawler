# Music reacts to streak-difficulty corruption (#249)

## What changed
- `MusicPlayer` has a fourth layer, `Layer.CORRUPTION`. It is a detuned, soft-clipped placeholder loop, synthesized the same way as the other loops. All of its partials complete whole cycles in four seconds, so the loop is seamless.
- `MusicPlayer.update_layers(combat, choir, difficulty := 0)` takes the streak difficulty. `MusicPlayer.corruption_gain(difficulty)` returns 0 at difficulty 0 and rises linearly to `CORRUPTION_MAX_GAIN` (0.12) at difficulty 7. Inputs outside 0–7 are clamped.
- `Main._refresh_music` passes `streak_difficulty` to the music player.
- `docs/SOUND_DIRECTION.md` has a new "Placeholder music layers" section describing all four layers.

## Why
The design doc ("Music") says dynamic music should react to the corruption level. The corruption visuals already scale with streak difficulty, so this layer is their audio twin.

## Affected systems
- `scripts/audio/music_player.gd`
- `scripts/world/main.gd` (`_refresh_music`)

## Tests run
- `godot_console --headless --path . --import`: the import log has no script errors.
- Full GUT suite (`-gdir=res://tests -ginclude_subdirs`). New tests in `tests/world/test_sound_scene.gd`:
  - the gain curve is silent at 0, rises at every level, is capped at 7, clamps out-of-range input, and stays below every sound-effect peak and the choir bed;
  - a max-difficulty run targets the capped gain, combat still mixes on top of it, and turning music off silences the layer.

## Risks / follow-ups
- The 0.12 cap was chosen by reasoning about the numbers, not by ear. Final mixing may need to adjust it.
