# First elite (#126)

Floors 4 through 10 gain a tougher close-range enemy with 8 HP and a purple placeholder sprite.
It ignores its own door breaks while other listeners hear them. It follows noise until it arrives, spots the knight or cannot advance. An adjacent elite warns
for one turn before striking the locked cell. Killing one pays the existing elite reward.
Sanctification clears it and any pending warning without paying currency.

The spawner uses a dedicated seeded stream and reserves carrier, fire vent and electric strip cells
first. Main and the floor simulator handle elite hits and rewards. Mid-floor snapshots
preserve health, facing, alert state, target and pending attack.

Headless import and script scan were clean. All 495 GUT tests passed, including placement
replay, vent exclusion across five regression seeds on floors 4 through 10, hearing, melee timing, save restoration and reward coverage.

Placement computes strips and vents twice to preserve older layouts. Check placeholder readability
on device. Ranks, leadership, ranged attacks and final balance remain out of scope.
