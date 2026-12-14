# Enemy telegraphs (#31)

- Added locked attack zones so future enemies can give the knight a turn to dodge.
- Combat handles timing, directional hits and death cancellation. Main clears
  the board on floor entry. The world view draws a translucent red hatched tile.
- Godot headless import and script scan were clean. All 140 GUT tests passed,
  including seeded replay, free actions, overlaps, death, direction and restart.
- Only a test enemy uses warnings. Check phone readability when the first
  ranged enemy uses them. Basic demons still attack immediately.
