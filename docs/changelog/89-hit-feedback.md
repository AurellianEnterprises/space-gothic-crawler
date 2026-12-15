# #89 Hit feedback: screen shake and phone vibration

## What changed and why
Getting hit was easy to miss on a phone, because only the knight flashed.
- `FeedbackConfig` (`scripts/core/feedback_config.gd`): shake strengths and durations, pulse lengths,
  and the `reduce_motion` (false) and `haptics_enabled` (true) defaults the owner chose.
- `Haptics` (`scripts/core/haptics.gd`): `pulse(ms)` calls `Input.vibrate_handheld(ms)` and has an
  `enabled` flag, `last_pulse_ms` and `pulse_count`. It's a no-op on desktop. On web it only
  vibrates on Android Chrome.
- `ScreenShake` (`scripts/world/screen_shake.gd`) is now the script on `World/Knight/Camera`.
  `shake(strength, seconds)` plays a fixed, decaying two-sine wobble, with no randomness. It always
  ends at the exact resting offset and only processes while shaking. `reduce_motion` blocks it and
  also stops a shake that's already running.
- `Main.apply_hit_to_player`: a hit that costs health gives a small shake and a 40 ms pulse. A whole
  heart or more gives a bigger shake and an 80 ms pulse. A blocked (0-damage) hit does neither. A
  killing hit vibrates but doesn't shake over the game-over screen. The Warden's or the boss's death
  gives one strong shake (no vibration).
- Dying stops any shake already running (e.g. a non-lethal hit then a lethal one in the same turn),
  and starting or restarting a run stops it too, so the camera never wobbles behind game over or
  into a new run.

## Affected systems
- `scripts/core/feedback_config.gd`, `scripts/core/haptics.gd`, `scripts/world/screen_shake.gd`
- `scripts/world/main.gd`, `scenes/main.tscn`
- `tests/core/test_haptics.gd`, `tests/world/test_screen_shake.gd`, `tests/world/test_hit_feedback_scene.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import` → no `SCRIPT ERROR|Parse Error|Failed to load script`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` → 374/374 passing, 13654 asserts

## Risks and follow-ups
- The flags live on the objects (`Main.haptics.enabled`, the camera's `reduce_motion`), with defaults
  from `FeedbackConfig`. Nothing stores them yet. The settings issue (#96) should bind its toggles there.
- I haven't felt the vibration or seen the shake on a real phone. The strengths and lengths are first
  guesses for the owner to tune in `FeedbackConfig`.
- A killing hit still vibrates. I read "death doesn't shake" as applying to the shake only.
