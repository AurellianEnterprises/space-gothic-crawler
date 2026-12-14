# Basic demon detours (#28)

Basic demons now wait when bypassing another demon would add more than two
cells to the shortest walkable route. This prevents long trips around loops
while preserving flanking in rooms. If no bypass exists, demons can still
advance to the back of a corridor queue.

Only basic demon movement changed. A blocked route can require a second BFS
on that turn. No follow-up is planned.

Godot headless import passed the script scan. All 197 GUT tests passed,
including new ring and room cases and the existing seeded replay test.
