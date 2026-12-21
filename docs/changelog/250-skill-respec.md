# Once-per-floor skill respec (#250)

After a purchase, the upgrade table offers a single reset so the knight can
change builds. The circular arrow shows its fee in the existing skull counter.
The default fee is 3 kill currency, adjustable in Tunables. Earlier purchases
stay spent. Cancelling or having too little currency preserves the opportunity.

The reset clears run upgrades and Dash cooldown, clamps health to the reduced
maximum, and refreshes equipment and damage indicators. Discovery stays intact.
The screen returns to purchasing immediately. A second purchase closes the
table for that floor. Snapshots store the optional respec_used flag, defaulting
to false for older saves.

## Verification

Headless Godot import, script error scan and full GUT suite. Tests cover
payment, reentrancy, injuries, ability bonuses, interaction highlighting,
unaffordable UI, legacy saves, reloads and the next floor.

## Risks and follow-up

The reset uses the existing restart icon. Check its readability on a phone
and tune the fee through playtesting.
