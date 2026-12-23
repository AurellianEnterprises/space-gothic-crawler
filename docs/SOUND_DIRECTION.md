# Sound Direction

Living reference for audio cues in Space Gothic Crawler. The approved design is in
`docs/design/GAME_DESIGN.md` ("Audio" and "Sound Direction Document").

## Core accessibility rule

**Every gameplay-critical audio cue must have a visual equivalent already in the game.**
The game must remain fully playable muted. Sound reinforces state changes; it is never
the sole channel for tactical information.

## Current status (Sound v1)

Sound starts enabled at 70% volume (`SoundConfig.DEFAULT_VOLUME = 0.7`) and plays short,
deterministic synthesized placeholder bleeps (`AudioStreamWAV`) via `SoundService`
(`scripts/audio/sound_service.gd`) and `SoundConfig` (`scripts/audio/sound_config.gd`).
Final sound design and recorded audio assets can replace any entry in `SoundConfig`
without changing gameplay hooks.

## Implemented cues (v1)

| Id | Event | Placeholder tone | Visual twin already in the game |
|---|---|---|---|
| `melee` | Knight swings melee | Short descending triangle chirp | `AttackEffects.show_melee` arc flash |
| `shot` | Knight fires ranged shot | Crisp descending square pew | `AttackEffects.show_ranged` shot line + `NoiseBubble` |
| `shove` | Knight shoves an enemy | Low descending triangle thud | `AttackEffects.show_shove` blue two-cell flash + enemy displacement |
| `player_hit` | Knight loses health | Low descending square buzz | `KnightView.flash_hit` red flash + `HeartsHud` update |
| `enemy_hit` | Enemy takes damage | Quick descending triangle tick | Enemy view `flash_hit` (and death removal if lethal) |
| `enemy_death` | Enemy HP reaches 0 | Two-step falling square pop | Enemy sprite removed from `World/Enemies` + `CurrencyCounter` update |
| `warning` | Enemy starts a telegraphed warning | Rising sine alert ping | `TelegraphView` red danger tiles (and `RushView` crouch) |
| `sanctify` | Knight plants cross at altar | Ascending sine triad chime | `AltarView` sanctified sprite + `DustEffect` puffs + `HeartsHud` heal |
| `upgrade_bought` | Confirmed upgrade purchase | Rising two-note triangle chime | `UpgradeTableView` used state + `CurrencyCounter` decrement + modal close |
| `elevator` | Knight descends to next floor | Warm rising two-note hum | `FloorView` new sector palette + `FloorCounter` & `SectorIcon` update |
| `boss_defeated` | Final boss on floor 10 dies | Four-note ascending fanfare | Boss sprite removed + floor 10 beacon brightens to lit |
| `victory` | Floor 10 beacon lit | Bright four-note major arpeggio | `EndingScreen` emblem and 10 sanctification pips |
| `game_over` | Knight dies | Descending four-note minor cadence | `GameOverScreen` overlay + empty `HeartsHud` |
| `enemy_wake` | Enemy wakes or is alerted by an ally (at most once per turn) | Short rising triangle chirp | `WakeMarker` bone `!` above the waking enemy |
| `acid_place` | Carrier or grenade places or refreshes pools, once per event | Bouncing triangle splat | Acid pool tiles in `HazardView` |
| `acid_expire` | One or more pools expire on a turn | Short descending fizz | Pool tiles disappear |
| `sawblade_move` | Sawblade steps at turn end | Three short square sweeps | Blade moves along its rails and the amber warning advances |
| `boss_door_seal` | Boss room doors seal together | Two-part low slam | Sealed-door overlays in `FloorView` |
| `hazard_warn` | Cycling floor hazard enters WARN phase (at most once per turn) | Two-step rising sine hum | `HazardView` warning plate art |
| `hazard_on` | Cycling floor hazard enters ON phase (at most once per turn) | Two-step descending square crackle | `HazardView` active live plate art |
| `charge_release` | Knight releases a Charged Shot | Heavy two-step descending square blast | `AttackEffects.show_ranged` full-line flash + `NoiseBubble` + heavy haptic pulse |

## Web autoplay handling

Browsers suspend Web Audio until the first user gesture. On Web builds
(`OS.has_feature("web")`), `SoundService` suppresses playback without error until the
first touch, mouse press, or key press arrives in `_input`, and `Main` plays no sounds on
scene start or snapshot restore.

## Placeholder music layers

`MusicPlayer` (`scripts/audio/music_player.gd`) plays four synthesized four-second loops
in phase and fades each layer's gain over one second when the mix changes. `Main._refresh_music`
picks the mix each turn.

| Layer | When it plays | Gain | Visual twin already in the game |
|---|---|---|---|
| `DRONE` | Always while music is on | 0.18 | n/a (ambience) |
| `PERCUSSION` | Any living enemy is awake | 0.22 | Awake enemy sprites and telegraphs |
| `CHOIR` | Knight is in a living Warden's or the Final Boss's room; swells to 0.32 for 1.4 s on sanctify | 0.14 | Guarded room / boss on screen; altar sanctified sprite |
| `CORRUPTION` | Scales with streak difficulty: silent at 0, rising evenly to the cap at 7 | 0 to `CORRUPTION_MAX_GAIN` (0.12) | `CorruptionView` station corruption overlay |

The corruption layer is a detuned, soft-clipped low pair beating against the drone. Its cap
stays below every sound-effect peak and below the choir bed, so it never masks gameplay cues.

## Planned (not yet in v1)

- Music philosophy and ambient space-gothic drone/layers (minimal, tension-supporting, never drowning cues)
- Corruption / sanctification ambient contrast and boss phase audio
- Settings toggle in the pause menu (tracked separately)
- Final authored SFX replacing placeholder tones in `SoundConfig`
