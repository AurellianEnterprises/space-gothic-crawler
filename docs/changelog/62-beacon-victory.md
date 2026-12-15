# Beacon and victory (#62)

Runs can now finish on floor 10. Main lights the beacon after the boss dies.
Interacting on or facing it ends the run without advancing the turn and emits
`run_won(kind, sanctified_count)`. Earlier floors retain their elevators.

EndingRules selects Shepherd for ten sanctified floors and Call of Aid otherwise.
The HUD blocks play, shows a wordless emblem and ten floor pips, and offers restart.

Headless import had no script errors. All 294 GUT tests passed, including beacon
states, ending selection, floor pips, input blocking and restart.

The placeholder colors and touch layout still need device review. The boss offer,
third ending and persistent records remain future work.
