# Project state

## Current milestone

The first playable run spans ten floors. The knight can fight, descend, die and restart.
Floor 10 has no victory sequence yet.

## Works

- Godot 4.8 launches `scenes/main.tscn` in portrait with placeholder art. Pushes to main publish a single-threaded [web build](https://aurellianenterprises.github.io/space-gothic-crawler/).
- `RngService` provides seeded, independent streams. The first run defaults to seed 42. The same seed and floor reproduce connected rooms, corridors and basic demon placement.
- The knight moves and faces in four directions via keys, swipes and taps. Blocked steps cost nothing. After a turn-consuming action, enemies act in registration order. Nothing advances while idle.
- Basic demons wake on sight, pursue the knight and attack from adjacent cells. Melee sweeps three cells ahead. Shots stop at the first live target or obstruction. Flashes and shot lines show attacks and hits.
- Hearts track damage in half-heart units. Death stops play and offers a fresh run with full health and a new seed.
- Stepping onto the elevator on floors 1–9 preserves health, seed and turn count while loading the next floor. The HUD shows the floor number. F3 toggles the debug overlay.
- GUT tests cover the game systems and scene integration. See the [test commands](../README.md#run-and-test).

## Partially implemented

- The four action buttons work, but utility only spends a turn and wait/interact always waits. Doors start open. Pause emits a signal only.
- Generation reserves altar and upgrade rooms. Sanctification and upgrades are pending.
- Shots emit noise, but demons only wake on sight. Enemy attacks have no advance warning yet.
- The last elevator behaves like ordinary floor.

## Known issues

- A demon can move away from the knight to get around another demon. The detour limit is undecided (#28, agent-suggested).
- Browser touch has been tested with emulation. Android Chrome on a physical phone still needs verification.

## Next recommended task

Implement the three-demon swarm (#32) to exercise group pursuit and the knight's melee arc.
