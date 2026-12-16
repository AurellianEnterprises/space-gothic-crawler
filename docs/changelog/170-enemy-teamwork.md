# Enemy teamwork: basic demons herd toward ranged fire (#170)

## What changed
- `BasicDemon` (plain basic demons only) now herds: when it is awake and not cardinally adjacent to the knight,
  and it can see both the knight and an awake, living `RangedUnit`, it heads for the tile beside the knight
  on the side away from that ranged unit. The first matching ranged unit in turn order is used. Among the tiles
  pointing away from it, the first free walkable one in N, E, S, W order is the target.
- When it reaches that tile it is adjacent, so it attacks as before. An adjacent demon always attacks.
- With no awake, visible ranged ally, or no reachable herd tile, the demon chases exactly as before.
- `Carrier` and `Elite` (subclasses of `BasicDemon`) are excluded and keep their movement.

## Why
The owner asked for enemies to work together: red basic demons push the knight into a ranged enemy's firing lane.

## Affected systems
- Enemy AI: `scripts/enemies/basic_demon.gd`

## Tests run
- `godot_console --headless --path . --import` + script error scan (no output)
- Full GUT suite: 591/591 passing, including the new `tests/enemies/test_basic_demon_herding.gd`

## Risks / follow-ups
- No new saved state: herding is worked out fresh each turn from positions and `awake` flags that are already saved.
- The herd route has no length cap, so a demon may take a longer way around to reach the far side of the knight.
  Playtest to see if this feels too passive.
- Only the "opposite side" preference is used. "Block the knight's step off the lane" was not implemented, to keep one clear rule.
