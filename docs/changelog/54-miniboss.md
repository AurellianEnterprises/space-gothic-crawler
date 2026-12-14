# Warden miniboss (#54)

Every floor now has one Warden guarding the upgrade-table room. It has 12 HP, pays
5 currency and can't be shoved. It sleeps until it sees the knight, then moves one
cell every second turn without leaving its room or stepping on the table cell.

It warns the three cells in front of it for one turn, then hits them for a whole heart.
Step out of those cells to dodge. A knight at its side or back makes it spend a turn
turning around first.

Planting the cross now removes only normal enemies, so the Warden stays and still pays
when killed. The caged demon turns fearful once only the Warden is left. `Main` emits
`miniboss_defeated` and keeps `is_miniboss_defeated` for the upgrade table (#56).

Affected systems: enemies, combat config, main scene, sanctifying. The Warden's cell has
its own random stream, so other enemies spawn where they did before.

Tests: the headless import scan was clean and all 223 GUT tests passed. Existing scene
tests that counted every enemy on a floor now expect the Warden too.

Risks: 12 HP and whole-heart slams are starting values that need playtesting. If other
enemies ever fill the whole room, the floor has no Warden and counts as defeated, so the
table can't stay locked. This didn't happen on any of the 1,000 floors tested.
