# #96 Settings in the pause menu: sound, vibration and screen shake toggles

## What changed and why
- **Persistent player preferences (`scripts/core/settings.gd`):** Added `Settings` (`sound_on`, `vibration_on`, `shake_on`, all defaulting to `true`) backed by `ConfigFile` at `user://settings.cfg` (separate from `SaveSlots` run saves). `load()` resets to defaults and never crashes on missing, unreadable, malformed, or wrong-typed files; `save()` creates missing parent directories as needed; `apply_to()` updates `SoundService.muted`, `Haptics.enabled`, and `ScreenShake.reduce_motion` immediately.
- **Pause menu icon toggles (`scripts/ui/pause_menu.gd`, `scripts/world/world_config.gd`, `assets/placeholder/button_*_placeholder.svg`):** Added a centered `SettingsRow` (`HBoxContainer`) inside the pause menu with three full-size (`InputConfig.BUTTON_SIZE`) icon toggles (`SoundToggle`, `VibrationToggle`, `ShakeToggle` — speaker, phone-buzz, wobble) and six crisp 24x24 placeholder SVGs with clear active brass vs dimmed struck-through off states.
- **Live wiring in Main (`scripts/world/main.gd`):** Added `Main.settings` and overridable `Main.settings_path` (for isolated tests). `Main._ready()` loads and applies settings on startup and syncs the pause menu icons; toggling any button applies immediately (muting/stopping sound, disabling haptics, stopping/blocking camera shake) and saves to disk.
- **Tests and docs:** Added `tests/core/test_settings.gd` (5 unit tests covering defaults, missing files, round-trip persistence, corrupt/wrong-type/partial/directory fallback, and immediate system application), extended `tests/ui/test_pause_menu.gd` (3 scene tests covering touch target sizes, on/off icons, immediate effect, persistence across fresh `Main` launches, and broken-file startup fallback, using isolated temp paths), and updated `docs/ARCHITECTURE.md`.

## Affected systems
- `scripts/core/settings.gd`
- `scripts/ui/pause_menu.gd`
- `scripts/world/main.gd`, `scripts/world/world_config.gd`
- `assets/placeholder/button_{sound,vibration,shake}_{on,off}_placeholder.svg` (plus `.import`)
- `tests/core/test_settings.gd`, `tests/ui/test_pause_menu.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` -> exit 0
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'` -> no matches
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` -> 445/445 passed (17,478 asserts), exit 0

## Risks and follow-ups
- Placeholder toggle icons have not been visually inspected on a physical phone.
- Volume sliders, music, and key rebinding are intentionally out of scope.
