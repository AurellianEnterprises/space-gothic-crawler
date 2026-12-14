# Project state

## Current milestone

The first playable run spans ten floors. The knight can fight basic, swarm and ranged enemies, earn kill currency, sanctify floors at altars, descend, die and restart.
Floor 10 has no boss or victory sequence yet.

## Works

- Godot 4.8 launches `scenes/main.tscn` in portrait with placeholder art guided by [art direction](ART_DIRECTION.md). Pushes to main publish a single-threaded [web build](https://aurellianenterprises.github.io/space-gothic-crawler/).
- `RngService` provides seeded, independent streams. The first run defaults to seed 42. The same seed and floor reproduce connected rooms, corridors, enemy placement and altar tutorial placement.
- The knight moves and faces in four directions via keys, swipes and taps. Blocked steps cost nothing. After a turn-consuming action, enemies act in registration order. Nothing advances while idle.
- Three enemy types are live: basic demons wake on sight, pursue and attack from adjacent cells; swarm units spawn in groups of three from floor 2 and wake their group together; ranged units spawn from floor 3 (with one more on floors 6 and 9), keep distance and warn a cardinal lane one turn ahead through the reusable `TelegraphedAttack` / `TelegraphBoard` system.
- Melee sweeps three cells ahead. Shots stop at the first live target or obstruction. Flashes, shot lines and danger tile markers show attacks, warnings and hits.
- Kills award run currency (`RunCurrency`, `RewardConfig`) displayed on the HUD counter. Currency persists across floors and resets on restart.
- Each floor includes an altar room and a caged tutorial demon that cowers once normal enemies are cleared. Wait/interact on or facing the altar plants the cross (`Main._try_plant_cross`) for free: it sanctifies the floor, heals half of max health (rounded up to a whole heart), turns remaining enemies and the caged demon to dust without awarding currency, and cancels active warnings.
- Hearts track damage in half-heart units. Death stops play and offers a fresh run with full health and a new seed.
- Stepping onto the elevator on floors 1–9 preserves health, seed, currency, sanctification records and turn count while loading the next floor. The HUD shows the floor number. F3 toggles the debug overlay.
- GUT tests cover the game systems and scene integration. See the [test commands](../README.md#run-and-test).

## Partially implemented

- The four action buttons work: melee, ranged and wait/interact (plants the cross at an altar, otherwise waits) are active, while the utility button only spends a turn so far (#53). Doors start open. Pause emits a signal only.
- Generation reserves altar and upgrade rooms. Sanctification is implemented; the upgrade table and miniboss guard are pending (#54–#56).
- Shots emit noise, but enemies only wake on sight.
- The floor 10 elevator behaves like ordinary floor; the final boss and victory screen are pending (#61, #62).

## Known issues

- A basic demon can move away from the knight to detour around another demon. Owner approved a two-cell detour cap (#28).
- Browser touch has been tested with emulation. Android Chrome on a physical phone still needs verification.

## Next recommended task

Implement utility slot v0 (shove with cooldown, #53), then add the floor miniboss and upgrade table (#54–#56).
