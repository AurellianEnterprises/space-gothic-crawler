# Upgrade discovery per slot (#130)

Main records paid upgrade IDs in SaveSlots progress so discovery survives death
and run deletion without carrying purchased levels into a new run. Older progress
files start with no recorded discoveries. Streak and shield updates retain the IDs.

The upgrade list and both skill trees give unknown picks a darker inset.
Known locked picks retain the dimmed style in the pause tree.

Headless import and script scan were clean. All 499 GUT tests passed, including
failed payment, slot isolation, death, deletion, UI styling and streak updates.
Check inset contrast on device. A failed progress write logs a warning and
leaves the purchase active for the run.
