# #241 Confirm elevator descent

Floors 1–9 now ask before a one-way descent. The shared confirmation popup
shows the two floor numbers and a gold double chevron above the check and X.
Restart and Delete retain their original layout.

The elevator step removes enemies from turn order before the turn can resolve.
Confirm carries the remaining or refilled AP downstairs. Cancel restores living
enemies in order and saves without spending a turn. The popup itself is transient.
Tapping the occupied elevator reopens it for free, overriding tap-to-turn only
on that tile. Swipes still turn the knight after cancellation.

Tests cover both AP cases, suppressed enemy actions, blocked input, touch and
keyboard behavior, autosave, reload, sound and floor 10. Existing scene tests
confirm before checking floor transitions. Run the headless import and full GUT
suite to check the shared popup and input paths.

Follow-up risk is touch layout on physical phones and tablets. Automated checks
use a portrait viewport.
