# First elite (#126)

Floors 4?10 gain a tougher close-range enemy with 8 HP and a purple placeholder sprite.
It follows audible noise until it arrives or spots the knight. An adjacent elite warns
for one turn before striking the locked cell. Killing one pays the existing elite reward.
Sanctification clears it and any pending warning without paying currency.

The spawner uses a dedicated seeded stream and reserves carrier and electric strip cells
first. Main and the floor simulator handle elite hits and rewards. Mid-floor snapshots
preserve health, facing, alert state, target and pending attack.

Headless import and script scan were clean. All 478 GUT tests passed, including placement
replay, hearing, melee timing, save restoration and reward coverage.

Placement computes strips twice to preserve older layouts. Check placeholder readability
on device. Ranks, leadership, ranged attacks and final balance remain out of scope.
