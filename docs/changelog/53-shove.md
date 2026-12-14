# Shove utility (#53)

The utility button and L now push the enemy directly ahead one cell. A failed
press costs nothing. A successful push spends a turn and locks the slot for
three more turns. CombatConfig holds the tuning values.

PlayerInput uses the equipped ability. Main creates a slot per floor and
connects the icon, cooldown tint and blue flashes. Enemy responses preserve
sleep for the shove turn and interrupt a pending ranged warning.

Headless import and the script scan passed. All 202 GUT tests passed,
including key and button input, replay, blocked pushes, swapping, cooldown,
swarm sleep and warning cancellation.

Check icon contrast and flash timing on a phone during device playtesting.
