# Secret-room miniboss (#276)

From floor 3, a private seeded roll can select a dead end left over after the
currency room. The chance is 10% normally. With no carried potion it rises to
40% at half health and 100% at quarter health, measured on floor entry.

A potion-and-skull door marker identifies the optional Warden. Killing it
reveals a healing potion and a standard currency chest without unlocking
the upgrade table or paying the currency guard bonus.

Generation reserves two free tiles after existing placements. The snapshot
stores those tiles and restores the room from its seed. Older snapshots
without the field keep their current floor unchanged. Hazard replay ignores
the reward chest because it was absent at floor creation.

Verification covers headless import, the script error scan, focused GUT
tests for eligibility, replay, icon, reward access and saves, and the full
GUT suite including unchanged seed fingerprints.

The icon is placeholder art. Check legibility on a phone before final art.
If fewer than two free tiles remain, placement skips the encounter.
