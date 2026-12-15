# #85 Cycling electric floor

Added a reusable neutral floor hazard so future generator work can place staggered
plates without changing walkability. Main advances the field after actors move.
The default cycle has two idle turns, one warning and one live turn. A live plate
costs the knight one half-heart and enemies one HP. Normal death rewards apply.

The world view uses three placeholder SVGs and pulses the warning. CombatConfig
and Tunables expose the durations and damage.

Godot headless import and script scan were clean. All 337 GUT tests passed,
including phase offsets, danger queries, scene textures, damage, currency,
restart cleanup and deterministic replay.

Placement awaits part 2. Manually added plates are cleared on floor entry and
are outside the save format. Check warning visibility on a phone when placing
plates on generated floors.
