# #64 Mid-floor run snapshots

Version 2 resumes at a turn boundary so an interruption preserves the knight, live enemies,
warnings, table and victory state. The seeded map and altar blocker are rebuilt. Dead and
dusted actors stay absent, earned currency is retained, and an open basket is discarded.

RunSnapshot validates a detached floor. Main registers survivors in order and reconnects
swarm groups and boss deaths. Enemy state includes the Warden movement timer and pending
telegraphs with their original cells, damage and due turn.

Godot headless import passed with no script errors. GUT passed 305/305 tests, including
seeded continuation, JSON validation, warning damage, group wake-up, table use and victory.

Version 1 retains floor-start behavior. Validation depends on deterministic generation.
File storage, slots and automatic suspension remain follow-ups for #65 and #66.
