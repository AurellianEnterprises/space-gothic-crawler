# #66 Slot screen and autosave

## What changed and why
- New start scene `scenes/start.tscn` (`SlotScreen`, `scripts/ui/slot_screen.gd`) is now the
  project's main scene. It shows three slot cards: a floppy-disk icon
  (`assets/placeholder/slot_saved_floppy_placeholder.svg`, owner request) plus floor number for a
  suspended run, a plus for an empty or unreadable slot. No text beyond the floor number.
- Tapping a card with a run `take`s it (read and delete) and resumes exactly there; an empty or
  corrupt slot starts a fresh run with a new seed. A corrupt file stays untouched until the new run's
  first save replaces it.
- `Main` gained `active_slot`, `save_slots`, `autosave()` and an `exit_requested` signal. With an
  active slot it saves after every finished turn, on app pause / focus-out / window focus-out, at the
  start of a new run and after each descent. Dying or winning deletes the slot. The game-over and
  victory restart buttons go back to the slot screen. Main loaded on its own (as in scene tests,
  `active_slot == 0`) never saves, and its restart buttons still call `restart()`.
- The pause menu's restart (#83) stays in the game and calls `restart()`, which now autosaves, so
  with an active slot the new run's floor-1 start replaces the slot's old save.
- `tests/world/test_main_scene.gd` `test_is_the_main_scene` now expects `start.tscn` as the main
  scene (and checks that the slot screen still loads `main.tscn`), since this issue changes it.

## Affected systems
- `scenes/start.tscn`, `scripts/ui/slot_screen.gd`, `scripts/world/main.gd`, `project.godot`
- `assets/placeholder/slot_saved_floppy_placeholder.svg`
- `tests/ui/test_slot_screen.gd`, `tests/world/test_main_scene.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import` → no `SCRIPT ERROR|Parse Error|Failed to load script`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` → all passing

## Web persistence
- `user://` on web is IndexedDB-backed, but Godot flushes writes to IndexedDB on a later frame.
- **Owner's Chrome check at `ebfbf61` failed** (twice): after moving, switching tabs and reloading,
  slot 1 resumed at turn 0 on the start tile. Only the run-start saves were stored; the focus-loss
  save never reached IndexedDB, most likely because a hidden tab stops running frames before the
  flush (or the focus notification never reached Main).
- **Fix:** Main now autosaves after every finished turn, while the tab is still active, so the flush
  happens on the following frames. The focus-loss hooks stay as an extra. Covered headlessly by
  `test_every_finished_turn_autosaves_turn_position_and_facing` (the save is written with no
  notification, then a fresh slot screen resumes at turn 3 with the saved cell and facing).
- **Browser result after the fix: not yet verified.** Agents run headless with no browser or web
  export templates, so the owner needs to re-run the Chrome reload check (`needs-human`, #107).

## Risks and follow-ups
- Saving every turn writes one small file per turn. That is cheap for a turn-based game, but worth
  watching on mobile storage.
- Resuming deliberately does not re-save until the next finished turn, so the save stays consumed.
  Closing the game right after resuming, before acting, loses that run.
- The cards are placeholder styled `Button`s. Final art needs owner approval.
- No quicksave (out of scope).
