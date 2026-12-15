# Keep saves on load and confirm deletion (#116)

Loading now leaves the saved turn available until the next autosave. This protects
progress if the game closes before the player acts. Death and victory still clear the slot.

SlotScreen validates each save before showing the floppy and trash icons. Restart
and delete share ConfirmPopup. The check deletes the selected save and restores
the plus on success. Cancel and failed deletion leave the saved card in place.
The save format and SaveSlots API are unchanged.

Headless import passed with no script errors. All 450 GUT tests passed, including
resume, next-turn replacement, cancellation, failed deletion and slot isolation.
Phone touch and visual checks remain unverified.
