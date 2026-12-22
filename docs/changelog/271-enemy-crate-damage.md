# #271 Destructible crates, part 3 of 4: enemy telegraphs and grenades

## What changed
- `scripts/combat/combat_config.gd`: added `enemy_crate_damage_half_points(damage_half_hearts)` returning `damage_half_hearts * ENEMY_CRATE_DAMAGE_NUMERATOR` (1 half-heart -> 3 half-points = 1.5 HP; 2 half-hearts -> 6 half-points = 3 HP).
- `scripts/enemies/telegraphed_attack.gd`: recorded the resolving warning's origin, locked cells and damage right before clearing the board in `advance()`, exposed via `last_origin()`, `last_cells()` and `last_damage()` so `resolved` listeners can inspect what just resolved without changing the `resolved(hit: bool)` signal signature.
- `scripts/enemies/final_boss.gd`: added `is_lane_warning()` so `Main` can distinguish a resolving arc slam from a resolving lane shot.
- `scripts/world/main.gd`:
  - Connected `attack.resolved` in `register_enemy` (via `weakref(enemy)` to avoid reference cycles) for `Carrier`, `Miniboss`, `RangedUnit` (including `DiagonalShooter`) and `FinalBoss`.
  - Telegraphed area attacks (`Carrier` burst, `Miniboss` slam, `FinalBoss` arc slam) damage every crate among their locked cells by `damage * ENEMY_CRATE_DAMAGE_NUMERATOR`, even if the knight dodged. Warden vents cancel without resolving and leave crates untouched.
  - Enemy shots (`RangedUnit`, `DiagonalShooter`, `FinalBoss` lane) damage a crate inside their lane or the crate right after the lane's last cell along the shot direction within max range. Diagonal shots stopped by squeezing between two solid corners or blocked by another enemy entering the lane damage no crate.
  - In `_on_grenade_landed`, electric, fire and vacuum grenades splash every crate on a blast cell or cardinally adjacent to one by `GRENADIER_DAMAGE_HALF_HEARTS * ENEMY_CRATE_DAMAGE_NUMERATOR` (3 half-points), deduplicated to once per blast. Diagonal-only neighbors and pillars take nothing. Acid grenades still only place pools on walkable cells and never damage crates.
  - All enemy crate hits go through `GridMapData.damage_crate`, reusing part 2's cracked look, debris, audio cues and deterministic drops without rerolling on reload.

## Why
Part 3 of the destructible crates feature (#261 split): enemy telegraphed area attacks, lane shots and non-acid grenade blasts can now damage and break crates at 1.5x enemy damage while pillars remain indestructible.

## Affected systems
Combat config, telegraphed enemy attacks, final boss, world main scene.

## Tests run
- `godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log` and `Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'`: no matches.
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`: 892/892 passing (112,864 asserts).
- New tests: `tests/world/test_enemy_crate_damage.gd` (10 tests, 238 asserts).

## Risks
- None identified; enemy shot crate checks mirror each shooter's range and blocking rules, and `weakref(enemy)` avoids signal reference cycles.

## Follow-ups
- #272 (part 4): enemy chase bashing of crates.
