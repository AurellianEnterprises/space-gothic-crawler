# #244 Swarm herding and pinning

Swarm groups now favor rooms with ranged demons, then other occupied rooms.
They start awake, escort reachable shooters and cut off the knight's escape when
both are visible. A swarmer can take two steps, stopping to attack on contact
or spending the rest of its turn breaking a door. HP and damage stay at one
hit point and one half-heart respectively.

A hit pins the knight for the next turn even at zero damage. Multiple hits
leave one AP. A green snare and a slash across the second pip show the pin.
Spending the point clears it unless another hit renews it. The elevator
unregisters enemies before that refill. Confirming a reopened elevator also
clears any new pin and restores the missing AP. The optional detour limit
compares both routes up to tiles adjacent to the knight.

Snapshots retain the pin and the floor's swarm placement rules. Older saves
resume unpinned with awake swarms at their saved positions. Their original
placement rules reconstruct hazards until descent. On new floors, swarm
positions can shift subsequent enemies, hazards and pickups.

Verification covered headless import, GUT, legacy reloads, turn costs, both
elevator choices and seeded comparisons. Of 60 fingerprints, 53 changed.
All floor-one layouts and every pre-swarm demon pack stayed identical.

Follow-up playtesting should check repeated pins near firing lanes and
the visibility of the snare on a phone.
