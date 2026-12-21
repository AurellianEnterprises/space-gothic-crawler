# Freeze utility (#259)

Freeze gives the Spirit branch a control option in place of Shove. Its single-level pick costs 12 and occupies the new row below the default Dash slot. The existing shuffle determines which pick occupies the prerequisite slot.

- The utility targets a living, shove-susceptible enemy directly ahead. A successful cast uses the remaining action points and starts a four-turn cooldown.
- TurnManager skips two enemy actions. Pending attack and grenade deadlines advance with each skip so the warning survives until thaw. Damage still applies. A translucent snowflake marks a frozen enemy.
- Floor entry, purchase and respec synchronize the button. Snapshots preserve the cooldown and optional frozen turns. Older layouts gain the new slot without reshuffling existing picks.

Tests cover purchase and icon changes, invalid casts, damage, delayed attacks, cooldown, seeded replay, save validation and restoration, and portrait tree layout. Verification uses headless import, script scan and GUT.

The snowflake is placeholder art. Check its contrast on device and tune the price during balance playtesting.
