# Floor 10 surrender offer (#255)

The final boss now offers surrender on first sight so the knight can choose
before combat. The existing confirmation popup shows the boss emblem. Rejecting
finishes the boss's wake turn. Accepting leaves it passive and unlocks the beacon
without granting a kill. Both choices use the existing win and challenge rules.

Run snapshots store the decision or an unanswered offer. Missing flags default
to false. An already awake boss in an older save continues fighting.

Headless import, script error scan and full GUT suite run. Scene tests cover
paused input, repeatable rejection, combat, pending and resolved reloads,
legacy fights, beacon victory and restart.

The existing ending still plays after acceptance until part 2. Door sealing
is separate. The popup has only been tested headlessly.
