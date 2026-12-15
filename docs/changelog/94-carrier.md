# #94 Carrier and acid pools

From floor 5, one slow carrier creates a close-range threat. Its red cross gives
the knight a turn to dodge, shove or kill it. Death leaves green acid for three
turn ends. Dusting leaves no pool. Acid uses the existing half-heart hazard damage.

The carrier stream runs after existing placements. Main and the balance simulator
share the initial roster, so simulated floor 10 also includes the final boss.
CombatConfig and Tunables expose the starting values. Mid-floor saves preserve
movement timing, pending warnings and acid lifetime. Older saves still load.

Godot headless import had no script errors. All 437 GUT tests passed, including
spawn repeatability, combat, rewards, dusting and scene save round trips.
Check the placeholder sprites on a phone and tune damage after playtesting.
