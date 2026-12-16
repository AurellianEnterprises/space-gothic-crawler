# Win streak per save slot (#128)

**What changed**
- Added separate per-slot persistent progress files (`slot_1_progress.json`..`slot_3_progress.json`) in `SaveSlots` (`scripts/core/save_slots.gd`), with atomic temp-file writes and validation, storing `{format_version, win_streak}`.
- Added `progress_path()`, `win_streak()`, `record_win()`, and `record_loss()` to `SaveSlots`, and included `win_streak` in `SaveSlots.summary()`. `delete()` and `take()` only touch the run save (`slot_<n>.json`) so clearing or deleting a run save preserves the streak.
- Wired `Main._try_light_beacon()` to record Call of Aid and Shepherd victories via `save_slots.record_win(active_slot, kind)` (ignoring victory if the knight died on the same turn) and `Main._on_player_died()` to reset the active slot's streak via `save_slots.record_loss(active_slot)`.
- Added a placeholder crown icon (`assets/placeholder/slot_streak_placeholder.svg`) and an anchor/container-positioned top-right streak badge (`StreakBox/StreakRow/Streak`) on each `SlotScreen` card (`scripts/ui/slot_screen.gd`), consistently showing the streak number (`0` for fresh or broken-streak slots, `N` for active streaks) whether or not the slot has a saved run.
- Added unit and UI tests in `tests/core/test_save_slots.gd` and `tests/ui/test_slot_screen.gd`.

**Why**
Tracks each save slot's win streak across runs without losing streak progress when runs finish or when a saved run is deleted, matching the "Win Streak" design spec in #128.

**Affected systems**
`SaveSlots`, `Main`, `SlotScreen`.

**Tests**
Ran headless Godot import, script-error scan on `import.log`, and the full GUT suite (including `tests/core/test_save_slots.gd` and `tests/ui/test_slot_screen.gd`).

**Risks / follow-ups**
- Verified headlessly only; card badge spacing and placeholder icon readability have not been visually inspected on device.
- Streak shield (#129), streak difficulty (#131), challenge runs (#133), and the Antichrist ending remain out of scope.
