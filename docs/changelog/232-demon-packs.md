# Mixed demon packs (#232)

New floors group basic demons, rush crawlers, ranged units and grenadiers
into two- or three-enemy encounters. Packs use connected free cells and
prefer separate rooms. Ranged units unlock on floor 2, crawlers on 3 and
grenadiers on 4. Streaks can unlock ranged units early or add one pack.
Crawler packs always include another threat, so they wait until floor 3.

The tuning panel previews the two-to-six pack ramp. The optional miniboss
currency estimate uses the seeded pack composition. Hazard placement now
reserves packed grenadiers along with the other pack members.

Existing seeds produce new enemy layouts on newly generated floors.
Hazards, chests and potions can also move. A saved floor without the
new demon_packs flag keeps its original placement rules until descent.

Verification covered Godot import, GUT (including a pre-change floor 6
save and refreshed seed fixtures), and balance_sim.gd with seeds 1-5.
Across the 60 regression floors, excluding demonstration demons, enemy
counts rose from 1,207 to 1,278 (5.9%). The increase was concentrated
on early floors. Playtest the specified ramp before considering more
packs to approach the rough 50% density goal.
