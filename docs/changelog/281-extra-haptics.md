# 281 — Charged shot and boss door vibrations

Main now requests one pulse when PlayerAttacks releases a charged shot and
one when the boss doors seal together. Both events use the existing Haptics
setting to provide optional feedback for these high-impact moments.
FeedbackConfig sets the release duration to match a heavy hit and the seal
duration to 80 ms. Hit feedback is unchanged.

Scene tests check pulse counts and durations with vibration on and off,
including no pulse while charging. Validation covers headless import and the
full GUT suite. Physical vibration strength still needs a device check.
