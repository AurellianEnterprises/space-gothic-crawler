# Project skeleton and seeded RNG service (#2)

- **What changed:** Godot 4.8 project settings, folder layout, `RngService` autoload, GUT 9.7.1 in
  `addons/gut` with its editor plugin enabled, RNG tests, and first versions of the architecture,
  project state and roadmap docs.
- **Why:** every later system needs a project to live in, deterministic randomness and a way to
  run tests.
- **Affected systems:** all (new project).
- **Tests run:** project import with no script errors; GUT, 7 of 7 tests passed on Godot 4.8.
- **Risks:**
  - Godot does not promise that `RandomNumberGenerator` output stays the same across engine
    versions, so an engine upgrade could change what existing seeds produce.
  - Importing with Godot 4.8 adds new default fields to GUT's `.import` files, which shows up as
    local changes after every import.
- **Follow-ups:** none.
