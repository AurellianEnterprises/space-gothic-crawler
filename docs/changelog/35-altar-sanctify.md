# Altar and sanctifying (#35)

## What changed
- Every floor shows its altar at the center of the generator's altar room, bare or with the cross planted (`AltarView`).
- Wait/interact plants the cross when the knight stands on the altar or faces it from the next cell. Anywhere else, or on a floor that is already sanctified, it waits as before. Planting is a free action.
- Planting heals 50% of max health rounded up to a whole heart (`PlayerHealth.heal`), turns every enemy on the floor to dust without killing it (no `died`, no currency, warnings cancelled), and marks the floor in the run-wide `Sanctification`, which resets on restart.
- `PlayerInput.set_interaction_handler()` lets a scene use the wait/interact press before it becomes a wait.
- `DustEffect` draws a fading puff where each enemy stood. The tutorial issue (#36) can reuse it.
- `SANCTIFY_HEAL_RATIO` moved out of the "For later issues" section of `CombatConfig`; the value is the same.

## Why
Planting the cross is the game's central choice: safety and healing now, or more kills for currency.

## Affected systems
Main scene, player input, player health, combat config, world config, placeholder art, `docs/ARCHITECTURE.md`.

## Tests run
- Headless import: no script errors.
- GUT: 191/191 tests passed.

## Risks / follow-ups
- Planting dusts everything in `Main.enemies`. Every enemy is normal today; when elites, minibosses or bosses arrive, their issue must decide whether they are spared.
- `Main.enemies` was already the one list of live enemies, so there is no separate `FloorEnemies` class. #36 needs to know when that list changes and can add a signal for it.
- The altar and dust art hasn't been checked on a phone.
