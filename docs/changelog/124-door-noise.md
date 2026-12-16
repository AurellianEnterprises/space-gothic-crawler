# Closed doors reduce noise (#124)

NoiseBus now reads the current floor grid to calculate what each listener hears.
Each closed door entered costs two loudness units, configured in CombatConfig
and shown in the debug tunables table. Equal-length Manhattan paths favor
fewer closed doors. Walls, open doors and broken frames transmit sound freely.
The visual bubble retains the source loudness.

Tests run: headless import, script error scan and full GUT suite, including
new swarm wake, listener volume and shortest-path tests.

Assumption: a closing door does not damp its own noise at the source.
No balance changes beyond the requested reduction. No follow-ups planned.
