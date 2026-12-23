class_name InputConfig
extends RefCounted
## The one place for touch tuning: swipe and tap rules, and the on-screen buttons.
##
## All distances are viewport units. The base viewport is 1080 units wide, so on a
## phone in portrait 100 units are a bit more than 9% of the screen width.

## A finger that travels at least this far is a swipe.
const SWIPE_MIN_DISTANCE := 80.0

## A finger that travels at most this far is a tap. Anything between a tap and a
## swipe is ambiguous and ignored, because a wrong guess would cost a turn.
const TAP_MAX_DISTANCE := 40.0

## Taps this close to the player's center have no clear side and are ignored.
const TAP_DEAD_ZONE := 12.0

## Fraction of a tile's width around the knight's center treated as a tap-to-turn zone.
## 0.5 matches the knight's own grid cell; taps outside this zone target grid tiles.
const TAP_TURN_HALF_TILE := 0.5

## Icons for the ranged slot: normal, charged mode, and cancel (white X on red) while aiming.
const RANGED_NORMAL_ICON := "res://assets/placeholder/button_ranged_placeholder.svg"
const RANGED_CHARGED_ICON := "res://assets/placeholder/button_ranged_charged_placeholder.svg"
const RANGED_CANCEL_ICON := "res://assets/placeholder/button_ranged_cancel_placeholder.svg"

## On-screen buttons, left to right: InputMap action and icon.
const BUTTONS: Array[Dictionary] = [
	{"action": GameActions.MELEE, "icon": "res://assets/placeholder/button_melee_placeholder.svg"},
	{"action": GameActions.RANGED, "icon": RANGED_NORMAL_ICON},
	{"action": GameActions.UTILITY, "icon": "res://assets/placeholder/button_utility_shove_placeholder.svg"},
	{
		"action": GameActions.WAIT_INTERACT,
		"icon": "res://assets/placeholder/button_wait_interact_placeholder.svg",
	},
]

## Square button side. Four buttons plus gaps must fit in 1080 units.
const BUTTON_SIZE := 220

## Smaller back button shown partially behind the front ranged button once Charged Shot is owned.
## Right-aligned within the ranged button's width and peeking above it so it never touches neighbors.
const RANGED_BACK_BUTTON_SIZE := 132
const RANGED_BACK_BUTTON_PEEK := 92

## Gap between neighboring buttons.
const BUTTON_SPACING := 32

## Space below the buttons; keeps them clear of the phone's home indicator.
const BUTTON_BOTTOM_MARGIN := 120

## Small drink button shown above the action row while holding a healing potion.
const POTION_BUTTON_SIZE := 140
const POTION_BUTTON_RIGHT_MARGIN := 52

## Tint while a button is held down.
const BUTTON_PRESSED_TINT := Color(0.6, 0.6, 0.6)

## Active tint for the wait/interact button when an interaction is available.
## Warm gold-white: readable on the dark HUD and distinct from red (danger) and blue (intent).
const INTERACT_ACTIVE_TINT := Color(1.0, 0.9, 0.55)
