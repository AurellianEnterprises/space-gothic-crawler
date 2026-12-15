# Restart confirm popup (#115)

**What changed:** In the pause menu, the Restart button always keeps its restart icon. Before,
the first tap turned it into a checkmark, which the owner mistook for a save button. Now the
first tap opens a dimmed popup over the menu. The popup holds the existing confirm check
(`button_confirm_placeholder.svg`) and the existing close X (`button_close_placeholder.svg`)
side by side, with no text.
- The check emits `restart_requested`, which runs `Main.restart()` as before.
- The X closes the popup. The run and its save stay unchanged.
- Opening the tree, Resume, Pause/Escape or any other hide of the menu also closes the popup.
- The popup backdrop stops taps, so a tap outside the two buttons does nothing.

**Why:** The old checkmark swap was confusing (#115).

**Affected systems:** `scripts/ui/pause_menu.gd` (`PauseMenu`), plus the pause-menu note in
`docs/ARCHITECTURE.md`.

**Tests run:**
- Headless import: no script errors.
- GUT: 448/448 passed.
- `test_restart_needs_a_fresh_confirmation` now expects the restart icon to stay and the popup
  to open.
- New tests cover the check/X layout and button sizes, the X cancelling without any change to the
  run snapshot, and the tree and Resume cancelling the popup.

**Risks / follow-ups:**
- Not checked by eye on a phone.
- #116 (save-slot delete) asks to reuse this popup. It is built inside `PauseMenu` today, so
  #116 may want to pull it out into a small shared scene.
