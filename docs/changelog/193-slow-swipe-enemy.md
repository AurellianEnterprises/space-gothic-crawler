# Slow swipe enemy (#193)

A shove now leaves this enemy close enough to retaliate immediately. It covers
three lanes two tiles deep, loses a turn to face a flanking knight and moves
every other turn. Only this enemy reduces positive hits by one, down to one.

The seeded roster adds one on floors 6+ when space permits, after hazards and
grenadiers. CombatConfig and Tunables expose its stats. RunSnapshot validates
the new kind and preserves its next move turn. A teal armored sprite marks it.

Verification includes headless import, script error scan and GUT coverage of
combat, placement, difficulty and mid-floor replay. Check readability on a phone
and revisit late-floor balance before settling on final art or a name.
