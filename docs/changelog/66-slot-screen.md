# #66 Slot screen and autosave

## What changed and why
- New start scene `scenes/start.tscn` (`SlotScreen`, `scripts/ui/slot_screen.gd`) is now the
  project's main scene. It shows three slot cards: elevator icon plus floor number for a suspended
  run, a plus for an empty or unreadable slot. No text beyond the floor number.
- Tapping a card with a run `take`s it (read and delete) and resumes exactly there; an empty or
  corrupt slot starts a fresh run with a new seed. A corrupt file stays untouched until the new run's
  first save replaces it.
- `Main` gained `active_slot`, `save_slots`, `autosave()` and an `exit_requested` signal. With an
  active slot it saves on app pause / focus-out / window focus-out, at the start of a new run and after
  each descent. Dying or winning deletes the slot. The game-over and victory restart buttons go back
  to the slot screen. Main loaded on its own (as in scene tests, `active_slot == 0`) never saves, and
  its restart buttons still call `restart()`.
- The pause menu's restart (#83) stays in the game and calls `restart()`, which now autosaves, so
  with an active slot the new run's floor-1 start replaces the slot's old save.
- `tests/world/test_main_scene.gd` `test_is_the_main_scene` now expects `start.tscn` as the main
  scene (and checks that the slot screen still loads `main.tscn`), since this issue changes it.

## Affected systems
- `scenes/start.tscn`, `scripts/ui/slot_screen.gd`, `scripts/world/main.gd`, `project.godot`
- `tests/ui/test_slot_screen.gd`, `tests/world/test_main_scene.gd`
- `docs/ARCHITECTURE.md`

## Tests run
- `godot_console --headless --path . --import` → no `SCRIPT ERROR|Parse Error|Failed to load script`
- `godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit` → all passing

## Web persistence
- **Not verified.** I could not run the web build in a browser during this headless run, so whether
  `user://` survives a page reload (IndexedDB) is still unconfirmed. Godot documents `user://` as
  IndexedDB-backed on web, but someone needs to check it in a browser. Agents run headless with no
  browser, so this check is handed to the owner (`needs-human`): verify or waive it before merge.

## Risks and follow-ups
- Floor-start saves happen once per descent and at run start; resuming a save deliberately does not
  re-save until the next trigger, so the save stays consumed.
- The cards are placeholder styled `Button`s. Final art needs owner approval.
- No pause menu or quicksave (out of scope).
