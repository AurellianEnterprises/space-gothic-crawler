# Station explodes when a death breaks the streak (#154)

## What changed
- `GameOverScreen.show_game_over(streak_broken)` shows the game-over screen and, when the death
  broke a streak, plays a placeholder station explosion above the skull: hull breach, burst, then
  wreckage over 1.2 s, starting with a bright flash. It holds the wreckage frame. Otherwise the
  explosion stays hidden.
- `main.gd` `_on_player_died` decides `_death_breaks_streak()` before `record_loss` runs: a saving,
  non-challenge run whose slot has a streak above 0 and no Shepherd shield. The explosion only
  shows if `record_loss` also returns true; a failed progress write keeps the saved streak and
  shows no explosion.
- New placeholder sheet `assets/placeholder/station_explosion_placeholder.svg` (3 frames of 24 px,
  palette neutrals only, no reserved colors), registered as `WorldConfig.STATION_EXPLOSION_TEXTURE`.

## Why
Design doc "Streak Reset Visuals": losing a streak should be shown, not explained in text.

## Affected systems
Game-over UI, death handling in `main.gd`. Streak and shield storage is unchanged (`SaveSlots` is only read).

## Tests run
- `godot_console --headless --path . --import`: script error scan empty
- `tests/ui/test_streak_explosion.gd` (6 tests): breaks streak → explosion that ends on wreckage;
  failed loss write → streak kept and no explosion; shield absorbs → none; streak 0 → none; challenge run → none; a later plain game over hides it.
- Full GUT suite.

## Risks / follow-ups
- Placeholder art and timing; not checked on a real phone.
- No new sound; the existing game-over sound still plays, and the flash is its visual cue.
