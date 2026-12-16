# Optional kill-currency miniboss (#155)

A dedicated seeded roll selects at most one single-entrance side room so players
can skip the fight. Start, altar, table and exit rooms are excluded. The game
and balance simulator place the guard after reserving existing spawns and hazards.

The HUD currency icon marks the ordinary destructible door until the guard dies.
The guard uses Warden combat and pays the usual miniboss reward plus a configured
five currency once. Only the original Warden unlocks the table.

Mid-floor saves preserve the living guard in the roster and track payment even
after spending. Older v2 saves without this encounter resume without adding it.

Checked with headless import, script error scan and full GUT suite, including
seed replay, door destruction, marker visibility, independent rewards, save
round trips and simulator parity.

The initial roll is 50% before room and space checks. No adaptive director.
Follow up on marker readability on a phone and encounter frequency during playtests.
