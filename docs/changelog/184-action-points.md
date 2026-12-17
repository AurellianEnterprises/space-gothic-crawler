# Two action points per turn (#184)

The knight can now move or turn twice before enemies respond. Moves, turns and
Shove each spend one point. Waiting, attacking and the existing Dash spend
the remaining points. Door toggles, drinking a potion and other free interactions
preserve the balance. Two lightning icons on the HUD show available points.

TurnManager refills points after actors act. Hazards and cooldowns still advance
once per completed turn. Main also saves after the first point is spent.
RunSnapshot preserves remaining points, utility timing and pending Shove
interruptions so reloading cannot give an enemy an early response. Older
snapshots default to full points and no pending interruptions.

## Verification

Headless Godot import, script error scan and full GUT suite. Coverage includes
input, actor order, hazards, cooldowns, deterministic replays, combat warnings,
elevators, HUD refresh, legacy saves and invalid point counts.

## Risks and follow-ups

Stepping onto the elevator with one point left carries it to the next floor.
The placeholder icons still need a device check. Multi-tile movement, Dash
changes, Run and Gun and aimed shots belong to #185, #186 and #187.
