# Project skeleton and seeded RNG service (#2)

- **What changed:** Godot 4.8 project settings, folder layout, `RngService` autoload, RNG tests,
  and first versions of the architecture, project state and roadmap docs.
- **Why:** every later system needs a project to live in and deterministic randomness.
- **Affected systems:** all (new project).
- **Tests run:** project import with no script errors. The GUT tests have not been run because GUT
  is not installed yet; a throwaway script confirmed repeatability, differing seeds, stream
  independence and the pinned seed derivation.
- **Risks:** Godot does not promise that `RandomNumberGenerator` output stays the same across
  engine versions, so an engine upgrade could change what existing seeds produce.
- **Follow-ups:** install GUT 9.7.1 in `addons/gut` and run the tests.
