# Seeded floors (#11)

- Added FloorGenerator and FloorData in scripts/gen for the first playable scene.
  The generator builds connected rooms, open doors and four landmarks on GridMapData.
  A private dungeon stream makes each sector reproducible without resetting other systems.
- Added ASCII output for inspection and documented the API in docs/ARCHITECTURE.md.
- Ran headless import, the script-error scan and GUT. Tests cover replay, seed variation,
  connectivity and landmarks across 200 seeds, and average walkable area on floors 1 and 10.
- The two-column layout limits variety. Doors start open. Rendering, encounters, hazards
  and sector themes remain future work.
