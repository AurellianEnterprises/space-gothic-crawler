# Challenge runs (#133)

Each slot now has a replay button to practice a seed without risking normal
progress. SlotScreen opens a separate SaveSlots snapshot for Main to autosave
and resume. Challenges read the slot's streak difficulty and leave streak,
shield and discovery unchanged. Restart replays the same seed.

New challenges prefer the normal save's seed, then the last finished normal
seed. If neither exists, the game records a new seed for later replays.
Previously finished runs have no seed history to recover.

Headless import passed with no script errors. All 520 GUT tests passed,
including floor replay, resume, progression isolation and card layout.
Follow up with a portrait device check of the replay and delete buttons.
