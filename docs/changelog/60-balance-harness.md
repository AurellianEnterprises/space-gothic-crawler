# Balance harness (#60)

- **What changed:**
  - `Tunables.entries()` lists every balance number with its value and the file and constant to edit.
  - F4 (`toggle_tunables`) shows that list as a scrolling table in debug builds.
  - `scripts/tools/balance_sim.gd` is a headless command that plays many seeds with a simple bot and
    prints a per-floor report, also saved to `build/balance_report.txt`. Usage is in its header.
- **Why:** so the owner can tune by feel and compare a change before and after without reading code.
  No balance number or gameplay behavior changed.
- **Affected systems:** Hud (new `TunablesPanel`), input actions, new `scripts/tools/`.
- **Choices to know about:** every simulated floor starts at full health, even after a death, so each
  row measures its own floor. Currency and bought upgrades do carry over with `--upgrades=all`.
  The currency column is what the bot earned from kills, so deaths and timeouts lower it.
- **Tests run:** import and script check clean; full GUT suite, 271/271 passed. New tests cover the
  table's completeness, F4 in debug and release, report rows and repeatability, options, purchases,
  currency on unfinished floors, and that a simulated floor spawns the same enemies as the game.
- **Risks:** the 50-seed report took about 40 seconds on the crew PC, so a slower PC may need fewer
  seeds. The F4 table was only tested headless.
- **Follow-ups:** none.
