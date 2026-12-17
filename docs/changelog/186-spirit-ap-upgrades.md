# #186 Spirit action points

Dash now discounts a reachable dash to 1 AP and keeps Shove equipped. Its four full
cooldown turns begin after the activation turn. Run and Gun costs 10 and allows
only a move or turn after a full-AP attack. These upgrades let players combine
movement and combat while keeping enemy turns tied to AP exhaustion.

TurnManager tracks both effects across floors. The movement grid, input handlers,
portrait skill tree and balance simulator use the new rules. Older saves with Dash
equipped transfer the cooldown to the passive and start Shove ready.

Verification covers headless import, the script error scan and GUT, including
seeded replay, tile paths, buying upgrades, portrait fit and mid-turn restores.
The running gun icon is a placeholder. Device testing and balance tuning remain
open. Cone aiming follows in #187.
