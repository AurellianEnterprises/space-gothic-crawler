# Ranged area denial (#33)

- Added a 2 HP enemy that warns along a five-cell lane for one turn so the knight can dodge sideways. It deals one half-heart and retreats when too close to aim off-axis.
- Added combat settings, seeded placement after demons and swarms from floor 3, scene registration, and a crescent placeholder view. Death clears the warning through the existing telegraph system.
- Headless import passed with no script errors. GUT passed 159/159 tests including seeded placement, movement, cover, real keyboard events, damage and cancellation.
- Check placeholder visibility on phone hardware. Future candidate collection changes in EnemySpawner also affect ranged placement.
