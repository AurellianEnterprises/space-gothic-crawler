# #270 Destructible crates, part 2 of 4: knight attacks, feedback and drops

## What changed
- `scripts/combat/player_attacks.gd`: knight melee (including Wide Sweep side cells) damages every crate in its arc by `melee_damage() * 2` half-points. Normal and aimed shots damage the crate they stop on by `ranged_damage() * 2`; Piercing Shot stops at a crate and damages it once. A diagonal shot squeezed between two solid corners damages nothing. A Charged Shot stopped by a crate deals `CHARGED_SHOT_DAMAGE * 2`. Pillars are ignored (via `GridMapData.damage_crate`). Turn cost is unchanged. Shove and Dash don't touch crates.
- New `scripts/core/crate_drops.gd` (`CrateDrops.roll`): fixed per-crate drop from SHA-256 of `"run_seed:floor:x:y:crate"`, 50% nothing / 25% potion / 25% currency. Uses no RNG stream.
- `scripts/combat/reward_config.gd`: `CRATE_KILL_CURRENCY = 1` (placeholder), listed in `Tunables` under Rewards.
- `scripts/world/main.gd`: listens to `crate_hit` / `crate_broken`. A non-breaking hit redraws the crate and plays `enemy_hit`. A break swaps in the floor tile, adds a `DustEffect` debris puff, plays the new `crate_break` cue and applies the drop (potion on the cell, or `+1` currency with the skull popup). Nothing plays or drops while a save is being restored.
- `scripts/world/floor_view.gd`: damaged crates are tinted darker and get two dark jagged cracks; below half HP they get two more. New `crate_damage_stage(cell)` and `refresh_cover()`.
- `scripts/audio/sound_config.gd`: new placeholder cue `crate_break`.

## Why
Part 2 of the destructible crates feature (#261 split): the knight can break crates and players can see and hear it.

## Affected systems
Combat (player attacks), rewards, world view, audio.

## Tests run
- `godot_console --headless --path . --import` then searched `import.log` for `SCRIPT ERROR|Parse Error|Failed to load script`: no matches.
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`: 861/861 passing.
- New tests: `tests/combat/test_knight_crate_attacks.gd`, `tests/world/test_crate_feedback_scene.gd`. Updated `tests/audio/test_sound_service.gd` for the new sound id.

## Risks
- Drop odds, `CRATE_KILL_CURRENCY`, cracks, the reused dust puff and the `crate_break` tone are placeholders.
- A crate hit plays `enemy_hit` in addition to the `melee`/`shot` swing sound, so a hit crate sounds like a hit enemy.

## Follow-ups
- #271 (part 3): enemy telegraphs and grenades damaging crates.
- #272 (part 4): enemy chase bashing.
