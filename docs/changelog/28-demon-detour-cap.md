# Basic demon detours (#28)

Basic demons now queue when bypassing another demon would add more than two
cells to the shortest walkable route. This prevents long trips around loops
while preserving flanking in rooms. With no short bypass, demons
advance along the direct path until the next cell is blocked.

Only basic demon movement changed. A blocked route can require a second BFS
on that turn. No follow-up is planned.

Godot headless import passed the script scan. All 198 GUT tests passed,
including new ring and room cases and the existing seeded replay test.
