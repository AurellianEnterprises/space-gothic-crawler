# Final boss (#61)

Floor 10 now has one final boss in the beacon room (the room holding the elevator cell). It has
24 HP (6 melee hits), pays 10 currency and can't be shoved. It sleeps until it sees the knight,
then steps one cell every turn without leaving its room or standing on the beacon.

It reuses two attacks the player already knows. A knight in its three-cell front arc gets the
Warden's slam: one warning turn, then 2 half-hearts. A knight in a clear straight lane 2 to 5
cells away gets the ranged unit's lane warning: one turn, then 1 half-heart. Stepping out of the
red cells dodges both. A knight one cell away outside the arc is never lane-targeted (owner
decision on the issue), so the boss spends its turn turning to face the knight instead.

`Main` emits `boss_defeated` and keeps `is_boss_defeated` for the ending issue. Planting the cross
leaves the boss alone. The boss is drawn by `BossView` with a pale Bone and Steel placeholder
(`enemy_boss_placeholder.svg`), not Holy gold, which is still an open art question.

Affected systems: enemies, combat config, tunables table, main scene. The boss's cell has its own
`boss` random stream, so other enemies spawn where they did before.

Tests: the headless import scan was clean and all 290 GUT tests passed, including the new
`tests/enemies/test_final_boss.gd` and `tests/world/test_final_boss_scene.gd`.

Risks and follow-ups: 24 HP and the damage numbers are starting values. The balance simulator
(`scripts/tools/simulated_floor.gd`) doesn't spawn the boss yet, so the floor 10 report leaves it
out. `FinalBoss` copies the Warden's room-limited path search rather than sharing it.
