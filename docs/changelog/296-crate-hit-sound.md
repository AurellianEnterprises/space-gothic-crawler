# 296 — Distinct placeholder sound for non-breaking crate hits

## What changed
- `scripts/audio/sound_config.gd`: new placeholder cue `crate_hit`, a short low
  triangle-wave knock (210 → 120 Hz, 0.06 s). It is lower and duller than
  `enemy_hit` and a single segment, unlike the three-step `crate_break`.
- `scripts/world/main.gd`: `_on_crate_hit` plays `crate_hit` instead of
  `enemy_hit` for non-breaking hits. The `remaining_half_points > 0` and
  `_restoring` checks are unchanged, so a breaking hit plays only `crate_break`
  and restoring a save is silent.

## Why
A hit crate sounded the same as a hit enemy (noted in the #270 changelog).

## Affected systems
Audio (sound table) and the crate feedback in `Main`. Every crate hit goes
through `GridMapData.damage_crate` → `crate_hit`, so knight melee, shots and
Charged Shots, enemy telegraphs and shots, grenades and chase bashing all use
the new cue. The visual crack feedback is unchanged.

## Tests run
- Headless import: no `SCRIPT ERROR|Parse Error|Failed to load script`.
- Full GUT suite: 915/915 passing.
- Updated: `tests/audio/test_sound_service.gd` (`EXPECTED_IDS`; the PCM
  distinctness check covers the new cue), `tests/world/test_crate_feedback_scene.gd`
  (knight melee hit plays `crate_hit` and not `enemy_hit`, breaking hit plays no
  `crate_hit`, restore plays no crate sound), `tests/world/test_enemy_crate_damage.gd`
  (enemy shot hits and grenade splash play `crate_hit`, breaking shot plays only `crate_break`).
- Added: `tests/enemies/test_crate_chase_bashing.gd`
  `test_non_breaking_bash_plays_crate_hit_not_enemy_hit`.

## Risks / follow-ups
- The tone is a placeholder, like every other synthesized cue.
