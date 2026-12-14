# Project state

## Current milestone

The first playable run spans ten floors. The knight can fight basic, swarm, ranged and Warden miniboss enemies, use the shove utility, earn kill currency, sanctify floors at altars, descend, die and restart.
Floor 10 has no final boss or victory sequence yet, and the upgrade table cannot be used yet.

## Works

- Godot 4.8 launches `scenes/main.tscn` in portrait with placeholder art guided by [art direction](ART_DIRECTION.md). Pushes to main publish a single-threaded [web build](https://aurellianenterprises.github.io/space-gothic-crawler/).
- `RngService` provides seeded, independent streams. The first run defaults to seed 42. The same seed and floor reproduce connected rooms, corridors, enemy placement and altar tutorial placement.
- The knight moves and faces in four directions via keys, swipes and taps. Blocked steps cost nothing. After a turn-consuming action, enemies act in registration order. Nothing advances while idle.
- Four enemy types are live: basic demons wake on sight, pursue (queuing when a detour around another demon would add more than two cells) and attack from adjacent cells; swarm units spawn in groups of three from floor 2 and wake their group together; ranged units spawn from floor 3 (with one more on floors 6 and 9), keep distance and warn a cardinal lane one turn ahead through the reusable `TelegraphedAttack` / `TelegraphBoard` system; and the Warden miniboss guards each floor's upgrade-table room, is immune to shove, moves every second turn, and telegraphs a three-cell whole-heart slam one turn ahead.
- Melee sweeps three cells ahead. Shots stop at the first live target or obstruction. The utility slot (`PlayerUtility`, `ShoveAbility`, utility button or `L`) pushes the enemy directly ahead one cell, spends a turn and starts a three-turn cooldown (a failed press is free, and shoving interrupts a ranged unit's warning). Flashes, shot lines and danger tile markers show attacks, shoves, warnings and hits.
- Kills award run currency (`RunCurrency`, `RewardConfig`) displayed on the HUD counter (including 5 currency for defeating the Warden). Currency can be spent (`RunCurrency.spend`), persists across floors and resets on restart.
- Run upgrade rules (`UpgradeConfig`, `RunUpgrades`, `UpgradeTable`) support single-use rising-price purchases for extra whole hearts, melee damage and ranged damage; bonuses persist across floors and reset on restart.
- Each floor includes an altar room and a caged tutorial demon that cowers once normal enemies are cleared (ignoring the Warden). Wait/interact on or facing the altar plants the cross (`Main._try_plant_cross`) for free: it sanctifies the floor, heals half of max health (rounded up to a whole heart), turns remaining normal enemies and the caged demon to dust without awarding currency (leaving the Warden), and cancels their active warnings.
- Hearts track damage in half-heart units. Death stops play and offers a fresh run with full health and a new seed.
- Stepping onto the elevator on floors 1–9 preserves health, seed, currency, sanctification records and turn count while loading the next floor. The HUD shows the floor number. F3 toggles the debug overlay.
- GUT tests cover the game systems and scene integration. See the [test commands](../README.md#run-and-test).

## Partially implemented

- All four action buttons are wired (melee, ranged, utility shove with cooldown, and wait/interact to plant the cross at an altar or wait). Doors start open. Pause emits a signal only.
- Generation reserves altar and upgrade rooms. Sanctification, the Warden miniboss guard (`Main.miniboss_defeated` / `is_miniboss_defeated`) and the core upgrade rules (`RunUpgrades`, `UpgradeTable`) are implemented; placing the interactive upgrade table in the world and its buy screen are pending (#56).
- Shots emit noise, but enemies only wake on sight.
- The floor 10 elevator behaves like ordinary floor; the final boss and victory screen are pending (#61, #62).

## Known issues

- Browser touch has been tested with emulation. Android Chrome on a physical phone still needs verification.

## Next recommended task

Place the interactive upgrade table and confirm screen in the world (#56), then build out the skill tree (#57–#59).
