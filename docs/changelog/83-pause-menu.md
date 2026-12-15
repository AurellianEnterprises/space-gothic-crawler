# #83 Pause menu

Players can pause from the top-left HUD button or the pause key, inspect their current
upgrades without buying anything, and resume or confirm a fresh run. The restart icon
changes to a checkmark for the second tap. Leaving the menu cancels confirmation.

Main disables PlayerInput and TurnManager rejects submissions while paused. The HUD
uses the existing play triangle, tree, restart, confirm and close icons plus a new
placeholder pause icon. The debug readout moves below the button.

Headless Godot import and script scan passed. GUT passed 324/324, including five
main-scene tests for keys, button signals, blocked actions, tree navigation, restart
and modal exclusion. Physical touch and phone layout still need device verification.
Quicksave and settings remain separate work.
