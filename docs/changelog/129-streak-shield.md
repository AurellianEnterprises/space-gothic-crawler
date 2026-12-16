# Shepherd streak shield (#129)

**What changed**
- `SaveSlots` progress files (`slot_<n>_progress.json`) now also store a `streak_shield` boolean, using the existing streak store from #128. The field is optional, so progress files written before this change still load (as "no shield"); a non-boolean value makes the file unreadable, like other bad progress data. `PROGRESS_FORMAT_VERSION` stays 1.
- New `SaveSlots.has_shield(index)`.
- `record_win()`: Call of Aid adds 1 and keeps any stored shield. Shepherd adds 1 and stores a shield; if one is already stored it adds 1 more instead (+2 total) and still keeps only one.
- `record_loss()`: if a shield is stored, it is consumed and the streak is kept; otherwise the streak breaks to 0.
- Slot cards show a placeholder angel-wings icon (`assets/placeholder/slot_shield_wings_placeholder.svg`) in a `ShieldBox` anchored to the bottom-right corner, under the streak crown, only while a shield is stored.

**Why**
Design doc "Shepherd's Streak Shield": a Shepherd ending grants one stored streak-reset protection, shown as angel wings, with only one stored at a time.

**Affected systems**
`SaveSlots`, `SlotScreen`. `Main` is unchanged: it already calls `record_win` / `record_loss`.

**Tests**
- New: `tests/core/test_save_slots.gd` (shield granted once, +2 with a stored shield, Call of Aid grants none, death consumes then breaks, not retroactive, survives run-save take/delete, old files without the field, bad field values) and `tests/ui/test_slot_screen.gd` (wings only on Shepherd slots, inside the card, clear of the icon, number and streak badge).
- Updated two #128 tests whose death step came after a Shepherd win: the first death now consumes the shield and keeps the streak, and a second death sets it to 0.
- Headless import, script-error scan, full GUT suite: 497/497 passing.

**Risks / follow-ups**
- Wings readability and placement checked headlessly only, not on a device.
- The Antichrist ending (which should also break streaks) is still deferred.
