# Placeholder sounds for potion, doors, grenades, chests and hazards (#201)

## What changed
- Added 8 distinct synthesized placeholder `AudioStreamWAV` definitions to `SoundConfig` (`scripts/audio/sound_config.gd`): `potion`, `door_open`, `door_close`, `door_break`, `grenade_blast`, `chest_open`, `hazard_hit`, and `aim_toggle`.
- Added `ranged_aiming_toggled` and a `silent` parameter on `PlayerInput.set_ranged_aiming` (`scripts/input/player_input.gd`) so explicit aim-mode toggles play `aim_toggle` without firing a spurious cue when shooting, canceling via another action, dying, winning, or restoring a run.
- Wired all 8 sound cues in `Main` (`scripts/world/main.gd`):
  - `potion` on drinking a healing potion (visual twin: heart refill and potion button hiding)
  - `door_open` / `door_close` on toggling a door (visual twin: door tile change and noise bubble)
  - `door_break` when an enemy breaks a closed door, suppressed during snapshot restore (visual twin: broken door tile and noise bubble)
  - `grenade_blast` when a grenadier's grenade lands (visual twin: `AttackEffects.show_grenade` blast and acid tiles)
  - `chest_open` when opening a treasure chest (visual twin: opened chest sprite and currency counter increment)
  - `hazard_hit` when an active hazard damages the knight instead of generic `player_hit` (visual twin: active hazard tile, knight hit flash, and hearts HUD)
  - `aim_toggle` when toggling ranged aim mode on or off (visual twin: ranged button tint and aim-cone tile highlights)
- Updated `tests/audio/test_sound_service.gd` to assert all 21 sound IDs exist and generate distinct PCM waveforms, and added scene tests in `tests/world/test_sound_scene.gd` verifying every new event plays once and stays silent when muted.

## Why
Newer mechanics added after Sound v1 (potions, doors, grenades, chests, hazards, and ranged aim mode) had visual feedback without audio counterparts, making audio less readable than visuals.

## Affected systems
- Audio (`SoundConfig`)
- Input (`PlayerInput`)
- Main scene hooks (`Main`)
- Audio and scene tests (`test_sound_service.gd`, `test_sound_scene.gd`)

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log`
- `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`

## Risks / follow-ups
- All 8 new cues are synthesized placeholders not auditioned on hardware; final sound design can replace any entry in `SoundConfig._DEFINITIONS`.
- `hazard_hit` plays for hazard damage to the knight; hazard damage to enemies continues to use `enemy_hit` / `enemy_death`.
